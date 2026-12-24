import { api, unwrap } from "@/lib/api/client";
import type { User } from "@/types/api";

// One file per resource group in src/services/, one exported object per
// group, one method per endpoint. Nothing else calls `api` directly.
export const authApi = {
    requestOtp: (phone: string) =>
        unwrap<{ sent: boolean; phone: string; expires_in: number; resend_in: number }>(
            api.post("/auth/whatsapp/request-otp", { phone }),
        ),
    verifyOtp: (phone: string, code: string) =>
        unwrap<{ access_token: string; user: User; is_new_user: boolean; needs_profile: boolean }>(
            api.post("/auth/whatsapp/verify-otp", { phone, code }),
        ),
    me: () => unwrap<User>(api.get("/auth/me")),
    updateMe: (changes: { pseudo?: string; full_name?: string }) => unwrap<null>(api.patch("/auth/me", changes)),
    logout: () => unwrap<null>(api.post("/auth/logout")),
};
