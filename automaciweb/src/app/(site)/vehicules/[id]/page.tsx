import { BadgeCheck, CircleDashed, MessageCircle, PlayCircle, Smartphone } from "lucide-react";
import type { Metadata } from "next";
import { headers } from "next/headers";
import Link from "next/link";
import { cache } from "react";
import { notFound } from "next/navigation";
import { ApiDown } from "@/components/site/api-down";
import { InspectedBadge } from "@/components/vehicles/inspected-badge";
import { VehiclePhoto } from "@/components/vehicles/vehicle-photo";
import { mediaUrl } from "@/lib/api/client";
import { BRAND } from "@/lib/brand";
import { FUEL_LABEL, formatDay, formatFCFA, formatKm, ORIGIN_LABEL, TRANSMISSION_LABEL } from "@/lib/format";
import { serverGet } from "@/lib/server/api";
import type { VehicleDetail } from "@/types/automaci";

export const dynamic = "force-dynamic";

type Props = { params: Promise<{ id: string }> };

// One API call per request, shared by generateMetadata and the page.
const load = cache((id: string) =>
    /^\d{1,12}$/.test(id) ? serverGet<VehicleDetail>(`/vehicles/${id}`) : Promise.resolve({ ok: false as const, status: 404 }),
);

/** Origin the visitor used, so the OpenGraph image is an absolute URL on any domain. */
async function siteOrigin(): Promise<string> {
    const h = await headers();
    const host = h.get("x-forwarded-host") || h.get("host") || "localhost:3000";
    const proto = h.get("x-forwarded-proto")?.split(",")[0].trim() || (host.startsWith("localhost") ? "http" : "https");
    return `${proto}://${host}`;
}

export async function generateMetadata({ params }: Props): Promise<Metadata> {
    const { id } = await params;
    const result = await load(id);
    if (!result.ok || !result.data) return { title: "Véhicule" };
    const v = result.data;
    const title = `${v.brand} ${v.model} ${v.year} · ${formatFCFA(v.price)}`;
    const description = [
        formatKm(v.mileage_km),
        FUEL_LABEL[v.fuel] ?? v.fuel,
        TRANSMISSION_LABEL[v.transmission] ?? v.transmission,
        v.commune,
        v.is_inspected && v.inspected_by ? `Inspecté par ${v.inspected_by} (${v.inspection_score}/100)` : null,
    ]
        .filter(Boolean)
        .join(" · ");
    const origin = await siteOrigin();
    const photo = v.photos?.[0] ? new URL(mediaUrl(v.photos[0]), origin).toString() : null;
    return {
        title,
        description,
        openGraph: {
            title,
            description,
            type: "website",
            locale: "fr_FR",
            siteName: BRAND.name,
            url: `${origin}/vehicules/${v.id}`,
            images: photo ? [{ url: photo, alt: `${v.brand} ${v.model} ${v.year}` }] : undefined,
        },
        twitter: { card: photo ? "summary_large_image" : "summary", title, description, images: photo ? [photo] : undefined },
    };
}

function Check({ ok, yes, no }: { ok: boolean; yes: string; no: string }) {
    return ok ? (
        <li className="inline-flex items-center gap-2 text-sm font-medium text-emerald">
            <BadgeCheck className="size-4 shrink-0" aria-hidden /> {yes}
        </li>
    ) : (
        <li className="inline-flex items-center gap-2 text-sm text-muted">
            <CircleDashed className="size-4 shrink-0" aria-hidden /> {no}
        </li>
    );
}

export default async function VehiclePage({ params }: Props) {
    const { id } = await params;
    const result = await load(id);
    if (!result.ok) {
        // 404: neither published nor sold. Anything else: the API is down.
        if (result.status === 404 || result.status === 422) notFound();
        return (
            <div className="mx-auto max-w-3xl px-4 py-16">
                <ApiDown retryHref={`/vehicules/${id}`} what="ce véhicule" />
            </div>
        );
    }
    const v = result.data;
    if (!v) notFound();

    const title = `${v.brand} ${v.model} ${v.year}`;
    const photos = v.photos ?? [];
    const sold = v.status === "vendu";
    // Only a real web link is offered: never `javascript:` or another scheme.
    const videoUrl = v.video_url && /^https?:\/\//i.test(v.video_url.trim()) ? v.video_url.trim() : null;
    const origin = await siteOrigin();
    const seller = v.owner?.business_name || v.owner?.full_name || "Collaborateur AutomaCI";
    const whatsapp = v.owner?.whatsapp?.replace(/\D/g, "");
    const waText = `Bonjour, je suis intéressé(e) par ${title} à ${formatFCFA(v.price)} vu sur AutomaCI : ${origin}/vehicules/${v.id}`;

    const specs: [string, string][] = [
        ["Année", String(v.year)],
        ["Kilométrage", formatKm(v.mileage_km)],
        ["Carburant", FUEL_LABEL[v.fuel] ?? v.fuel],
        ["Boîte", TRANSMISSION_LABEL[v.transmission] ?? v.transmission],
        ["Origine", ORIGIN_LABEL[v.origin] ?? v.origin],
        ["Lieu", [v.commune, v.quartier].filter(Boolean).join(", ")],
    ];
    if (v.color) specs.push(["Couleur", v.color]);

    return (
        <div className="mx-auto max-w-6xl px-4 py-6 md:py-10">
            <nav className="text-sm text-muted" aria-label="Fil d'Ariane">
                <Link href="/vehicules" className="hover:text-ink">
                    Véhicules
                </Link>{" "}
                / <span className="text-ink">{title}</span>
            </nav>

            <div className="mt-5 grid gap-8 lg:grid-cols-[minmax(0,1.5fr)_minmax(0,1fr)]">
                <div>
                    {photos.length <= 1 ? (
                        <VehiclePhoto photoKey={photos[0]} alt={title} eager className="aspect-[4/3] w-full rounded-3xl" />
                    ) : (
                        <div
                            className="flex snap-x snap-mandatory gap-3 overflow-x-auto rounded-3xl scrollbar-hide"
                            aria-label={`Photos de ${title}`}
                            tabIndex={0}
                        >
                            {photos.map((key, i) => (
                                <VehiclePhoto
                                    key={key}
                                    photoKey={key}
                                    alt={`${title}, photo ${i + 1} sur ${photos.length}`}
                                    eager={i === 0}
                                    className="aspect-[4/3] w-[88%] shrink-0 snap-center rounded-3xl md:w-[80%]"
                                />
                            ))}
                        </div>
                    )}
                    {photos.length > 1 && <p className="mt-2 text-xs text-muted">{photos.length} photos, faites défiler.</p>}

                    <section className="mt-8">
                        <h2 className="text-lg font-semibold">Caractéristiques</h2>
                        <dl className="mt-3 grid grid-cols-2 gap-3 sm:grid-cols-3">
                            {specs.map(([label, value]) => (
                                <div key={label} className="rounded-2xl bg-surface p-4 shadow-soft">
                                    <dt className="text-xs text-muted">{label}</dt>
                                    <dd className="mt-1 text-sm font-semibold">{value}</dd>
                                </div>
                            ))}
                        </dl>
                    </section>

                    {videoUrl && (
                        <a
                            href={videoUrl}
                            target="_blank"
                            rel="noopener noreferrer"
                            className="mt-6 inline-flex h-11 items-center gap-2 rounded-full border border-line bg-surface px-5 text-sm font-semibold hover:border-brand-dark"
                        >
                            <PlayCircle className="size-4" aria-hidden /> Voir la vidéo du moteur
                        </a>
                    )}

                    {v.description && (
                        <section className="mt-8">
                            <h2 className="text-lg font-semibold">Description</h2>
                            <p className="mt-3 text-sm leading-relaxed whitespace-pre-line text-ink/85">{v.description}</p>
                        </section>
                    )}

                    <section className="mt-8 rounded-3xl bg-surface p-5 shadow-soft md:p-6">
                        <h2 className="text-lg font-semibold">Inspection Automa Check</h2>
                        {v.inspection ? (
                            <>
                                <div className="mt-4 flex flex-wrap items-center gap-4">
                                    <div className="flex size-20 shrink-0 flex-col items-center justify-center rounded-full bg-emerald text-white">
                                        <span className="text-2xl leading-none font-bold">{v.inspection.score}</span>
                                        <span className="text-[11px] text-white/80">/100</span>
                                    </div>
                                    <div>
                                        <InspectedBadge garage={v.inspection.garage ?? v.inspected_by} date={v.inspection.date ?? v.inspected_at} />
                                        <p className="mt-2 text-sm text-muted">Diagnostic 120 points réalisé et signé par le garage partenaire.</p>
                                    </div>
                                </div>
                                <ul className="mt-4 flex flex-col gap-2 sm:flex-row sm:gap-6">
                                    <Check ok={v.inspection.vin_verified} yes="Numéro de châssis vérifié" no="Numéro de châssis non vérifié" />
                                    <Check ok={v.inspection.customs_verified} yes="Douane vérifiée" no="Douane non vérifiée" />
                                </ul>
                                {v.inspection.sections?.length > 0 && (
                                    <ul className="mt-5 grid gap-3 sm:grid-cols-2">
                                        {v.inspection.sections.map((s) => (
                                            <li key={s.key}>
                                                <div className="flex items-center justify-between text-sm">
                                                    <span>{s.label}</span>
                                                    <span className="font-semibold tabular-nums">{s.score}/100</span>
                                                </div>
                                                <div className="mt-1.5 h-1.5 overflow-hidden rounded-full bg-soft">
                                                    <div className="h-full rounded-full bg-emerald" style={{ width: `${Math.max(0, Math.min(100, s.score))}%` }} />
                                                </div>
                                            </li>
                                        ))}
                                    </ul>
                                )}
                                {v.inspection.report_sha256 && (
                                    <p className="mt-5 text-xs text-muted">
                                        Empreinte SHA-256 du rapport archivé :{" "}
                                        <code className="break-all text-ink/80">{v.inspection.report_sha256}</code>
                                    </p>
                                )}
                                <p className="mt-3 text-xs text-muted">Le rapport complet se consulte dans l&apos;application.</p>
                            </>
                        ) : (
                            <p className="mt-3 text-sm leading-relaxed text-muted">
                                Ce véhicule n&apos;a pas encore été inspecté par un garage agréé. Son dossier administratif est complet,
                                mais AutomaCI ne se prononce pas sur son état mécanique. Vous pouvez commander une inspection Automa
                                Check depuis l&apos;application.
                            </p>
                        )}
                    </section>
                </div>

                <aside className="lg:sticky lg:top-24 lg:self-start">
                    <div className="rounded-3xl bg-surface p-5 shadow-soft md:p-6">
                        <div className="flex flex-wrap gap-1.5">
                            {v.is_inspected && <InspectedBadge compact />}
                            {sold && <span className="rounded-full bg-ink px-2.5 py-1 text-xs font-semibold text-paper">Vendu</span>}
                        </div>
                        <h1 className="mt-3 text-2xl font-bold tracking-tight">{title}</h1>
                        <p className="mt-2 text-3xl font-bold tabular-nums">{formatFCFA(v.price)}</p>
                        <p className="mt-1 text-sm text-muted">
                            {[v.commune, v.quartier].filter(Boolean).join(", ")}
                            {v.published_at ? ` · publié le ${formatDay(v.published_at)}` : ""}
                        </p>

                        <div className="mt-5 border-t pt-5">
                            <p className="text-xs text-muted">Proposé par</p>
                            <p className="mt-1 font-semibold">{seller}</p>
                            {v.owner?.kyc_status === "approuve" && (
                                <p className="mt-1 inline-flex items-center gap-1.5 text-xs font-medium text-emerald">
                                    <BadgeCheck className="size-3.5" aria-hidden /> Identité vérifiée
                                </p>
                            )}
                        </div>

                        {sold ? (
                            <p className="mt-5 rounded-2xl bg-soft px-4 py-3 text-sm">
                                Ce véhicule est vendu.{" "}
                                <Link href={`/vehicules?brand=${encodeURIComponent(v.brand)}`} className="font-semibold text-brand-dark hover:underline">
                                    Voir d&apos;autres {v.brand}
                                </Link>
                            </p>
                        ) : (
                            <div className="mt-5 flex flex-col gap-2.5">
                                {whatsapp && (
                                    <a
                                        href={`https://wa.me/${whatsapp}?text=${encodeURIComponent(waText)}`}
                                        target="_blank"
                                        rel="noopener noreferrer"
                                        className="inline-flex h-12 items-center justify-center gap-2 rounded-full bg-emerald px-5 text-sm font-semibold text-white hover:opacity-90"
                                    >
                                        <MessageCircle className="size-4" aria-hidden /> Écrire sur WhatsApp
                                    </a>
                                )}
                                <div className="rounded-2xl border border-line px-4 py-3">
                                    <p className="inline-flex items-center gap-2 text-sm font-semibold">
                                        <Smartphone className="size-4" aria-hidden /> Ouvrir dans l&apos;application
                                    </p>
                                    <p className="mt-1 text-xs leading-relaxed text-muted">
                                        Inspection, essai, visite vidéo et dossier de cession se font dans l&apos;application AutomaCI.
                                        Bientôt sur Android et iOS.
                                    </p>
                                </div>
                            </div>
                        )}
                    </div>
                    <p className="mt-4 px-1 text-xs leading-relaxed text-muted">
                        AutomaCI ne reçoit jamais le prix de vente : vous payez directement le vendeur, par virement, chèque de
                        banque ou compte séquestre (obligatoire au-delà de 5 000 000 FCFA).
                    </p>
                </aside>
            </div>
        </div>
    );
}
