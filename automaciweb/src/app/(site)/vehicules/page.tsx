import type { Metadata } from "next";
import Link from "next/link";
import { field } from "@/components/admin/ui";
import { ApiDown } from "@/components/site/api-down";
import { buttonStyles } from "@/components/ui/button";
import { VehicleCard } from "@/components/vehicles/vehicle-card";
import { BRANDS, COMMUNES, FUEL_LABEL, TRANSMISSION_LABEL } from "@/lib/format";
import { serverGet } from "@/lib/server/api";
import type { BrandCount, Paged, Vehicle } from "@/types/automaci";

export const dynamic = "force-dynamic";

export const metadata: Metadata = {
    title: "Véhicules d'occasion à vendre",
    description:
        "Catalogue AutomaCI : véhicules d'occasion en Côte d'Ivoire, dossier contrôlé, inspection par garage agréé, prix en FCFA.",
};

// The filters of GET /vehicles (CONTRAT.md, section 5). They live in the URL:
// the form is a plain GET, so the catalogue works without JavaScript.
const FILTER_KEYS = [
    "brand", "model", "year_min", "year_max", "fuel", "transmission", "mileage_max",
    "price_min", "price_max", "commune", "inspected_only", "q", "sort",
] as const;

const SORTS = [
    { value: "recent", label: "Plus récents" },
    { value: "price_asc", label: "Prix croissant" },
    { value: "price_desc", label: "Prix décroissant" },
];

const PAGE_SIZE = 12;

type Search = Record<string, string | string[] | undefined>;
type Props = { searchParams: Promise<Search> };

const one = (v: string | string[] | undefined) => (Array.isArray(v) ? v[0] : v)?.trim() || "";

export default async function CataloguePage({ searchParams }: Props) {
    const raw = await searchParams;
    const filters: Record<string, string> = {};
    for (const key of FILTER_KEYS) {
        const value = one(raw[key]);
        if (value) filters[key] = value;
    }
    const page = Math.max(1, Number.parseInt(one(raw.page), 10) || 1);

    const [result, brands] = await Promise.all([
        serverGet<Paged<Vehicle>>("/vehicles", { ...filters, page, size: PAGE_SIZE }),
        serverGet<BrandCount[]>("/vehicles/brands"),
    ]);

    // Brands that have published vehicles first, then the list of the contract.
    const published = brands.ok ? (brands.data ?? []).map((b) => b.brand) : [];
    const brandOptions = [...new Set([...published, ...BRANDS])];

    const hrefFor = (p: number) => {
        const qs = new URLSearchParams(filters);
        if (p > 1) qs.set("page", String(p));
        const s = qs.toString();
        return s ? `/vehicules?${s}` : "/vehicules";
    };

    const data = result.ok ? result.data : null;
    const items = data?.items ?? [];
    const total = data?.total ?? 0;
    const pages = Math.max(1, Math.ceil(total / (data?.size || PAGE_SIZE)));
    const hasFilters = Object.keys(filters).some((k) => k !== "sort");

    return (
        <div className="mx-auto max-w-6xl px-4 py-8 md:py-12">
            <h1 className="text-3xl font-bold tracking-tight">Véhicules à vendre</h1>
            <p className="mt-2 text-sm text-muted">
                Chaque annonce a un dossier contrôlé. Le badge vert signale une inspection par un garage agréé.
            </p>

            <form method="get" action="/vehicules" className="mt-6 rounded-3xl bg-surface p-4 shadow-soft md:p-5">
                <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
                    <label className="block text-xs font-medium text-muted sm:col-span-2">
                        Recherche
                        <input className={field} name="q" defaultValue={filters.q} placeholder="RAV4, Tucson, Corolla…" maxLength={80} />
                    </label>
                    <label className="block text-xs font-medium text-muted">
                        Marque
                        <select className={field} name="brand" defaultValue={filters.brand ?? ""}>
                            <option value="">Toutes</option>
                            {brandOptions.map((b) => (
                                <option key={b} value={b}>
                                    {b}
                                </option>
                            ))}
                        </select>
                    </label>
                    <label className="block text-xs font-medium text-muted">
                        Modèle
                        <input className={field} name="model" defaultValue={filters.model} maxLength={60} />
                    </label>
                    <label className="block text-xs font-medium text-muted">
                        Commune
                        <select className={field} name="commune" defaultValue={filters.commune ?? ""}>
                            <option value="">Toutes</option>
                            {COMMUNES.map((c) => (
                                <option key={c} value={c}>
                                    {c}
                                </option>
                            ))}
                        </select>
                    </label>
                    <label className="block text-xs font-medium text-muted">
                        Carburant
                        <select className={field} name="fuel" defaultValue={filters.fuel ?? ""}>
                            <option value="">Tous</option>
                            {Object.entries(FUEL_LABEL).map(([value, label]) => (
                                <option key={value} value={value}>
                                    {label}
                                </option>
                            ))}
                        </select>
                    </label>
                    <label className="block text-xs font-medium text-muted">
                        Boîte
                        <select className={field} name="transmission" defaultValue={filters.transmission ?? ""}>
                            <option value="">Toutes</option>
                            {Object.entries(TRANSMISSION_LABEL).map(([value, label]) => (
                                <option key={value} value={value}>
                                    {label}
                                </option>
                            ))}
                        </select>
                    </label>
                    <label className="block text-xs font-medium text-muted">
                        Kilométrage maximum
                        <input className={field} name="mileage_max" type="number" inputMode="numeric" min={0} defaultValue={filters.mileage_max} placeholder="100000" />
                    </label>
                    <label className="block text-xs font-medium text-muted">
                        Prix minimum (FCFA)
                        <input className={field} name="price_min" type="number" inputMode="numeric" min={0} defaultValue={filters.price_min} />
                    </label>
                    <label className="block text-xs font-medium text-muted">
                        Prix maximum (FCFA)
                        <input className={field} name="price_max" type="number" inputMode="numeric" min={0} defaultValue={filters.price_max} />
                    </label>
                    <label className="block text-xs font-medium text-muted">
                        Année minimum
                        <input className={field} name="year_min" type="number" inputMode="numeric" min={1980} defaultValue={filters.year_min} />
                    </label>
                    <label className="block text-xs font-medium text-muted">
                        Année maximum
                        <input className={field} name="year_max" type="number" inputMode="numeric" min={1980} defaultValue={filters.year_max} />
                    </label>
                </div>
                <div className="mt-4 flex flex-wrap items-center gap-x-5 gap-y-3">
                    <label className="inline-flex cursor-pointer items-center gap-2 text-sm font-medium">
                        <input
                            type="checkbox"
                            name="inspected_only"
                            value="true"
                            defaultChecked={filters.inspected_only === "true"}
                            className="size-4 accent-emerald"
                        />
                        Inspectés par un garage agréé seulement
                    </label>
                    <label className="inline-flex items-center gap-2 text-sm font-medium">
                        Trier
                        <select name="sort" defaultValue={filters.sort ?? "recent"} className="h-10 rounded-xl border border-line bg-surface px-3 text-sm">
                            {SORTS.map((s) => (
                                <option key={s.value} value={s.value}>
                                    {s.label}
                                </option>
                            ))}
                        </select>
                    </label>
                    <div className="ml-auto flex gap-2">
                        {hasFilters && (
                            <Link href="/vehicules" className={buttonStyles({ variant: "ghost" })}>
                                Effacer
                            </Link>
                        )}
                        <button type="submit" className={buttonStyles()}>
                            Filtrer
                        </button>
                    </div>
                </div>
            </form>

            <div className="mt-8">
                {!result.ok ? (
                    <ApiDown retryHref={hrefFor(page)} />
                ) : items.length === 0 ? (
                    <div className="rounded-3xl border border-dashed border-line px-6 py-12 text-center">
                        <p className="font-semibold">Aucun véhicule ne correspond</p>
                        <p className="mt-1 text-sm text-muted">
                            {hasFilters ? "Élargissez vos critères ou effacez les filtres." : "Les premières annonces arrivent : revenez bientôt."}
                        </p>
                    </div>
                ) : (
                    <>
                        <p className="text-sm text-muted">
                            {total} véhicule{total > 1 ? "s" : ""}
                        </p>
                        <div className="mt-4 grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
                            {items.map((v) => (
                                <VehicleCard key={v.id} vehicle={v} />
                            ))}
                        </div>
                    </>
                )}
            </div>

            {result.ok && pages > 1 && (
                <nav className="mt-8 flex items-center justify-center gap-3 text-sm" aria-label="Pagination">
                    {page > 1 ? (
                        <Link href={hrefFor(page - 1)} rel="prev" className={buttonStyles({ variant: "outline", size: "sm" })}>
                            Précédent
                        </Link>
                    ) : (
                        <span className={buttonStyles({ variant: "outline", size: "sm", className: "pointer-events-none opacity-40" })}>Précédent</span>
                    )}
                    <span className="text-muted">
                        Page {page} sur {pages}
                    </span>
                    {page < pages ? (
                        <Link href={hrefFor(page + 1)} rel="next" className={buttonStyles({ variant: "outline", size: "sm" })}>
                            Suivant
                        </Link>
                    ) : (
                        <span className={buttonStyles({ variant: "outline", size: "sm", className: "pointer-events-none opacity-40" })}>Suivant</span>
                    )}
                </nav>
            )}
        </div>
    );
}
