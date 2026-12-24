"use client";

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Pencil, Plus } from "lucide-react";
import { useState } from "react";
import { toast } from "sonner";
import { ConfirmDialog, ListState } from "@/components/admin/dialogs";
import { Badge, Drawer, field, PageHeader, Toggle } from "@/components/admin/ui";
import { Button } from "@/components/ui/button";
import { apiErrorMessage } from "@/lib/api/client";
import { COMMUNES, formatDay, formatPhone } from "@/lib/format";
import { backofficeApi } from "@/services/backoffice";
import type { Garage, GarageCreate, GarageUpdate } from "@/types/automaci";

type Form = { phone: string; name: string; commune: string; address: string; latitude: string; longitude: string };

const EMPTY: Form = { phone: "", name: "", commune: "", address: "", latitude: "", longitude: "" };

const toForm = (g: Garage): Form => ({
    phone: g.phone ?? "",
    name: g.name,
    commune: g.commune,
    address: g.address ?? "",
    latitude: g.latitude != null ? String(g.latitude) : "",
    longitude: g.longitude != null ? String(g.longitude) : "",
});

/** "" -> undefined; otherwise a number within [-limit, limit], or NaN when invalid. */
const coordinate = (text: string, limit: number): number | undefined => {
    if (text.trim() === "") return undefined;
    const n = Number(text.replace(",", "."));
    return Number.isFinite(n) && Math.abs(n) <= limit ? n : Number.NaN;
};

export default function AdminGaragesPage() {
    const qc = useQueryClient();
    const [editing, setEditing] = useState<Garage | "new" | null>(null);
    const [form, setForm] = useState<Form>(EMPTY);
    const [toggling, setToggling] = useState<Garage | null>(null);

    const { data, isLoading, isError, refetch } = useQuery({ queryKey: ["backoffice-garages"], queryFn: backofficeApi.garages });

    const done = (message: string) => {
        toast.success(message);
        setEditing(null);
        setToggling(null);
        qc.invalidateQueries({ queryKey: ["backoffice-garages"] });
    };

    const create = useMutation({
        mutationFn: (body: GarageCreate) => backofficeApi.createGarage(body),
        onSuccess: () => done("Garage créé : son compte a le rôle garage."),
        onError: (e) => toast.error(apiErrorMessage(e)),
    });
    const update = useMutation({
        mutationFn: ({ id, body }: { id: number; body: GarageUpdate }) => backofficeApi.updateGarage(id, body),
        onSuccess: (_res, vars) =>
            done(vars.body.is_active === undefined ? "Garage mis à jour." : vars.body.is_active ? "Garage réactivé." : "Garage désactivé."),
        onError: (e) => toast.error(apiErrorMessage(e)),
    });

    const open = (target: Garage | "new") => {
        setForm(target === "new" ? EMPTY : toForm(target));
        setEditing(target);
    };
    const set = (key: keyof Form) => (e: React.ChangeEvent<HTMLInputElement | HTMLSelectElement>) =>
        setForm((f) => ({ ...f, [key]: e.target.value }));

    const submit = (e: React.FormEvent) => {
        e.preventDefault();
        const phone = form.phone.replace(/\D/g, "");
        const latitude = coordinate(form.latitude, 90);
        const longitude = coordinate(form.longitude, 180);
        if (Number.isNaN(latitude) || Number.isNaN(longitude)) {
            toast.error("Latitude ou longitude invalide.");
            return;
        }
        if ((latitude === undefined) !== (longitude === undefined)) {
            toast.error("Renseignez la latitude et la longitude ensemble, ou aucune des deux.");
            return;
        }
        const common = {
            name: form.name.trim(),
            commune: form.commune.trim(),
            address: form.address.trim() || undefined,
            latitude,
            longitude,
        };
        if (editing === "new") {
            if (phone.length < 8) {
                toast.error("Numéro WhatsApp du garage invalide.");
                return;
            }
            create.mutate({ phone, ...common });
        } else if (editing) {
            update.mutate({ id: editing.id, body: { ...common, phone: phone || undefined } });
        }
    };

    const garages = data ?? [];
    const communes = form.commune && !COMMUNES.includes(form.commune) ? [form.commune, ...COMMUNES] : COMMUNES;

    return (
        <div>
            <PageHeader
                title="Garages partenaires"
                hint="Les garages agréés réalisent les inspections Automa Check. Une inspection payée est affectée au garage actif le plus proche du véhicule."
            >
                <Button onClick={() => open("new")}>
                    <Plus /> Ajouter un garage
                </Button>
            </PageHeader>

            <div className="mt-6">
                <ListState
                    loading={isLoading}
                    error={isError}
                    empty={!!data && garages.length === 0}
                    emptyTitle="Aucun garage partenaire"
                    emptyHint="Ajoutez le premier garage pour pouvoir affecter des inspections."
                    onRetry={() => refetch()}
                />
            </div>

            {garages.length > 0 && (
                <div className="overflow-hidden rounded-3xl bg-surface shadow-soft">
                    <div className="overflow-x-auto">
                        <table className="w-full min-w-[720px] text-left text-sm">
                            <thead className="bg-soft text-xs tracking-wide text-muted uppercase">
                                <tr>
                                    <th className="px-4 py-3 font-semibold">Garage</th>
                                    <th className="px-4 py-3 font-semibold">Commune</th>
                                    <th className="px-4 py-3 font-semibold">Téléphone</th>
                                    <th className="px-4 py-3 font-semibold">Position</th>
                                    <th className="px-4 py-3 font-semibold">Actif</th>
                                    <th className="px-4 py-3" />
                                </tr>
                            </thead>
                            <tbody className="divide-y">
                                {garages.map((g) => (
                                    <tr key={g.id}>
                                        <td className="px-4 py-3">
                                            <span className="font-semibold">{g.name}</span>
                                            {g.approved_at && <span className="block text-xs text-muted">Agréé le {formatDay(g.approved_at)}</span>}
                                        </td>
                                        <td className="px-4 py-3">
                                            {g.commune}
                                            {g.address && <span className="block text-xs text-muted">{g.address}</span>}
                                        </td>
                                        <td className="px-4 py-3 whitespace-nowrap">{formatPhone(g.phone) || "—"}</td>
                                        <td className="px-4 py-3">
                                            {g.latitude != null && g.longitude != null ? (
                                                <span className="tabular-nums">
                                                    {g.latitude.toFixed(4)}, {g.longitude.toFixed(4)}
                                                </span>
                                            ) : (
                                                <Badge tone="bg-brand-soft text-brand-dark">Non renseignée</Badge>
                                            )}
                                        </td>
                                        <td className="px-4 py-3">
                                            <Toggle
                                                checked={g.is_active}
                                                label={g.is_active ? `Désactiver ${g.name}` : `Activer ${g.name}`}
                                                onChange={() => setToggling(g)}
                                            />
                                        </td>
                                        <td className="px-4 py-3 text-right">
                                            <Button variant="ghost" size="sm" onClick={() => open(g)}>
                                                <Pencil /> Modifier
                                            </Button>
                                        </td>
                                    </tr>
                                ))}
                            </tbody>
                        </table>
                    </div>
                </div>
            )}

            {editing && (
                <Drawer title={editing === "new" ? "Ajouter un garage" : `Modifier ${editing.name}`} onClose={() => setEditing(null)}>
                    <form onSubmit={submit} className="mt-6 space-y-4">
                        <label className="block text-sm font-medium">
                            Numéro WhatsApp du garage
                            <input
                                className={field}
                                type="tel"
                                inputMode="tel"
                                value={form.phone}
                                onChange={set("phone")}
                                placeholder="2250700000005"
                                required={editing === "new"}
                                maxLength={20}
                            />
                            <span className="mt-1 block text-xs font-normal text-muted">
                                {editing === "new"
                                    ? "C'est le compte qui se connecte. Il est créé s'il n'existe pas et reçoit le rôle garage."
                                    : "Numéro de contact affiché pour ce garage."}
                            </span>
                        </label>
                        <label className="block text-sm font-medium">
                            Nom
                            <input className={field} value={form.name} onChange={set("name")} required maxLength={120} />
                        </label>
                        <label className="block text-sm font-medium">
                            Commune
                            <select className={field} value={form.commune} onChange={set("commune")} required>
                                <option value="">Choisir</option>
                                {communes.map((c) => (
                                    <option key={c} value={c}>
                                        {c}
                                    </option>
                                ))}
                            </select>
                        </label>
                        <label className="block text-sm font-medium">
                            Adresse
                            <input className={field} value={form.address} onChange={set("address")} maxLength={200} />
                        </label>
                        <div className="grid grid-cols-2 gap-3">
                            <label className="block text-sm font-medium">
                                Latitude
                                <input className={field} inputMode="decimal" value={form.latitude} onChange={set("latitude")} placeholder="5.3005" />
                            </label>
                            <label className="block text-sm font-medium">
                                Longitude
                                <input className={field} inputMode="decimal" value={form.longitude} onChange={set("longitude")} placeholder="-3.9896" />
                            </label>
                        </div>
                        <p className="text-xs text-muted">
                            La position sert à désigner le garage le plus proche du véhicule. Sans elle, l&apos;affectation se fait par commune.
                        </p>
                        <div className="flex justify-end gap-2 pt-2">
                            <Button type="button" variant="ghost" onClick={() => setEditing(null)}>
                                Annuler
                            </Button>
                            <Button type="submit" loading={create.isPending || update.isPending}>
                                {editing === "new" ? "Créer le garage" : "Enregistrer"}
                            </Button>
                        </div>
                    </form>
                </Drawer>
            )}

            {toggling && (
                <ConfirmDialog
                    title={toggling.is_active ? `Désactiver ${toggling.name} ?` : `Réactiver ${toggling.name} ?`}
                    message={
                        toggling.is_active
                            ? "Ce garage ne recevra plus de nouvelles inspections. Ses missions en cours ne changent pas."
                            : "Ce garage pourra de nouveau recevoir des inspections."
                    }
                    confirmLabel={toggling.is_active ? "Désactiver" : "Réactiver"}
                    danger={toggling.is_active}
                    loading={update.isPending}
                    onClose={() => setToggling(null)}
                    onConfirm={() => update.mutate({ id: toggling.id, body: { is_active: !toggling.is_active } })}
                />
            )}
        </div>
    );
}
