import Link from "next/link";
import { BRAND } from "@/lib/brand";

const LINKS = [
    { href: "/vehicules", label: "Véhicules" },
    { href: "/cote", label: "Cote" },
    { href: "/comment-ca-marche", label: "Comment ça marche" },
];

export function Footer() {
    return (
        <footer className="bg-night text-white">
            <div className="mx-auto max-w-6xl px-4 py-10">
                <div className="flex flex-wrap items-start justify-between gap-6">
                    <div className="max-w-sm">
                        <p className="text-lg font-bold">{BRAND.name}</p>
                        <p className="mt-2 text-sm text-white/70">{BRAND.tagline}</p>
                    </div>
                    <nav className="flex flex-col gap-2 text-sm" aria-label="Pied de page">
                        {LINKS.map((l) => (
                            <Link key={l.href} href={l.href} className="text-white/80 hover:text-white">
                                {l.label}
                            </Link>
                        ))}
                    </nav>
                </div>
                <p className="mt-8 border-t border-white/15 pt-5 text-xs leading-relaxed text-white/60">
                    AutomaCI ne reçoit jamais le prix d&apos;une vente : le paiement se fait directement entre l&apos;acheteur et
                    le vendeur, par virement, chèque de banque ou compte séquestre. L&apos;état mécanique d&apos;un véhicule
                    n&apos;est attesté que par un garage partenaire agréé.
                </p>
                <p className="mt-3 text-xs text-white/60">
                    © {new Date().getFullYear()} {BRAND.name}
                </p>
            </div>
        </footer>
    );
}
