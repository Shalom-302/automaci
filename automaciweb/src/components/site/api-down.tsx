import { CloudOff } from "lucide-react";
import Link from "next/link";

/** Clean error state of a server-rendered page whose API call failed. */
export function ApiDown({ retryHref, what = "les véhicules" }: { retryHref: string; what?: string }) {
    return (
        <div className="rounded-3xl border border-dashed border-line px-6 py-12 text-center">
            <CloudOff className="mx-auto size-8 text-muted" aria-hidden />
            <p className="mt-3 font-semibold">Impossible de charger {what} pour le moment</p>
            <p className="mt-1 text-sm text-muted">Le service est momentanément indisponible. Réessayez dans un instant.</p>
            <Link
                href={retryHref}
                className="mt-5 inline-flex h-10 items-center rounded-full border border-line bg-surface px-5 text-sm font-semibold hover:border-brand"
            >
                Réessayer
            </Link>
        </div>
    );
}
