import { Smartphone } from "lucide-react";
import { cn } from "@/lib/utils/cn";

/**
 * The application is not in the stores yet: an honest notice, no invented
 * download link. Replace with the store links once they exist.
 */
export function AppSoon({ className, onDark = false }: { className?: string; onDark?: boolean }) {
    return (
        <span
            aria-disabled="true"
            className={cn(
                "inline-flex h-11 items-center gap-2 rounded-full border px-5 text-sm font-semibold",
                onDark ? "border-white/25 text-white" : "border-line bg-surface text-ink",
                className,
            )}
        >
            <Smartphone className="size-4" aria-hidden /> Bientôt sur Android et iOS
        </span>
    );
}
