// Server-only reads of the public API for the SEO pages (home, catalogue,
// vehicle page). Never throws: `next build` runs without a backend and a page
// must render a clean error state when the API is down.
import { SERVER_API_URL } from "@/lib/api/config";
import type { ApiResponse } from "@/types/api";

export type ServerResult<T> = { ok: true; data: T } | { ok: false; status: number };

type Params = Record<string, string | number | boolean | null | undefined>;

export async function serverGet<T>(path: string, params: Params = {}): Promise<ServerResult<T>> {
    const query = new URLSearchParams();
    for (const [key, value] of Object.entries(params)) {
        if (value !== undefined && value !== null && value !== "") query.set(key, String(value));
    }
    const qs = query.toString();
    try {
        const res = await fetch(`${SERVER_API_URL}${path}${qs ? `?${qs}` : ""}`, {
            cache: "no-store",
            headers: { accept: "application/json" },
            signal: AbortSignal.timeout(8000),
        });
        if (!res.ok) return { ok: false, status: res.status };
        const body = (await res.json()) as ApiResponse<T>;
        return { ok: true, data: body.data };
    } catch {
        // Unreachable API, timeout or a non-JSON answer.
        return { ok: false, status: 0 };
    }
}
