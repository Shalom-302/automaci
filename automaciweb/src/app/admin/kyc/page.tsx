"use client";

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { FileText } from "lucide-react";
import { useState } from "react";
import { toast } from "sonner";
import { ConfirmDialog, ListState, Tabs } from "@/components/admin/dialogs";
import { Badge, Card, PageHeader } from "@/components/admin/ui";
import { Button } from "@/components/ui/button";
import { apiErrorMessage } from "@/lib/api/client";
import {
    COLLABORATOR_KIND_LABEL,
    formatDate,
    formatPhone,
    KYC_DOCUMENT_LABEL,
    KYC_REQUIRED,
    KYC_STATUS_LABEL,
    KYC_STATUS_TONE,
    shortHash,
} from "@/lib/format";
import { openPrivateFile } from "@/lib/open-file";
import { backofficeApi } from "@/services/backoffice";
import type { KycProfile, KycStatus } from "@/types/automaci";

const TABS: { value: KycStatus; label: string }[] = [
    { value: "en_attente", label: "En attente" },
    { value: "approuve", label: "Approuvés" },
    { value: "rejete", label: "Rejetés" },
];

type Pending = { profile: KycProfile; decision: "approuve" | "rejete" };

export default function AdminKycPage() {
    const qc = useQueryClient();
    const [status, setStatus] = useState<KycStatus>("en_attente");
    const [pending, setPending] = useState<Pending | null>(null);

    const { data, isLoading, isError, refetch } = useQuery({
        queryKey: ["backoffice-kyc", status],
        queryFn: () => backofficeApi.kyc(status),
    });

    const review = useMutation({
        mutationFn: ({ id, decision, note }: { id: number; decision: "approuve" | "rejete"; note?: string }) =>
            backofficeApi.reviewKyc(id, { decision, note }),
        onSuccess: (_res, vars) => {
            toast.success(vars.decision === "approuve" ? "Demande approuvée : le rôle collaborateur est attribué." : "Demande rejetée.");
            setPending(null);
            qc.invalidateQueries({ queryKey: ["backoffice-kyc"] });
            qc.invalidateQueries({ queryKey: ["backoffice-dashboard"] });
        },
        onError: (e) => toast.error(apiErrorMessage(e)),
    });

    const profiles = data ?? [];

    return (
        <div>
            <PageHeader
                title="KYC des collaborateurs"
                hint="Vérifiez l'identité des démarcheurs et des parcs. Approuver attribue le rôle collaborateur ; rejeter exige un motif et retire le rôle."
            />
            <div className="mt-5">
                <Tabs value={status} options={TABS} onChange={setStatus} label="Statut de la demande" />
            </div>

            <div className="mt-5 space-y-4">
                <ListState
                    loading={isLoading}
                    error={isError}
                    empty={!!data && profiles.length === 0}
                    emptyTitle="Aucune demande dans cet état"
                    onRetry={() => refetch()}
                />
                {profiles.map((p) => {
                    const documents = p.documents ?? [];
                    const have = new Set(documents.map((d) => d.kind));
                    // The API says what is missing; the local rule is only a fallback.
                    const missing = p.missing_documents ?? (KYC_REQUIRED[p.kind] ?? []).filter((k) => !have.has(k));
                    return (
                        <Card key={p.id}>
                            <div className="flex flex-wrap items-start justify-between gap-3">
                                <div>
                                    <p className="font-semibold">{p.business_name || p.user?.full_name || `Utilisateur n° ${p.user_id}`}</p>
                                    <p className="mt-0.5 text-sm text-muted">
                                        {COLLABORATOR_KIND_LABEL[p.kind] ?? p.kind}
                                        {p.business_name && p.user?.full_name ? ` · ${p.user.full_name}` : ""}
                                    </p>
                                    <p className="mt-1 text-sm text-muted">
                                        {[
                                            p.user?.phone ? formatPhone(p.user.phone) : null,
                                            p.whatsapp ? `WhatsApp ${formatPhone(p.whatsapp)}` : null,
                                            p.zone ? `Zone : ${p.zone}` : null,
                                        ]
                                            .filter(Boolean)
                                            .join(" · ")}
                                    </p>
                                </div>
                                <Badge tone={KYC_STATUS_TONE[p.kyc_status]}>{KYC_STATUS_LABEL[p.kyc_status] ?? p.kyc_status}</Badge>
                            </div>

                            <p className="mt-3 text-xs text-muted">
                                Demande du {formatDate(p.created_time)}
                                {p.charter_accepted_at ? ` · charte acceptée le ${formatDate(p.charter_accepted_at)}` : " · charte non acceptée"}
                            </p>

                            <div className="mt-4">
                                <p className="text-xs font-semibold tracking-wide text-muted uppercase">Pièces</p>
                                {documents.length === 0 ? (
                                    <p className="mt-2 text-sm text-muted">Aucune pièce déposée.</p>
                                ) : (
                                    <ul className="mt-2 flex flex-wrap gap-2">
                                        {documents.map((d) => (
                                            <li key={d.id}>
                                                <button
                                                    type="button"
                                                    onClick={() => openPrivateFile(() => backofficeApi.kycDocument(p.id, d.id))}
                                                    title={`SHA-256 ${d.sha256} · déposée le ${formatDate(d.uploaded_at)}`}
                                                    className="inline-flex cursor-pointer items-center gap-2 rounded-xl border border-line bg-surface px-3 py-2 text-left text-sm hover:border-brand"
                                                >
                                                    <FileText className="size-4 shrink-0 text-muted" aria-hidden />
                                                    <span>
                                                        <span className="block font-medium">{KYC_DOCUMENT_LABEL[d.kind] ?? d.kind}</span>
                                                        <span className="block font-mono text-[11px] text-muted">{shortHash(d.sha256)}</span>
                                                    </span>
                                                </button>
                                            </li>
                                        ))}
                                    </ul>
                                )}
                                {missing.length > 0 && (
                                    <p className="mt-3 rounded-xl bg-red-50 px-3 py-2 text-sm text-red-800">
                                        Demande incomplète, il manque : {missing.map((k) => KYC_DOCUMENT_LABEL[k] ?? k).join(", ")}.
                                    </p>
                                )}
                            </div>

                            {p.kyc_status === "rejete" && p.kyc_note && (
                                <p className="mt-3 rounded-xl bg-soft px-3 py-2 text-sm">Motif du rejet : {p.kyc_note}</p>
                            )}

                            <div className="mt-4 flex flex-wrap justify-end gap-2">
                                {p.kyc_status !== "rejete" && (
                                    <Button variant="danger" size="sm" onClick={() => setPending({ profile: p, decision: "rejete" })}>
                                        {p.kyc_status === "approuve" ? "Retirer l'agrément" : "Rejeter"}
                                    </Button>
                                )}
                                {p.kyc_status !== "approuve" && (
                                    <Button
                                        size="sm"
                                        disabled={missing.length > 0}
                                        title={missing.length > 0 ? "La demande doit être complète pour être approuvée." : undefined}
                                        onClick={() => setPending({ profile: p, decision: "approuve" })}
                                    >
                                        Approuver
                                    </Button>
                                )}
                            </div>
                        </Card>
                    );
                })}
            </div>

            {pending && pending.decision === "approuve" && (
                <ConfirmDialog
                    title="Approuver cette demande ?"
                    message="Vous confirmez avoir ouvert et lu chaque pièce. Le compte recevra le rôle collaborateur et pourra soumettre des véhicules."
                    confirmLabel="Approuver"
                    loading={review.isPending}
                    onClose={() => setPending(null)}
                    onConfirm={() => review.mutate({ id: pending.profile.id, decision: "approuve" })}
                />
            )}
            {pending && pending.decision === "rejete" && (
                <ConfirmDialog
                    title="Rejeter cette demande ?"
                    message="Le motif est transmis au demandeur. Le rôle collaborateur lui est retiré."
                    confirmLabel="Rejeter"
                    danger
                    loading={review.isPending}
                    reason={{ label: "Motif du rejet", placeholder: "Pièce d'identité illisible, selfie manquant…", required: true }}
                    onClose={() => setPending(null)}
                    onConfirm={(note) => review.mutate({ id: pending.profile.id, decision: "rejete", note })}
                />
            )}
        </div>
    );
}
