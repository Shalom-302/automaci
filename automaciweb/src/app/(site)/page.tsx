import { ArrowRight, FileLock2, Landmark, ShieldCheck } from "lucide-react";
import Link from "next/link";
import { ApiDown } from "@/components/site/api-down";
import { AppSoon } from "@/components/site/app-cta";
import { buttonStyles } from "@/components/ui/button";
import { VehicleCard } from "@/components/vehicles/vehicle-card";
import { serverGet } from "@/lib/server/api";
import type { BrandCount, Paged, Vehicle } from "@/types/automaci";

// Rendered on each request: the catalogue changes, and `next build` has no API.
export const dynamic = "force-dynamic";

const GUARANTEES = [
    {
        icon: ShieldCheck,
        title: "Inspection par un garage agréé",
        text: "Le diagnostic 120 points, le score et le badge « Inspecté » viennent d'un garage partenaire. AutomaCI ne se prononce jamais sur l'état mécanique.",
    },
    {
        icon: FileLock2,
        title: "Preuves archivées",
        text: "Carte grise, numéro de châssis, douane, rapport d'inspection : chaque pièce est conservée avec son empreinte SHA-256, son auteur, sa position et son horodatage.",
    },
    {
        icon: Landmark,
        title: "Paiement direct, sans intermédiaire",
        text: "Le prix va de l'acheteur au vendeur par virement, chèque de banque ou compte séquestre. AutomaCI ne détient jamais l'argent d'une vente.",
    },
];

export default async function HomePage() {
    const [latest, brands] = await Promise.all([
        serverGet<Paged<Vehicle>>("/vehicles", { size: 8 }),
        serverGet<BrandCount[]>("/vehicles/brands"),
    ]);
    const vehicles = latest.ok ? (latest.data?.items ?? []) : [];
    const brandList = brands.ok ? (brands.data ?? []) : [];

    return (
        <>
            <section className="bg-night text-white">
                <div className="mx-auto max-w-6xl px-4 py-14 md:py-24">
                    <p className="text-sm font-semibold tracking-wide text-brand-soft uppercase">Côte d&apos;Ivoire</p>
                    <h1 className="mt-3 max-w-3xl text-4xl leading-tight font-bold tracking-tight md:text-5xl">
                        Achetez, vendez et faites inspecter un véhicule en confiance.
                    </h1>
                    <p className="mt-5 max-w-2xl text-base text-white/75 md:text-lg">
                        Des véhicules dont le dossier est contrôlé, inspectés par des garages agréés, avec des preuves archivées
                        et un paiement qui reste entre vous et le vendeur.
                    </p>
                    <div className="mt-8 flex flex-wrap gap-3">
                        <Link href="/vehicules" className={buttonStyles({ size: "lg" })}>
                            Voir les véhicules <ArrowRight aria-hidden />
                        </Link>
                        <Link
                            href="/comment-ca-marche"
                            className="inline-flex h-13 items-center rounded-full border border-white/25 px-7 text-base font-semibold text-white hover:bg-white/10"
                        >
                            Comment ça marche
                        </Link>
                    </div>
                </div>
            </section>

            <section className="mx-auto max-w-6xl px-4 py-12 md:py-16">
                <h2 className="text-2xl font-bold">Trois garanties</h2>
                <div className="mt-6 grid gap-4 md:grid-cols-3">
                    {GUARANTEES.map((g) => (
                        <div key={g.title} className="rounded-3xl bg-surface p-6 shadow-soft">
                            <span className="flex size-11 items-center justify-center rounded-2xl bg-emerald-soft text-emerald">
                                <g.icon className="size-5" aria-hidden />
                            </span>
                            <h3 className="mt-4 font-semibold">{g.title}</h3>
                            <p className="mt-2 text-sm leading-relaxed text-muted">{g.text}</p>
                        </div>
                    ))}
                </div>
            </section>

            <section className="mx-auto max-w-6xl px-4 pb-12 md:pb-16">
                <div className="flex flex-wrap items-end justify-between gap-3">
                    <h2 className="text-2xl font-bold">Derniers véhicules</h2>
                    <Link href="/vehicules" className="inline-flex items-center gap-1 text-sm font-semibold text-brand-dark hover:underline">
                        Tout le catalogue <ArrowRight className="size-4" aria-hidden />
                    </Link>
                </div>
                <div className="mt-6">
                    {!latest.ok ? (
                        <ApiDown retryHref="/" />
                    ) : vehicles.length === 0 ? (
                        <div className="rounded-3xl border border-dashed border-line px-6 py-12 text-center">
                            <p className="font-semibold">Aucun véhicule publié pour le moment</p>
                            <p className="mt-1 text-sm text-muted">Les premières annonces arrivent : revenez bientôt.</p>
                        </div>
                    ) : (
                        <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
                            {vehicles.map((v) => (
                                <VehicleCard key={v.id} vehicle={v} />
                            ))}
                        </div>
                    )}
                </div>
            </section>

            {brandList.length > 0 && (
                <section className="mx-auto max-w-6xl px-4 pb-12 md:pb-16">
                    <h2 className="text-2xl font-bold">Par marque</h2>
                    <ul className="mt-5 flex flex-wrap gap-2">
                        {brandList.map((b) => (
                            <li key={b.brand}>
                                <Link
                                    href={`/vehicules?brand=${encodeURIComponent(b.brand)}`}
                                    className="inline-flex items-center gap-2 rounded-full bg-surface px-4 py-2 text-sm font-medium shadow-soft hover:text-brand-dark"
                                >
                                    {b.brand} <span className="text-xs text-muted tabular-nums">{b.count}</span>
                                </Link>
                            </li>
                        ))}
                    </ul>
                </section>
            )}

            <section className="mx-auto max-w-6xl px-4 pb-16">
                <div className="rounded-3xl bg-night px-6 py-10 text-white md:px-10">
                    <h2 className="text-2xl font-bold">Tout se passe dans l&apos;application</h2>
                    <p className="mt-3 max-w-2xl text-sm leading-relaxed text-white/75">
                        Commander une inspection Automa Check, demander un essai ou une visite vidéo, suivre le garage en direct,
                        ouvrir un dossier de cession : ces démarches se font dans l&apos;application AutomaCI.
                    </p>
                    <AppSoon onDark className="mt-6" />
                </div>
            </section>
        </>
    );
}
