import { ShieldCheck } from "lucide-react";
import { formatDay } from "@/lib/format";
import { cn } from "@/lib/utils/cn";

/** « Inspecté par [garage agréé] le [date] » : only a partner garage grants it. */
export function InspectedBadge({
    garage,
    date,
    compact = false,
    className,
}: {
    garage?: string | null;
    date?: string | null;
    compact?: boolean;
    className?: string;
}) {
    return (
        <span
            className={cn(
                "inline-flex items-center gap-1.5 rounded-full bg-emerald px-2.5 py-1 text-xs font-semibold text-white",
                className,
            )}
        >
            <ShieldCheck className="size-3.5 shrink-0" aria-hidden />
            {compact || !garage ? "Inspecté" : `Inspecté par ${garage}${date ? ` le ${formatDay(date)}` : ""}`}
        </span>
    );
}
