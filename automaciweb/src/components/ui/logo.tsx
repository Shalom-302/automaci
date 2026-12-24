import { CarFront } from "lucide-react";
import Link from "next/link";
import { BRAND } from "@/lib/brand";
import { cn } from "@/lib/utils/cn";

/** Brand mark + name. AgentSys swaps the icon (or an <Image>) for the product's own. */
export function Logo({ className, href = "/" }: { className?: string; href?: string }) {
    return (
        <Link href={href} className={cn("inline-flex items-center gap-2.5", className)}>
            <span className="flex size-9 items-center justify-center rounded-xl bg-brand text-on-brand">
                <CarFront className="size-5" />
            </span>
            <span className="font-display text-lg font-bold tracking-tight">{BRAND.name}</span>
        </Link>
    );
}
