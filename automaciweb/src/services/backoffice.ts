import { api, clean, unwrap } from "@/lib/api/client";
import type {
    BackofficeDashboard,
    BackofficeVehicle,
    Garage,
    GarageCreate,
    GarageUpdate,
    Inspection,
    InspectionStatus,
    KycProfile,
    KycStatus,
    Paged,
    Sale,
    SaleStatus,
    Vehicle,
    VehicleStatus,
} from "@/types/automaci";

type PageQuery = { page?: number; size?: number };

// Back-office of AutomaCI (CONTRAT.md, section 6): administrator only, the API
// checks the role on every call. Private files come back as blobs through the
// same-origin relay; lib/open-file.ts shows them in a new tab.
export const backofficeApi = {
    dashboard: () => unwrap<BackofficeDashboard>(api.get("/backoffice/dashboard")),

    kyc: (status?: KycStatus) => unwrap<KycProfile[]>(api.get("/backoffice/kyc", { params: clean({ status }) })),
    kycDocument: (id: number, docId: number) =>
        api.get<Blob>(`/backoffice/kyc/${id}/documents/${docId}`, { responseType: "blob" }).then((r) => r.data),
    reviewKyc: (id: number, body: { decision: "approuve" | "rejete"; note?: string }) =>
        unwrap<KycProfile>(api.put(`/backoffice/kyc/${id}`, body)),

    vehicles: (query: { status?: VehicleStatus } & PageQuery) =>
        unwrap<Paged<BackofficeVehicle>>(api.get("/backoffice/vehicles", { params: clean(query) })),
    vehicleDocument: (id: number, docId: number) =>
        api.get<Blob>(`/backoffice/vehicles/${id}/documents/${docId}`, { responseType: "blob" }).then((r) => r.data),
    reviewVehicle: (id: number, body: { decision: "complet" | "publie" | "rejete"; note?: string }) =>
        unwrap<Vehicle>(api.put(`/backoffice/vehicles/${id}/review`, body)),
    setFeatured: (id: number, is_featured: boolean) =>
        unwrap<Vehicle>(api.put(`/backoffice/vehicles/${id}/featured`, { is_featured })),

    garages: () => unwrap<Garage[]>(api.get("/backoffice/garages")),
    createGarage: (body: GarageCreate) => unwrap<Garage>(api.post("/backoffice/garages", body)),
    updateGarage: (id: number, body: GarageUpdate) => unwrap<Garage>(api.put(`/backoffice/garages/${id}`, body)),

    inspections: (query: { status?: InspectionStatus } & PageQuery) =>
        unwrap<Paged<Inspection>>(api.get("/backoffice/inspections", { params: clean(query) })),
    confirmPayment: (id: number, payment_reference: string) =>
        unwrap<Inspection>(api.put(`/backoffice/inspections/${id}/payment`, { payment_reference })),
    assignInspection: (id: number, garage_id: number) =>
        unwrap<Inspection>(api.put(`/backoffice/inspections/${id}/assign`, { garage_id })),
    cancelInspection: (id: number) => unwrap<Inspection>(api.put(`/backoffice/inspections/${id}/cancel`)),

    sales: (query: { status?: SaleStatus } & PageQuery) =>
        unwrap<Paged<Sale>>(api.get("/backoffice/sales", { params: clean(query) })),
    setCommission: (id: number, status: "validee" | "payee") =>
        unwrap<Sale>(api.put(`/backoffice/sales/${id}/commission`, { status })),
};
