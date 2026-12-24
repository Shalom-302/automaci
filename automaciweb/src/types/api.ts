// Shapes shared by every endpoint. Domain types live next to this file, one
// file per resource group, mirroring backend/app/client/schema/.

export type ApiResponse<T> = { code: number; msg: string; data: T };

export type Page<T> = {
    items: T[];
    total: number;
    page: number;
    size: number;
    total_pages: number;
};

export type User = {
    id: number;
    x_id: string;
    full_name: string | null;
    pseudo: string | null;
    phone: string | null;
    email: string | null;
    roles: { name: string }[];
};
