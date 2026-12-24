// Domain types of AutomaCI, mirroring CONTRAT.md (sections 3 to 6).
// API values are lowercase without accents; French labels live in lib/format.ts.

export type FuelType = "essence" | "diesel" | "hybride" | "electrique";
export type Transmission = "automatique" | "manuelle";
export type VehicleOrigin = "local" | "importe";
export type VehicleStatus = "brouillon" | "soumis" | "complet" | "publie" | "rejete" | "vendu";
export type VehicleDocumentKind =
    | "carte_grise"
    | "douane"
    | "visite_technique"
    | "assurance"
    | "vin_photo"
    | "cni_proprietaire"
    | "mandat";
export type CollaboratorKind = "independant" | "parc";
export type KycStatus = "en_attente" | "approuve" | "rejete";
export type KycDocumentKind = "piece_identite" | "selfie" | "rccm" | "dfe";
export type InspectionStatus =
    | "commandee"
    | "payee"
    | "assignee"
    | "en_cours"
    | "rapport_depose"
    | "certifiee"
    | "annulee";
export type SaleStatus = "ouverte" | "conclue" | "annulee";
export type PaymentMethod = "virement" | "cheque_banque" | "sequestre";
export type CommissionStatus = "estimee" | "validee" | "payee";

/** Contract section 5: `{items, total, page, size}`. */
export type Paged<T> = { items: T[]; total: number; page: number; size: number };

export type Vehicle = {
    id: number;
    owner_id: number;
    brand: string;
    model: string;
    year: number;
    fuel: FuelType;
    transmission: Transmission;
    mileage_km: number;
    price: number;
    commune: string;
    quartier: string | null;
    origin: VehicleOrigin;
    color: string | null;
    description: string | null;
    vin: string | null;
    photos: string[];
    video_url: string | null;
    latitude: number | null;
    longitude: number | null;
    status: VehicleStatus;
    review_note: string | null;
    reviewed_at: string | null;
    published_at: string | null;
    is_featured: boolean;
    inspection_score: number | null;
    inspected_by: string | null;
    inspected_at: string | null;
    vin_verified: boolean;
    customs_verified: boolean;
    is_inspected: boolean;
    created_time: string;
};

export type VehicleOwner = {
    id: number;
    full_name: string | null;
    business_name: string | null;
    whatsapp: string | null;
    kyc_status: KycStatus;
};

/** Public summary of the last certified inspection (null when none). */
export type InspectionPublicSummary = {
    id?: number;
    score: number;
    garage: string | null;
    date: string | null;
    vin_verified: boolean;
    customs_verified: boolean;
    report_sha256: string | null;
    sections: { key: string; label: string; score: number }[];
};

export type VehicleDetail = Vehicle & {
    owner: VehicleOwner | null;
    is_favorite?: boolean;
    inspection: InspectionPublicSummary | null;
};

export type BrandCount = { brand: string; count: number };

export type Cote = { count: number; low: number | null; median: number | null; high: number | null };

export type VehicleFilters = {
    brand?: string;
    model?: string;
    year_min?: string;
    year_max?: string;
    fuel?: string;
    transmission?: string;
    mileage_max?: string;
    price_min?: string;
    price_max?: string;
    commune?: string;
    inspected_only?: string;
    q?: string;
    sort?: string;
    page?: string;
    size?: string;
};

// ---- Back-office (contract section 6) ----

export type BackofficeDashboard = {
    vehicles_by_status: Partial<Record<VehicleStatus, number>>;
    kyc_pending: number;
    inspections_by_status: Partial<Record<InspectionStatus, number>>;
    sales_open: number;
    sales_concluded: number;
    commissions_due: number;
};

export type KycDocument = { id: number; kind: KycDocumentKind; sha256: string; uploaded_at: string };

export type KycProfile = {
    id: number;
    user_id: number;
    kind: CollaboratorKind;
    business_name: string | null;
    zone: string | null;
    whatsapp: string | null;
    kyc_status: KycStatus;
    kyc_note: string | null;
    charter_accepted_at: string | null;
    reviewed_at: string | null;
    created_time: string;
    user: { id: number; full_name: string | null; phone: string | null } | null;
    documents: KycDocument[];
    /** Pieces still expected for the request to be complete (computed by the API). */
    missing_documents?: KycDocumentKind[];
};

export type VehicleDocument = {
    id: number;
    kind: VehicleDocumentKind;
    sha256: string;
    uploaded_at: string;
    latitude?: number | null;
    longitude?: number | null;
    original_name?: string | null;
};

export type BackofficeVehicle = Vehicle & {
    owner?: VehicleOwner | null;
    documents: VehicleDocument[];
    missing: VehicleDocumentKind[];
};

export type Garage = {
    id: number;
    user_id: number;
    name: string;
    commune: string;
    address: string | null;
    phone: string | null;
    latitude: number | null;
    longitude: number | null;
    is_active: boolean;
    approved_at: string | null;
    created_time: string;
};

export type GarageCreate = {
    phone: string;
    name: string;
    commune: string;
    address?: string;
    latitude?: number;
    longitude?: number;
};

export type GarageUpdate = Partial<Omit<GarageCreate, "phone">> & { phone?: string; is_active?: boolean };

/** What list rows may embed about their vehicle (shape tolerated, not required). */
export type VehicleBrief = {
    id: number;
    brand: string;
    model: string;
    year: number;
    price?: number;
    commune?: string;
    /** First photo key, or null. */
    photo?: string | null;
    /** Chassis number, sent to the back-office on inspections when known. */
    vin?: string | null;
};

export type PersonBrief = { id?: number; full_name: string | null; phone?: string | null };

export type Inspection = {
    id: number;
    vehicle_id: number;
    buyer_id: number;
    price: number;
    status: InspectionStatus;
    payment_reference: string | null;
    paid_at: string | null;
    assigned_at: string | null;
    started_at: string | null;
    report_at: string | null;
    certified_at: string | null;
    score: number | null;
    created_time: string;
    vehicle?: VehicleBrief | null;
    buyer?: PersonBrief | null;
    /** The assigned garage, null until one is designated. */
    garage?: { id: number; name: string; commune?: string } | null;
};

export type Sale = {
    id: number;
    vehicle_id: number;
    buyer_id: number;
    collaborator_id: number;
    agreed_price: number;
    payment_method: PaymentMethod;
    status: SaleStatus;
    buyer_full_name: string;
    buyer_id_number: string;
    seller_full_name: string | null;
    seller_id_number: string | null;
    concluded_at: string | null;
    commission_rate: number;
    commission_amount: number;
    commission_status: CommissionStatus;
    created_time: string;
    vehicle?: VehicleBrief | null;
    buyer?: PersonBrief | null;
    collaborator?: { id: number; full_name: string | null; business_name: string | null; whatsapp?: string | null } | null;
};
