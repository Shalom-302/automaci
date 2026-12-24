"use client";

import { CarFront, ClipboardCheck, Globe, Handshake, IdCard, LayoutDashboard, Wrench, type LucideIcon } from "lucide-react";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { Logo } from "@/components/ui/logo";
import { useRequireAuth } from "@/hooks/use-require-auth";
import { cn } from "@/lib/utils/cn";

// One entry per back-office page (src/app/admin/<segment>/page.tsx).
const NAV: { href: string; label: string; icon: LucideIcon }[] = [
    { href: "/admin", label: "Tableau de bord", icon: LayoutDashboard },
    { href: "/admin/kyc", label: "KYC", icon: IdCard },
    { href: "/admin/vehicules", label: "Véhicules", icon: CarFront },
    { href: "/admin/garages", label: "Garages", icon: Wrench },
    { href: "/admin/inspections", label: "Inspections", icon: ClipboardCheck },
    { href: "/admin/ventes", label: "Ventes", icon: Handshake },
];

export default function AdminLayout({ children }: { children: React.ReactNode }) {
    const { ready } = useRequireAuth({ admin: true });
    const pathname = usePathname();

    if (!ready) return <div className="min-h-dvh bg-paper" />;

    return (
        <div className="min-h-dvh bg-paper md:flex">
            <aside className="border-b bg-surface md:sticky md:top-0 md:h-dvh md:w-60 md:shrink-0 md:border-r md:border-b-0">
                <div className="flex items-center justify-between px-4 py-4 md:block md:px-5 md:py-6">
                    <Logo href="/admin" />
                    <Link href="/" className="inline-flex items-center gap-1.5 text-xs font-medium text-muted hover:text-ink md:mt-3">
                        <Globe className="size-3.5" /> Voir le site
                    </Link>
                </div>
                <nav className="flex gap-1 overflow-x-auto px-3 pb-3 scrollbar-hide md:flex-col">
                    {NAV.map((n) => {
                        const active = n.href === "/admin" ? pathname === "/admin" : pathname.startsWith(n.href);
                        return (
                            <Link
                                key={n.href}
                                href={n.href}
                                className={cn(
                                    "flex shrink-0 items-center gap-2.5 rounded-xl px-3 py-2.5 text-sm font-medium transition",
                                    active ? "bg-brand-dark text-on-brand" : "text-ink/70 hover:bg-soft hover:text-ink",
                                )}
                            >
                                <n.icon className="size-4" /> {n.label}
                            </Link>
                        );
                    })}
                </nav>
            </aside>
            <main className="min-w-0 flex-1 px-4 py-6 md:px-8 md:py-8">{children}</main>
        </div>
    );
}
