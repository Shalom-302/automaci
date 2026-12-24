"use client";

import { useQuery } from "@tanstack/react-query";
import { useState } from "react";
import { field } from "@/components/admin/ui";
import { Button } from "@/components/ui/button";
import { apiErrorMessage } from "@/lib/api/client";
import { BRANDS, formatFCFA } from "@/lib/format";
import { vehiclesApi } from "@/services/vehicles";

type Query = { brand: string; model: string; year: number };

const THIS_YEAR = new Date().getFullYear();

export function CoteEstimator() {
    const [brand, setBrand] = useState("");
    const [model, setModel] = useState("");
    const [year, setYear] = useState("");
    const [asked, setAsked] = useState<Query | null>(null);

    const { data, isFetching, isError, error } = useQuery({
        queryKey: ["cote", asked],
        queryFn: () => vehiclesApi.cote(asked as Query),
        enabled: asked !== null,
    });

    const yearNumber = Number(year);
    const valid = brand.trim() !== "" && model.trim() !== "" && yearNumber >= 1980 && yearNumber <= THIS_YEAR + 1;

    return (
        <div className="rounded-3xl bg-surface p-5 shadow-soft md:p-7">
            <form
                className="grid gap-4 md:grid-cols-4 md:items-end"
                onSubmit={(e) => {
                    e.preventDefault();
                    if (valid) setAsked({ brand: brand.trim(), model: model.trim(), year: yearNumber });
                }}
            >
                <label className="block text-sm font-medium">
                    Marque
                    <select className={field} value={brand} onChange={(e) => setBrand(e.target.value)} required>
                        <option value="">Choisir</option>
                        {BRANDS.map((b) => (
                            <option key={b} value={b}>
                                {b}
                            </option>
                        ))}
                    </select>
                </label>
                <label className="block text-sm font-medium">
                    Modèle
                    <input
                        className={field}
                        value={model}
                        onChange={(e) => setModel(e.target.value)}
                        placeholder="Corolla"
                        maxLength={60}
                        required
                    />
                </label>
                <label className="block text-sm font-medium">
                    Année
                    <input
                        className={field}
                        type="number"
                        inputMode="numeric"
                        min={1980}
                        max={THIS_YEAR + 1}
                        value={year}
                        onChange={(e) => setYear(e.target.value)}
                        placeholder="2016"
                        required
                    />
                </label>
                <Button type="submit" loading={isFetching} disabled={!valid}>
                    Estimer
                </Button>
            </form>

            <div className="mt-6" aria-live="polite">
                {isError && (
                    <p className="rounded-2xl bg-red-50 px-4 py-3 text-sm text-red-800">
                        {apiErrorMessage(error, "Estimation indisponible pour le moment. Réessayez.")}
                    </p>
                )}
                {!isError && data && asked && !isFetching && (
                    <div>
                        <p className="text-sm text-muted">
                            {asked.brand} {asked.model}, {asked.year - 2} à {asked.year + 2}
                        </p>
                        {data.median === null || data.low === null || data.high === null ? (
                            <p className="mt-2 rounded-2xl bg-soft px-4 py-3 text-sm">
                                Pas encore assez de données pour ce modèle ({data.count} véhicule{data.count > 1 ? "s" : ""} comparable
                                {data.count > 1 ? "s" : ""}, il en faut au moins 3). La cote s&apos;affine à chaque vente.
                            </p>
                        ) : (
                            <>
                                <dl className="mt-3 grid gap-3 sm:grid-cols-3">
                                    <div className="rounded-2xl bg-soft p-4">
                                        <dt className="text-xs text-muted">Fourchette basse</dt>
                                        <dd className="mt-1 font-semibold tabular-nums">{formatFCFA(data.low)}</dd>
                                    </div>
                                    <div className="rounded-2xl bg-night p-4 text-white">
                                        <dt className="text-xs text-white/70">Prix médian</dt>
                                        <dd className="mt-1 text-xl font-bold tabular-nums">{formatFCFA(data.median)}</dd>
                                    </div>
                                    <div className="rounded-2xl bg-soft p-4">
                                        <dt className="text-xs text-muted">Fourchette haute</dt>
                                        <dd className="mt-1 font-semibold tabular-nums">{formatFCFA(data.high)}</dd>
                                    </div>
                                </dl>
                                <p className="mt-3 text-xs text-muted">
                                    Calculée sur {data.count} véhicules de même marque et modèle (ventes conclues et annonces publiées).
                                    Indicative : elle ne remplace pas une inspection.
                                </p>
                            </>
                        )}
                    </div>
                )}
            </div>
        </div>
    );
}
