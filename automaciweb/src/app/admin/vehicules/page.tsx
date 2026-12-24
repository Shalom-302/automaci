"use client";

import { keepPreviousData, useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { ExternalLink, FileText, Info } from "lucide-react";
import Link from "next/link";
import { useRouter, useSearchParams } from "next/navigation";
import { Suspense, useState } from "react";
import { toast } from "sonner";
import { ConfirmDialog, ListState, Pager, Tabs } from "@/components/admin/dialogs";
import { Badge, Card, PageHeader, Toggle } from "@/components/admin/ui";
import { Button } from "@/components/ui/button";
import { VehiclePhoto } from "@/components/vehicles/vehicle-photo";
import { apiErrorMessage } from "@/lib/api/client";
import {
    FUEL_LABEL,
    formatDate,
    formatFCFA,
    formatKm,
    ORIGIN_LABEL,
    shortHash,
    TRANSMISSION_LABEL,
    VEHICLE_DOCUMENT_LABEL,
    VEHICLE_STATUS_LABEL,
    VEHICLE_STATUS_TONE,
} from "@/lib/format";
import { openPrivateFile } from "@/lib/open-file";
import { backofficeApi } from "@/services/backoffice";
import type { BackofficeVehicle, VehicleStatus } from "@/types/automaci";

const STATUSES: VehicleStatus[] = ["soumis", "complet", "publie", "rejete", "vendu", "brouillon"];
const TABS = STATUSES.map((s) => ({ value: s, label: VEHICLE_STATUS_LABEL[s] }));

type Decision = "complet" | "publie" | "rejete";
type Pending = { vehicle: BackofficeVehicle; decision: Decision };

const CONFIRM: Record<Exclude<Decision, "rejete">, { title: string; message: string; label: string; done: string }> = {
    complet: {
        title: "Déclarer le dossier complet ?",
        message:
            "Vous attestez seulement que les pièces sont présentes et lisibles. Ce n'est pas un avis sur l'état mécanique : seul un garage agréé peut l'établir.",
        label: "Dossier complet",
        done: "Dossier déclaré complet.",
    },
    publie: {
        title: "Publier ce véhicule ?",
        message: "L'annonce devient visible du public et les alertes d'arrivage correspondantes sont envoyées.",
        label: "Publier",
        done: "Véhicule publié.",
    },
};

function AdminVehicles() {
    const qc = useQueryClient();
    const router = useRouter();
    const params = useSearchParams();
    const asked = params.get("status") as VehicleStatus | null;
    const status: VehicleStatus = asked && STATUSES.includes(asked) ? asked : "soumis";
    const [page, setPage] = useState(1);
    const [pending, setPending] = useState<Pending | null>(null);

    const { data, isLoading, isError, refetch } = useQuery({
        queryKey: ["backoffice-vehicles", status, page],
        queryFn: () => backofficeApi.vehicles({ status, page, size: 20 }),
        placeholderData: keepPreviousData,
    });

    const refresh = () => {
        qc.invalidateQueries({ queryKey: ["backoffice-vehicles"] });
        qc.invalidateQueries({ queryKey: ["backoffice-dashboard"] });
    };

    const review = useMutation({
        mutationFn: ({ id, decision, note }: { id: number; decision: Decision; note?: string }) =>
            backofficeApi.reviewVehicle(id, { decision, note }),
        onSuccess: (_res, vars) => {
            toast.success(vars.decision === "rejete" ? "Véhicule renvoyé à corriger." : CONFIRM[vars.decision].done);
            setPending(null);
            refresh();
        },
        onError: (e) => toast.error(apiErrorMessage(e)),
    });

    const feature = useMutation({
        mutationFn: ({ id, value }: { id: number; value: boolean }) => backofficeApi.setFeatured(id, value),
        onSuccess: (_res, vars) => {
            toast.success(vars.value ? "Véhicule mis en avant (Top Parc)." : "Mise en avant retirée.");
            refresh();
        },
        onError: (e) => toast.error(apiErrorMessage(e)),
    });

    const items = data?.items ?? [];

    return (
        <div>
            <PageHeader
                title="Véhicules"
                hint="Vous contrôlez la lisibilité et la complétude des pièces, jamais l'état mécanique. Le score et le badge ne viennent que d'un garage agréé."
            />
            <div className="mt-5">
                <Tabs
                    value={status}
                    options={TABS}
                    label="Statut du véhicule"
                    onChange={(s) => {
                        setPage(1);
                        router.replace(`/admin/vehicules?status=${s}`);
                    }}
                />
            </div>

            <div className="mt-5 space-y-4">
                <ListState
                    loading={isLoading}
                    error={isError}
                    empty={!!data && items.length === 0}
                    emptyTitle={`Aucun véhicule « ${VEHICLE_STATUS_LABEL[status]} »`}
                    onRetry={() => refetch()}
                />
                {items.map((v) => {
                    const title = `${v.brand} ${v.model} ${v.year}`;
                    const documents = v.documents ?? [];
                    const missing = v.missing ?? [];
                    const photos = v.photos ?? [];
                    const owner = v.owner?.business_name || v.owner?.full_name || `Collaborateur n° ${v.owner_id}`;
                    return (
                        <Card key={v.id}>
                            <div className="flex flex-col gap-4 sm:flex-row">
                                <VehiclePhoto photoKey={photos[0]} alt={title} className="aspect-[4/3] w-full shrink-0 rounded-2xl sm:w-44" />
                                <div className="min-w-0 flex-1">
                                    <div className="flex flex-wrap items-start justify-between gap-2">
                                        <div>
                                            <p className="font-semibold">{title}</p>
                                            <p className="mt-0.5 font-bold tabular-nums">{formatFCFA(v.price)}</p>
                                        </div>
                                        <div className="flex flex-wrap items-center gap-2">
                                            {v.is_inspected && <Badge tone="bg-emerald text-white">Inspecté {v.inspection_score}/100</Badge>}
                                            <Badge tone={VEHICLE_STATUS_TONE[v.status]}>{VEHICLE_STATUS_LABEL[v.status] ?? v.status}</Badge>
                                        </div>
                                    </div>
                                    <p className="mt-2 text-sm text-muted">
                                        {[
                                            formatKm(v.mileage_km),
                                            FUEL_LABEL[v.fuel] ?? v.fuel,
                                            TRANSMISSION_LABEL[v.transmission] ?? v.transmission,
                                            ORIGIN_LABEL[v.origin] ?? v.origin,
                                            [v.commune, v.quartier].filter(Boolean).join(", "),
                                        ].join(" · ")}
                                    </p>
                                    <p className="mt-1 text-sm text-muted">
                                        {owner} · {photos.length} photo{photos.length > 1 ? "s" : ""}
                                        {v.vin ? ` · VIN ${v.vin}` : " · VIN non renseigné"}
                                    </p>
                                    {(v.status === "publie" || v.status === "vendu") && (
                                        <Link
                                            href={`/vehicules/${v.id}`}
                                            target="_blank"
                                            className="mt-1 inline-flex items-center gap-1 text-sm font-medium text-brand-dark hover:underline"
                                        >
                                            Voir l&apos;annonce <ExternalLink className="size-3.5" aria-hidden />
                                        </Link>
                                    )}
                                </div>
                            </div>

                            <div className="mt-4">
                                <p className="text-xs font-semibold tracking-wide text-muted uppercase">Pièces archivées</p>
                                {documents.length === 0 ? (
                                    <p className="mt-2 text-sm text-muted">Aucune pièce déposée.</p>
                                ) : (
                                    <ul className="mt-2 flex flex-wrap gap-2">
                                        {documents.map((d) => (
                                            <li key={d.id}>
                                                <button
                                                    type="button"
                                                    onClick={() => openPrivateFile(() => backofficeApi.vehicleDocument(v.id, d.id))}
                                                    title={`SHA-256 ${d.sha256} · déposée le ${formatDate(d.uploaded_at)}${
                                                        d.latitude != null && d.longitude != null ? ` · GPS ${d.latitude}, ${d.longitude}` : ""
                                                    }`}
                                                    className="inline-flex cursor-pointer items-center gap-2 rounded-xl border border-line bg-surface px-3 py-2 text-left text-sm hover:border-brand"
                                                >
                                                    <FileText className="size-4 shrink-0 text-muted" aria-hidden />
                                                    <span>
                                                        <span className="block font-medium">{VEHICLE_DOCUMENT_LABEL[d.kind] ?? d.kind}</span>
                                                        <span className="block font-mono text-[11px] text-muted">{shortHash(d.sha256)}</span>
                                                    </span>
                                                </button>
                                            </li>
                                        ))}
                                    </ul>
                                )}
                                {missing.length > 0 && (
                                    <p className="mt-3 rounded-xl bg-red-50 px-3 py-2 text-sm text-red-800">
                                        Pièces manquantes : {missing.map((k) => VEHICLE_DOCUMENT_LABEL[k] ?? k).join(", ")}.
                                    </p>
                                )}
                            </div>

                            {v.review_note && (
                                <p className="mt-3 rounded-xl bg-soft px-3 py-2 text-sm">
                                    Note du contrôle : {v.review_note}
                                </p>
                            )}

                            {(v.status === "soumis" || v.status === "complet") && (
                                <p className="mt-4 flex items-start gap-2 rounded-xl bg-brand-soft px-3 py-2 text-sm text-ink">
                                    <Info className="mt-0.5 size-4 shrink-0 text-brand-dark" aria-hidden />
                                    <span>
                                        Ce contrôle porte sur la <strong>lisibilité</strong> et la <strong>complétude</strong> des pièces,
                                        jamais sur l&apos;état mécanique : seul un garage agréé l&apos;atteste.
                                    </span>
                                </p>
                            )}

                            <div className="mt-4 flex flex-wrap items-center justify-end gap-2">
                                {v.status === "publie" && (
                                    <label className="mr-auto inline-flex items-center gap-2.5 text-sm font-medium">
                                        <Toggle
                                            checked={v.is_featured}
                                            label="Mettre en avant (Top Parc)"
                                            onChange={(value) => feature.mutate({ id: v.id, value })}
                                        />
                                        Mis en avant (Top Parc)
                                    </label>
                                )}
                                {(v.status === "soumis" || v.status === "complet" || v.status === "publie") && (
                                    <Button variant="danger" size="sm" onClick={() => setPending({ vehicle: v, decision: "rejete" })}>
                                        {v.status === "publie" ? "Retirer de la vente" : "Renvoyer à corriger"}
                                    </Button>
                                )}
                                {v.status === "soumis" && (
                                    <Button
                                        size="sm"
                                        disabled={missing.length > 0}
                                        title={missing.length > 0 ? "Des pièces obligatoires manquent." : undefined}
                                        onClick={() => setPending({ vehicle: v, decision: "complet" })}
                                    >
                                        Dossier complet
                                    </Button>
                                )}
                                {v.status === "complet" && (
                                    <Button size="sm" onClick={() => setPending({ vehicle: v, decision: "publie" })}>
                                        Publier
                                    </Button>
                                )}
                            </div>
                        </Card>
                    );
                })}
            </div>

            {data && <Pager page={page} total={data.total} size={data.size || 20} onPage={setPage} />}

            {pending && pending.decision !== "rejete" && (
                <ConfirmDialog
                    title={CONFIRM[pending.decision].title}
                    message={CONFIRM[pending.decision].message}
                    confirmLabel={CONFIRM[pending.decision].label}
                    loading={review.isPending}
                    onClose={() => setPending(null)}
                    onConfirm={() => review.mutate({ id: pending.vehicle.id, decision: pending.decision })}
                />
            )}
            {pending && pending.decision === "rejete" && (
                <ConfirmDialog
                    title={pending.vehicle.status === "publie" ? "Retirer ce véhicule de la vente ?" : "Renvoyer ce dossier à corriger ?"}
                    message="La note est transmise au collaborateur. Elle porte sur les pièces et les informations, pas sur l'état mécanique."
                    confirmLabel={pending.vehicle.status === "publie" ? "Retirer" : "Renvoyer"}
                    danger
                    loading={review.isPending}
                    reason={{ label: "Note pour le collaborateur", placeholder: "Carte grise illisible, mandat non signé…", required: true }}
                    onClose={() => setPending(null)}
                    onConfirm={(note) => review.mutate({ id: pending.vehicle.id, decision: "rejete", note })}
                />
            )}
        </div>
    );
}

export default function AdminVehiclesPage() {
    return (
        <Suspense>
            <AdminVehicles />
        </Suspense>
    );
}
