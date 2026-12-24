import Link from "next/link";
import { buttonStyles } from "@/components/ui/button";

export default function VehicleNotFound() {
    return (
        <div className="mx-auto max-w-xl px-4 py-20 text-center">
            <h1 className="text-2xl font-bold">Véhicule introuvable</h1>
            <p className="mt-2 text-sm text-muted">Cette annonce n&apos;existe pas ou n&apos;est plus en ligne.</p>
            <Link href="/vehicules" className={buttonStyles({ className: "mt-6" })}>
                Voir le catalogue
            </Link>
        </div>
    );
}
