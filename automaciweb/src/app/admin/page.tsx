"use client";

import { useQuery } from "@tanstack/react-query";
import Link from "next/link";
import { ListState } from "@/components/admin/dialogs";
import { PageHeader } from "@/components/admin/ui";
import { formatFCFA, INSPECTION_STATUS_LABEL, VEHICLE_STATUS_LABEL } from "@/lib/format";
import { cn } from "@/lib/utils/cn";
import { backofficeApi } from "@/services/backoffice";
import type { InspectionStatus, VehicleStatus } from "@/types/automaci";

function Counter({ href, label, value, hint, urgent = false }: { href: string; label: string; value: string | number; hint?: string; urgent?: boolean }) {
    return (
        <Link
            href={href}
            className={cn(
                "block rounded-3xl bg-surface p-5 shadow-soft transition hover:shadow-lift",
                urgent && "ring-2 ring-brand/40",
            )}
        >
            <p className="text-sm text-muted">{label}</p>
            <p className="mt-2 text-3xl font-bold tabular-nums">{value}</p>
            {hint && <p className="mt-1 text-xs text-muted">{hint}</p>}
        </Link>
    );
}

const VEHICLE_ORDER: VehicleStatus[] = ["soumis", "complet", "publie", "rejete", "vendu", "brouillon"];
const INSPECTION_ORDER: InspectionStatus[] = ["commandee", "payee", "assignee", "en_cours", "rapport_depose", "certifiee", "annulee"];

export default function AdminDashboardPage() {
    const { data, isLoading, isError, refetch } = useQuery({
        queryKey: ["backoffice-dashboard"],
        queryFn: backofficeApi.dashboard,
        refetchInterval: 60_000,
    });

    const vehicles = data?.vehicles_by_status ?? {};
    const inspections = data?.inspections_by_status ?? {};

    return (
        <div>
            <PageHeader title="Tableau de bord" hint="Ce qui attend une action d'abord, les totaux ensuite." />
            <div className="mt-6">
                <ListState loading={isLoading} error={isError} empty={false} emptyTitle="" onRetry={() => refetch()} />
            </div>
            {data && (
                <>
                    <h2 className="text-sm font-semibold tracking-wide text-muted uppercase">À traiter</h2>
                    <div className="mt-3 grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
                        <Counter href="/admin/kyc" label="Demandes KYC en attente" value={data.kyc_pending ?? 0} urgent={(data.kyc_pending ?? 0) > 0} />
                        <Counter
                            href="/admin/vehicules?status=soumis"
                            label="Véhicules à contrôler"
                            value={vehicles.soumis ?? 0}
                            urgent={(vehicles.soumis ?? 0) > 0}
                        />
                        <Counter
                            href="/admin/inspections?status=commandee"
                            label="Inspections à encaisser"
                            value={inspections.commandee ?? 0}
                            hint="Paiement à confirmer"
                            urgent={(inspections.commandee ?? 0) > 0}
                        />
                        <Counter
                            href="/admin/ventes?status=conclue"
                            label="Commissions dues"
                            value={formatFCFA(data.commissions_due ?? 0)}
                            hint="Ventes conclues, pas encore payées"
                        />
                    </div>

                    <h2 className="mt-8 text-sm font-semibold tracking-wide text-muted uppercase">Véhicules</h2>
                    <div className="mt-3 grid gap-4 grid-cols-2 lg:grid-cols-6">
                        {VEHICLE_ORDER.map((s) => (
                            <Counter key={s} href={`/admin/vehicules?status=${s}`} label={VEHICLE_STATUS_LABEL[s]} value={vehicles[s] ?? 0} />
                        ))}
                    </div>

                    <h2 className="mt-8 text-sm font-semibold tracking-wide text-muted uppercase">Inspections</h2>
                    <div className="mt-3 grid gap-4 grid-cols-2 lg:grid-cols-4">
                        {INSPECTION_ORDER.map((s) => (
                            <Counter key={s} href={`/admin/inspections?status=${s}`} label={INSPECTION_STATUS_LABEL[s]} value={inspections[s] ?? 0} />
                        ))}
                    </div>

                    <h2 className="mt-8 text-sm font-semibold tracking-wide text-muted uppercase">Ventes</h2>
                    <div className="mt-3 grid gap-4 grid-cols-2 lg:grid-cols-4">
                        <Counter href="/admin/ventes?status=ouverte" label="Ventes ouvertes" value={data.sales_open ?? 0} />
                        <Counter href="/admin/ventes?status=conclue" label="Ventes conclues" value={data.sales_concluded ?? 0} />
                    </div>
                </>
            )}
        </div>
    );
}
