import { Landmark } from "lucide-react";
import type { Metadata } from "next";
import Link from "next/link";
import { AppSoon } from "@/components/site/app-cta";
import { buttonStyles } from "@/components/ui/button";

export const metadata: Metadata = {
    title: "Comment ça marche",
    description:
        "Les 5 étapes de vérification AutomaCI : collecte, contrôle du dossier, archivage des preuves, inspection par garage agréé, paiement direct et acte de cession.",
};

// The five steps of the verification flow (cahier des charges, section 5.1).
const STEPS = [
    {
        title: "Collecte sur le terrain",
        actor: "Collaborateur ou parc automobile",
        text: "Il saisit les caractéristiques du véhicule, prend les photos et dépose les pièces obligatoires : carte grise, photo du numéro de châssis, visite technique, assurance, pièce du propriétaire, mandat de vente, et déclaration en douane pour un véhicule importé.",
    },
    {
        title: "Contrôle du dossier",
        actor: "Équipe AutomaCI",
        text: "Elle vérifie uniquement que les fichiers sont lisibles et que le dossier est complet, puis lui attribue le statut « Dossier complet ». Elle ne donne aucun avis mécanique.",
    },
    {
        title: "Archivage des preuves",
        actor: "Système AutomaCI",
        text: "Chaque pièce est rangée dans un espace de stockage privé avec son empreinte SHA-256, l'identité de son auteur, la position GPS et l'horodatage UTC. Une pièce archivée n'est jamais modifiée ni supprimée : une correction est une nouvelle pièce.",
    },
    {
        title: "Inspection officielle",
        actor: "Garage ou expert agréé",
        text: "Le garage partenaire réalise le diagnostic physique en 120 points, passe la valise OBD2, contrôle le numéro de châssis et la douane, puis dépose son rapport signé. Le score et le badge viennent de lui seul.",
    },
    {
        title: "Clôture sécurisée",
        actor: "Acheteur et vendeur",
        text: "L'annonce affiche le badge « Inspecté par [garage agréé] le [date] ». Le paiement se fait directement de l'acheteur au vendeur, et l'acte de cession est généré puis archivé.",
    },
];

const ACTORS = [
    {
        name: "L'acheteur",
        text: "Cherche, compare, demande un essai ou une visite vidéo, commande une inspection Automa Check, ouvre le dossier de cession.",
    },
    {
        name: "Le collaborateur ou le parc automobile",
        text: "Identité vérifiée par AutomaCI. Présente le véhicule, constitue le dossier, organise les essais et conclut la vente.",
    },
    {
        name: "Le garage agréé",
        text: "Seul habilité à juger l'état mécanique. Remplit la grille de 120 points, dépose et signe le rapport.",
    },
    {
        name: "L'équipe AutomaCI",
        text: "Contrôle la complétude des dossiers, archive les preuves, désigne le garage. Ne certifie pas l'état d'un véhicule et ne touche pas au prix.",
    },
];

export default function HowItWorksPage() {
    return (
        <div className="mx-auto max-w-4xl px-4 py-8 md:py-12">
            <h1 className="text-3xl font-bold tracking-tight">Comment ça marche</h1>
            <p className="mt-3 max-w-2xl text-base leading-relaxed text-muted">
                AutomaCI organise la confiance entre l&apos;acheteur, le vendeur et le garage. Chacun fait sa part, et chaque
                étape laisse une trace.
            </p>

            <ol className="mt-8 space-y-4">
                {STEPS.map((s, i) => (
                    <li key={s.title} className="flex gap-4 rounded-3xl bg-surface p-5 shadow-soft md:p-6">
                        <span className="flex size-10 shrink-0 items-center justify-center rounded-full bg-night text-sm font-bold text-white">
                            {i + 1}
                        </span>
                        <div>
                            <h2 className="text-lg font-semibold">{s.title}</h2>
                            <p className="mt-0.5 text-xs font-semibold tracking-wide text-brand-dark uppercase">{s.actor}</p>
                            <p className="mt-2 text-sm leading-relaxed text-ink/85">{s.text}</p>
                        </div>
                    </li>
                ))}
            </ol>

            <section className="mt-10 rounded-3xl bg-night p-6 text-white md:p-8">
                <span className="flex size-11 items-center justify-center rounded-2xl bg-white/10">
                    <Landmark className="size-5" aria-hidden />
                </span>
                <h2 className="mt-4 text-xl font-bold">AutomaCI ne détient jamais votre argent</h2>
                <p className="mt-3 text-sm leading-relaxed text-white/80">
                    Le prix de vente ne transite pas par AutomaCI. L&apos;acheteur paie directement le vendeur par virement
                    bancaire, chèque de banque certifié ou compte séquestre. Au-delà de 5 000 000 FCFA, le compte séquestre est
                    obligatoire. Le dossier de cession enregistre seulement le mode de paiement déclaré.
                </p>
            </section>

            <section className="mt-10">
                <h2 className="text-2xl font-bold">Le rôle de chacun</h2>
                <dl className="mt-5 grid gap-4 sm:grid-cols-2">
                    {ACTORS.map((a) => (
                        <div key={a.name} className="rounded-3xl bg-surface p-5 shadow-soft">
                            <dt className="font-semibold">{a.name}</dt>
                            <dd className="mt-2 text-sm leading-relaxed text-muted">{a.text}</dd>
                        </div>
                    ))}
                </dl>
            </section>

            <div className="mt-10 flex flex-wrap items-center gap-3">
                <Link href="/vehicules" className={buttonStyles()}>
                    Voir les véhicules
                </Link>
                <AppSoon />
            </div>
        </div>
    );
}
