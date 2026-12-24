"use client";

import { CarFront } from "lucide-react";
import { useState } from "react";
import { mediaUrl } from "@/lib/api/client";
import { cn } from "@/lib/utils/cn";

/**
 * A vehicle photo from its storage key. No key, or a file that fails to load,
 * shows a neutral tile with a car icon: never a broken image.
 */
export function VehiclePhoto({
    photoKey,
    alt,
    className,
    eager = false,
}: {
    photoKey: string | null | undefined;
    alt: string;
    className?: string;
    eager?: boolean;
}) {
    const [failed, setFailed] = useState(false);
    const src = mediaUrl(photoKey);

    if (!src || failed) {
        return (
            <div
                role="img"
                aria-label={`${alt} (photo à venir)`}
                className={cn("flex items-center justify-center bg-soft text-muted", className)}
            >
                <CarFront className="size-10 opacity-60" aria-hidden />
            </div>
        );
    }
    return (
        <img
            src={src}
            alt={alt}
            loading={eager ? "eager" : "lazy"}
            decoding="async"
            onError={() => setFailed(true)}
            className={cn("object-cover", className)}
        />
    );
}
