"use client";

import { keepPreviousData, useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { useRouter, useSearchParams } from "next/navigation";
import { Suspense, useState } from "react";
import { toast } from "sonner";
import { ConfirmDialog, ListState, Pager } from "@/components/admin/dialogs";
import { Badge, PageHeader } from "@/components/admin/ui";
import { Button } from "@/components/ui/button";
import { apiErrorMessage } from "@/lib/api/client";
import {
    COMMISSION_STATUS_LABEL,
    COMMISSION_STATUS_TONE,
    formatDate,
    formatFCFA,
    PAYMENT_METHOD_LABEL,
    SALE_STATUS_LABEL,
    SALE_STATUS_TONE,
} from "@/lib/format";
import { backofficeApi } from "@/services/backoffice";
import type { Sale, SaleStatus } from "@/types/automaci";

const STATUSES = Object.keys(SALE_STATUS_LABEL) as SaleStatus[];

type Pending = { sale: Sale; status: "validee" | "payee" };

function AdminSales() {
    const qc = useQueryClient();
    const router = useRouter();
    const params = useSearchParams();
    const asked = params.get("status") as SaleStatus | null;
    const status = asked && STATUSES.includes(asked) ? asked : undefined;
    const [page, setPage] = useState(1);
    const [pending, setPending] = useState<Pending | null>(null);

    const { data, isLoading, isError, refetch } = useQuery({
        queryKey: ["backoffice-sales", status ?? "", page],
        queryFn: () => backofficeApi.sales({ status, page, size: 20 }),
        placeholderData: keepPreviousData,
    });

    const commission = useMutation({
        mutationFn: ({ id, next }: { id: number; next: "validee" | "payee" }) => backofficeApi.setCommission(id, next),
        onSuccess: (_res, vars) => {
            toast.success(vars.next === "validee" ? "Commission validée." : "Commission marquée payée.");
            setPending(null);
            qc.invalidateQueries({ queryKey: ["backoffice-sales"] });
            qc.invalidateQueries({ queryKey: ["backoffice-dashboard"] });
        },
        onError: (e) => toast.error(apiErrorMessage(e)),
    });

    const items = data?.items ?? [];

    return (
        <div>
            <PageHeader
                title="Ventes et commissions"
                hint="AutomaCI ne reçoit jamais le prix d'une vente : seul le mode de paiement déclaré est enregistré. Vous validez puis réglez la commission du collaborateur."
            />
            <div className="mt-5">
                <select
                    aria-label="Statut"
                    className="h-10 cursor-pointer rounded-xl border border-line bg-surface px-3 text-sm"
                    value={status ?? ""}
                    onChange={(e) => {
                        setPage(1);
                        router.replace(e.target.value ? `/admin/ventes?status=${e.target.value}` : "/admin/ventes");
                    }}
                >
                    <option value="">Tous les statuts</option>
                    {STATUSES.map((s) => (
                        <option key={s} value={s}>
                            {SALE_STATUS_LABEL[s]}
                        </option>
                    ))}
                </select>
            </div>

            <div className="mt-5">
                <ListState
                    loading={isLoading}
                    error={isError}
                    empty={!!data && items.length === 0}
                    emptyTitle="Aucune vente"
                    emptyHint={status ? "Aucune vente dans cet état." : "Les dossiers de cession ouverts par les acheteurs apparaîtront ici."}
                    onRetry={() => refetch()}
                />
            </div>

            {items.length > 0 && (
                <div className="overflow-hidden rounded-3xl bg-surface shadow-soft">
                    <div className="overflow-x-auto">
                        <table className="w-full min-w-[900px] text-left text-sm">
                            <thead className="bg-soft text-xs tracking-wide text-muted uppercase">
                                <tr>
                                    <th className="px-4 py-3 font-semibold">Vente</th>
                                    <th className="px-4 py-3 font-semibold">Véhicule</th>
                                    <th className="px-4 py-3 font-semibold">Parties</th>
                                    <th className="px-4 py-3 font-semibold">Prix convenu</th>
                                    <th className="px-4 py-3 font-semibold">Statut</th>
                                    <th className="px-4 py-3 font-semibold">Commission</th>
                                    <th className="px-4 py-3" />
                                </tr>
                            </thead>
                            <tbody className="divide-y">
                                {items.map((s) => (
                                    <tr key={s.id} className="align-top">
                                        <td className="px-4 py-3">
                                            <span className="font-semibold">n° {s.id}</span>
                                            <span className="block text-xs text-muted">{formatDate(s.created_time)}</span>
                                        </td>
                                        <td className="px-4 py-3">
                                            {s.vehicle ? `${s.vehicle.brand} ${s.vehicle.model} ${s.vehicle.year}` : `Véhicule n° ${s.vehicle_id}`}
                                        </td>
                                        <td className="px-4 py-3">
                                            <span className="block">Acheteur : {s.buyer_full_name}</span>
                                            <span className="block text-xs text-muted">
                                                Vendeur : {s.seller_full_name || "à compléter par le collaborateur"}
                                            </span>
                                            {s.collaborator && (
                                                <span className="block text-xs text-muted">
                                                    Collaborateur : {s.collaborator.business_name || s.collaborator.full_name}
                                                </span>
                                            )}
                                        </td>
                                        <td className="px-4 py-3 whitespace-nowrap">
                                            <span className="font-semibold tabular-nums">{formatFCFA(s.agreed_price)}</span>
                                            <span className="block text-xs text-muted">{PAYMENT_METHOD_LABEL[s.payment_method] ?? s.payment_method}</span>
                                        </td>
                                        <td className="px-4 py-3">
                                            <Badge tone={SALE_STATUS_TONE[s.status]}>{SALE_STATUS_LABEL[s.status] ?? s.status}</Badge>
                                            {s.concluded_at && <span className="mt-1 block text-xs text-muted">{formatDate(s.concluded_at)}</span>}
                                        </td>
                                        <td className="px-4 py-3 whitespace-nowrap">
                                            <span className="font-semibold tabular-nums">{formatFCFA(s.commission_amount)}</span>
                                            <span className="text-xs text-muted"> ({s.commission_rate} %)</span>
                                            <span className="mt-1 block">
                                                <Badge tone={COMMISSION_STATUS_TONE[s.commission_status]}>
                                                    {COMMISSION_STATUS_LABEL[s.commission_status] ?? s.commission_status}
                                                </Badge>
                                            </span>
                                        </td>
                                        <td className="px-4 py-3 text-right">
                                            {s.status === "conclue" && s.commission_status === "estimee" && (
                                                <Button size="sm" onClick={() => setPending({ sale: s, status: "validee" })}>
                                                    Valider la commission
                                                </Button>
                                            )}
                                            {s.status === "conclue" && s.commission_status === "validee" && (
                                                <Button size="sm" onClick={() => setPending({ sale: s, status: "payee" })}>
                                                    Marquer payée
                                                </Button>
                                            )}
                                        </td>
                                    </tr>
                                ))}
                            </tbody>
                        </table>
                    </div>
                </div>
            )}

            {data && <Pager page={page} total={data.total} size={data.size || 20} onPage={setPage} />}

            {pending && (
                <ConfirmDialog
                    title={pending.status === "validee" ? "Valider cette commission ?" : "Marquer cette commission payée ?"}
                    message={
                        <>
                            {formatFCFA(pending.sale.commission_amount)} pour la vente n° {pending.sale.id}.{" "}
                            {pending.status === "validee"
                                ? "Elle devient due au collaborateur."
                                : "Confirmez seulement après avoir réglé le collaborateur : cette étape ne se défait pas ici."}
                        </>
                    }
                    confirmLabel={pending.status === "validee" ? "Valider" : "Marquer payée"}
                    loading={commission.isPending}
                    onClose={() => setPending(null)}
                    onConfirm={() => commission.mutate({ id: pending.sale.id, next: pending.status })}
                />
            )}
        </div>
    );
}

export default function AdminSalesPage() {
    return (
        <Suspense>
            <AdminSales />
        </Suspense>
    );
}
