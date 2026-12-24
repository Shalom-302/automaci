"use client";

import { keepPreviousData, useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useRouter, useSearchParams } from "next/navigation";
import { Suspense, useState } from "react";
import { toast } from "sonner";
import { ConfirmDialog, ListState, Pager } from "@/components/admin/dialogs";
import { Badge, Drawer, field, PageHeader } from "@/components/admin/ui";
import { Button } from "@/components/ui/button";
import { apiErrorMessage } from "@/lib/api/client";
import { formatDate, formatFCFA, formatPhone, INSPECTION_STATUS_LABEL, INSPECTION_STATUS_TONE } from "@/lib/format";
import { backofficeApi } from "@/services/backoffice";
import type { Inspection, InspectionStatus } from "@/types/automaci";

const STATUSES = Object.keys(INSPECTION_STATUS_LABEL) as InspectionStatus[];
// Contract: the administrator assigns and cancels before `en_cours` only.
const CANCELLABLE: InspectionStatus[] = ["commandee", "payee", "assignee"];
const ASSIGNABLE: InspectionStatus[] = ["payee", "assignee"];

type Action = { kind: "payment" | "assign" | "cancel"; inspection: Inspection };

function AdminInspections() {
    const qc = useQueryClient();
    const router = useRouter();
    const params = useSearchParams();
    const asked = params.get("status") as InspectionStatus | null;
    const status = asked && STATUSES.includes(asked) ? asked : undefined;
    const [page, setPage] = useState(1);
    const [action, setAction] = useState<Action | null>(null);
    const [reference, setReference] = useState("");
    const [garageId, setGarageId] = useState("");

    const { data, isLoading, isError, refetch } = useQuery({
        queryKey: ["backoffice-inspections", status ?? "", page],
        queryFn: () => backofficeApi.inspections({ status, page, size: 20 }),
        placeholderData: keepPreviousData,
    });
    const garages = useQuery({ queryKey: ["backoffice-garages"], queryFn: backofficeApi.garages });

    const done = (message: string) => {
        toast.success(message);
        setAction(null);
        qc.invalidateQueries({ queryKey: ["backoffice-inspections"] });
        qc.invalidateQueries({ queryKey: ["backoffice-dashboard"] });
    };
    const onError = (e: unknown) => toast.error(apiErrorMessage(e));

    const pay = useMutation({
        mutationFn: ({ id, ref }: { id: number; ref: string }) => backofficeApi.confirmPayment(id, ref),
        onSuccess: (res) =>
            done(res?.status === "assignee" ? "Paiement confirmé, garage désigné." : "Paiement confirmé. Aucun garage trouvé : affectez-en un."),
        onError,
    });
    const assign = useMutation({
        mutationFn: ({ id, garage }: { id: number; garage: number }) => backofficeApi.assignInspection(id, garage),
        onSuccess: () => done("Garage affecté."),
        onError,
    });
    const cancel = useMutation({
        mutationFn: (id: number) => backofficeApi.cancelInspection(id),
        onSuccess: () => done("Inspection annulée."),
        onError,
    });

    const open = (kind: Action["kind"], inspection: Inspection) => {
        setReference("");
        setGarageId(inspection.garage ? String(inspection.garage.id) : "");
        setAction({ kind, inspection });
    };

    const items = data?.items ?? [];
    const activeGarages = (garages.data ?? []).filter((g) => g.is_active);

    return (
        <div>
            <PageHeader
                title="Inspections Automa Check"
                hint="Le forfait est payé hors application : confirmez-le avec sa référence. Le garage affecté réalise et signe seul le rapport."
            />
            <div className="mt-5">
                <select
                    aria-label="Statut"
                    className="h-10 cursor-pointer rounded-xl border border-line bg-surface px-3 text-sm"
                    value={status ?? ""}
                    onChange={(e) => {
                        setPage(1);
                        router.replace(e.target.value ? `/admin/inspections?status=${e.target.value}` : "/admin/inspections");
                    }}
                >
                    <option value="">Tous les statuts</option>
                    {STATUSES.map((s) => (
                        <option key={s} value={s}>
                            {INSPECTION_STATUS_LABEL[s]}
                        </option>
                    ))}
                </select>
            </div>

            <div className="mt-5">
                <ListState
                    loading={isLoading}
                    error={isError}
                    empty={!!data && items.length === 0}
                    emptyTitle="Aucune inspection"
                    emptyHint={status ? "Aucune inspection dans cet état." : "Les commandes des acheteurs apparaîtront ici."}
                    onRetry={() => refetch()}
                />
            </div>

            {items.length > 0 && (
                <div className="overflow-hidden rounded-3xl bg-surface shadow-soft">
                    <div className="overflow-x-auto">
                        <table className="w-full min-w-[860px] text-left text-sm">
                            <thead className="bg-soft text-xs tracking-wide text-muted uppercase">
                                <tr>
                                    <th className="px-4 py-3 font-semibold">Inspection</th>
                                    <th className="px-4 py-3 font-semibold">Véhicule</th>
                                    <th className="px-4 py-3 font-semibold">Acheteur</th>
                                    <th className="px-4 py-3 font-semibold">Garage</th>
                                    <th className="px-4 py-3 font-semibold">Forfait</th>
                                    <th className="px-4 py-3 font-semibold">Statut</th>
                                    <th className="px-4 py-3" />
                                </tr>
                            </thead>
                            <tbody className="divide-y">
                                {items.map((i) => (
                                    <tr key={i.id} className="align-top">
                                        <td className="px-4 py-3">
                                            <span className="font-semibold">n° {i.id}</span>
                                            <span className="block text-xs text-muted">{formatDate(i.created_time)}</span>
                                        </td>
                                        <td className="px-4 py-3">
                                            {i.vehicle ? `${i.vehicle.brand} ${i.vehicle.model} ${i.vehicle.year}` : `Véhicule n° ${i.vehicle_id}`}
                                            {i.vehicle?.commune && <span className="block text-xs text-muted">{i.vehicle.commune}</span>}
                                            {i.vehicle?.vin && <span className="block font-mono text-xs text-muted">VIN {i.vehicle.vin}</span>}
                                        </td>
                                        <td className="px-4 py-3">
                                            {i.buyer?.full_name || `Acheteur n° ${i.buyer_id}`}
                                            {i.buyer?.phone && <span className="block text-xs text-muted">{formatPhone(i.buyer.phone)}</span>}
                                        </td>
                                        <td className="px-4 py-3">{i.garage?.name ?? <span className="text-muted">Non désigné</span>}</td>
                                        <td className="px-4 py-3 whitespace-nowrap">
                                            <span className="font-semibold tabular-nums">{formatFCFA(i.price)}</span>
                                            {i.payment_reference && <span className="block text-xs text-muted">Réf. {i.payment_reference}</span>}
                                        </td>
                                        <td className="px-4 py-3">
                                            <Badge tone={INSPECTION_STATUS_TONE[i.status]}>{INSPECTION_STATUS_LABEL[i.status] ?? i.status}</Badge>
                                            {i.status === "certifiee" && i.score != null && (
                                                <span className="mt-1 block text-xs font-semibold text-emerald">{i.score}/100</span>
                                            )}
                                        </td>
                                        <td className="px-4 py-3">
                                            <div className="flex flex-wrap justify-end gap-1.5">
                                                {i.status === "commandee" && (
                                                    <Button size="sm" onClick={() => open("payment", i)}>
                                                        Confirmer le paiement
                                                    </Button>
                                                )}
                                                {ASSIGNABLE.includes(i.status) && (
                                                    <Button size="sm" variant="outline" onClick={() => open("assign", i)}>
                                                        {i.garage ? "Changer de garage" : "Affecter"}
                                                    </Button>
                                                )}
                                                {CANCELLABLE.includes(i.status) && (
                                                    <Button size="sm" variant="danger" onClick={() => open("cancel", i)}>
                                                        Annuler
                                                    </Button>
                                                )}
                                            </div>
                                        </td>
                                    </tr>
                                ))}
                            </tbody>
                        </table>
                    </div>
                </div>
            )}

            {data && <Pager page={page} total={data.total} size={data.size || 20} onPage={setPage} />}

            {action?.kind === "payment" && (
                <Drawer title={`Confirmer le paiement de l'inspection n° ${action.inspection.id}`} onClose={() => setAction(null)}>
                    <form
                        className="mt-6 space-y-4"
                        onSubmit={(e) => {
                            e.preventDefault();
                            if (reference.trim().length >= 2) pay.mutate({ id: action.inspection.id, ref: reference.trim() });
                        }}
                    >
                        <p className="text-sm text-muted">
                            Forfait attendu : <span className="font-semibold text-ink">{formatFCFA(action.inspection.price)}</span>. Ne confirmez
                            qu&apos;après avoir constaté l&apos;encaissement. Un garage sera désigné automatiquement s&apos;il y en a un.
                        </p>
                        <label className="block text-sm font-medium">
                            Référence du paiement <span className="text-red-600">*</span>
                            <input
                                autoFocus
                                className={field}
                                value={reference}
                                onChange={(e) => setReference(e.target.value)}
                                placeholder="Identifiant de la transaction"
                                maxLength={120}
                                required
                            />
                        </label>
                        <div className="flex justify-end gap-2 pt-2">
                            <Button type="button" variant="ghost" onClick={() => setAction(null)}>
                                Annuler
                            </Button>
                            <Button type="submit" loading={pay.isPending} disabled={reference.trim().length < 2}>
                                Confirmer le paiement
                            </Button>
                        </div>
                    </form>
                </Drawer>
            )}

            {action?.kind === "assign" && (
                <Drawer title={`Affecter l'inspection n° ${action.inspection.id}`} onClose={() => setAction(null)}>
                    <form
                        className="mt-6 space-y-4"
                        onSubmit={(e) => {
                            e.preventDefault();
                            if (garageId) assign.mutate({ id: action.inspection.id, garage: Number(garageId) });
                        }}
                    >
                        {garages.isError ? (
                            <p className="rounded-xl bg-red-50 px-3 py-2 text-sm text-red-800">Impossible de charger les garages. Réessayez.</p>
                        ) : garages.isLoading ? (
                            <div className="h-11 animate-pulse rounded-xl bg-soft" />
                        ) : activeGarages.length === 0 ? (
                            <p className="rounded-xl bg-soft px-3 py-2 text-sm">Aucun garage actif. Ajoutez-en un dans « Garages ».</p>
                        ) : (
                            <label className="block text-sm font-medium">
                                Garage agréé <span className="text-red-600">*</span>
                                <select className={field} value={garageId} onChange={(e) => setGarageId(e.target.value)} required>
                                    <option value="">Choisir</option>
                                    {activeGarages.map((g) => (
                                        <option key={g.id} value={g.id}>
                                            {g.name} · {g.commune}
                                        </option>
                                    ))}
                                </select>
                            </label>
                        )}
                        <div className="flex justify-end gap-2 pt-2">
                            <Button type="button" variant="ghost" onClick={() => setAction(null)}>
                                Annuler
                            </Button>
                            <Button type="submit" loading={assign.isPending} disabled={!garageId}>
                                Affecter
                            </Button>
                        </div>
                    </form>
                </Drawer>
            )}

            {action?.kind === "cancel" && (
                <ConfirmDialog
                    title={`Annuler l'inspection n° ${action.inspection.id} ?`}
                    message={
                        action.inspection.status === "commandee"
                            ? "L'acheteur devra passer une nouvelle commande."
                            : "Le paiement a déjà été confirmé : le remboursement du forfait se règle hors application."
                    }
                    confirmLabel="Annuler l'inspection"
                    danger
                    loading={cancel.isPending}
                    onClose={() => setAction(null)}
                    onConfirm={() => cancel.mutate(action.inspection.id)}
                />
            )}
        </div>
    );
}

export default function AdminInspectionsPage() {
    return (
        <Suspense>
            <AdminInspections />
        </Suspense>
    );
}
