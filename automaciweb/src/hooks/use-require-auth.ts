"use client";

import { usePathname, useRouter } from "next/navigation";
import { useEffect } from "react";
import { useHydrated } from "@/hooks/use-hydrated";
import { hasRole, isAdmin, useAuthStore } from "@/store/auth";

/**
 * Client-side gate: sends visitors to /auth (then back here). It only shapes
 * the UI: the API enforces authentication and roles on every call.
 *
 * `roles` lists the roles allowed in (an admin always is).
 */
export function useRequireAuth({ admin = false, roles = [] as string[] } = {}) {
    const hydrated = useHydrated();
    const router = useRouter();
    const pathname = usePathname();
    const user = useAuthStore((s) => s.user);

    const roleOk = admin ? isAdmin(user) : roles.length === 0 || isAdmin(user) || hasRole(user, ...roles);
    const allowed = !!user && !!user.full_name && roleOk;

    useEffect(() => {
        if (!hydrated) return;
        // No name yet: /auth shows the "your name" step, then comes back.
        if (!user || !user.full_name) router.replace(`/auth?next=${encodeURIComponent(pathname)}`);
        else if (!roleOk) router.replace("/");
    }, [hydrated, user, roleOk, pathname, router]);

    return { ready: hydrated && allowed, user };
}
