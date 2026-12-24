import type { Metadata } from "next";
import { CoteEstimator } from "@/components/vehicles/cote-estimator";

export const metadata: Metadata = {
    title: "Cote automobile en FCFA",
    description: "Estimez le prix d'un véhicule d'occasion en Côte d'Ivoire : fourchette en FCFA par marque, modèle et année.",
};

export default function CotePage() {
    return (
        <div className="mx-auto max-w-4xl px-4 py-8 md:py-12">
            <h1 className="text-3xl font-bold tracking-tight">Automa Cote</h1>
            <p className="mt-2 max-w-2xl text-sm leading-relaxed text-muted">
                Une fourchette de prix en FCFA, calculée à partir des ventes conclues et des annonces publiées sur AutomaCI pour
                la même marque et le même modèle, à deux ans près.
            </p>
            <div className="mt-6">
                <CoteEstimator />
            </div>
        </div>
    );
}
