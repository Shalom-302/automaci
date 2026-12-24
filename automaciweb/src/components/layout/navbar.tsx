"use client";

import { LayoutDashboard, LogOut, UserRound } from "lucide-react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { Button } from "@/components/ui/button";
import { Logo } from "@/components/ui/logo";
import { useHydrated } from "@/hooks/use-hydrated";
import { authApi } from "@/services/auth";
import { isAdmin, useAuthStore } from "@/store/auth";

// Public links of the site: one entry per public page of the cahier des charges.
const LINKS: { href: string; label: string }[] = [
    { href: "/vehicules", label: "Véhicules" },
    { href: "/cote", label: "Cote" },
    { href: "/comment-ca-marche", label: "Comment ça marche" },
];

export function Navbar() {
    const hydrated = useHydrated();
    const router = useRouter();
    const { user, clear } = useAuthStore();

    const logout = async () => {
        try {
            await authApi.logout();
        } catch {
            // The session is dropped locally whatever the API answers.
        }
        clear();
        router.replace("/");
    };

    return (
        <header className="sticky top-0 z-40 border-b bg-paper/90 backdrop-blur">
            <div className="mx-auto flex h-16 max-w-6xl items-center justify-between gap-4 px-4">
                <Logo />
                <nav className="hidden items-center gap-6 text-sm font-medium md:flex">
                    {LINKS.map((l) => (
                        <Link key={l.href} href={l.href} className="text-ink/75 hover:text-ink">
                            {l.label}
                        </Link>
                    ))}
                </nav>
                <div className="flex items-center gap-2">
                    {hydrated && user ? (
                        <>
                            {isAdmin(user) && (
                                <Button asChild variant="outline" size="sm">
                                    <Link href="/admin">
                                        <LayoutDashboard /> Admin
                                    </Link>
                                </Button>
                            )}
                            <Button variant="ghost" size="sm" onClick={logout} aria-label="Se déconnecter">
                                <LogOut /> <span className="hidden sm:inline">Déconnexion</span>
                            </Button>
                        </>
                    ) : (
                        <Button asChild size="sm">
                            <Link href="/auth">
                                <UserRound /> Connexion
                            </Link>
                        </Button>
                    )}
                </div>
            </div>
            <nav className="flex gap-5 overflow-x-auto border-t px-4 py-2.5 text-sm font-medium scrollbar-hide md:hidden" aria-label="Navigation">
                {LINKS.map((l) => (
                    <Link key={l.href} href={l.href} className="shrink-0 text-ink/75 hover:text-ink">
                        {l.label}
                    </Link>
                ))}
            </nav>
        </header>
    );
}
