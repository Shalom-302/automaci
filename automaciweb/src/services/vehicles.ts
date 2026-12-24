import { api, clean, unwrap } from "@/lib/api/client";
import type { BrandCount, Cote, Paged, Vehicle, VehicleDetail, VehicleFilters } from "@/types/automaci";

// Public catalogue. The SEO pages read the same routes on the server
// (lib/server/api.ts); these are the browser-side calls.
export const vehiclesApi = {
    list: (filters: VehicleFilters = {}) => unwrap<Paged<Vehicle>>(api.get("/vehicles", { params: clean(filters) })),
    brands: () => unwrap<BrandCount[]>(api.get("/vehicles/brands")),
    get: (id: number) => unwrap<VehicleDetail>(api.get(`/vehicles/${id}`)),
    cote: (query: { brand: string; model: string; year: number }) =>
        unwrap<Cote>(api.get("/vehicles/cote", { params: query })),
};
