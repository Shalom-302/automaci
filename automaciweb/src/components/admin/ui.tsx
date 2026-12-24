"use client";

import { X } from "lucide-react";
import { cn } from "@/lib/utils/cn";

// Building blocks of every back-office page: header, table shell, drawer form,
// toggle, status badge. Pages compose these; they do not restyle them.

export const field =
    "mt-1.5 h-11 w-full rounded-xl border border-line bg-surface px-3 text-sm outline-none focus:border-brand focus:ring-2 focus:ring-brand/25";

export function PageHeader({ title, hint, children }: { title: string; hint?: string; children?: React.ReactNode }) {
    return (
        <div className="flex flex-wrap items-start justify-between gap-3">
            <div>
                <h1 className="text-2xl font-bold">{title}</h1>
                {hint && <p className="mt-1 max-w-2xl text-sm text-muted">{hint}</p>}
            </div>
            {children && <div className="flex flex-wrap gap-2">{children}</div>}
        </div>
    );
}

export function Card({ className, children }: { className?: string; children: React.ReactNode }) {
    return <div className={cn("rounded-3xl bg-surface p-5 shadow-soft", className)}>{children}</div>;
}

export function Badge({ tone = "bg-soft text-ink", children }: { tone?: string; children: React.ReactNode }) {
    return <span className={cn("inline-flex rounded-full px-2.5 py-1 text-xs font-semibold", tone)}>{children}</span>;
}

export function EmptyState({ title, hint }: { title: string; hint?: string }) {
    return (
        <div className="rounded-3xl border border-dashed border-line px-6 py-12 text-center">
            <p className="font-display font-semibold">{title}</p>
            {hint && <p className="mt-1 text-sm text-muted">{hint}</p>}
        </div>
    );
}

export function Toggle({ checked, onChange, label }: { checked: boolean; onChange: (v: boolean) => void; label: string }) {
    return (
        <button
            type="button"
            role="switch"
            aria-checked={checked}
            aria-label={label}
            onClick={() => onChange(!checked)}
            className={cn("relative h-6 w-11 shrink-0 cursor-pointer rounded-full transition", checked ? "bg-brand" : "bg-stone-200")}
        >
            <span className={cn("absolute top-0.5 size-5 rounded-full bg-white shadow transition-all", checked ? "left-5.5" : "left-0.5")} />
        </button>
    );
}

export function Drawer({ title, onClose, children }: { title: string; onClose: () => void; children: React.ReactNode }) {
    return (
        <div className="fixed inset-0 z-50 flex justify-end bg-ink/30" onClick={onClose}>
            <div
                role="dialog"
                aria-modal="true"
                aria-label={title}
                className="h-full w-full max-w-lg overflow-y-auto bg-paper p-6 shadow-lift"
                onClick={(e) => e.stopPropagation()}
            >
                <div className="flex items-center justify-between">
                    <h2 className="font-display text-xl font-semibold">{title}</h2>
                    <button type="button" onClick={onClose} aria-label="Fermer" className="cursor-pointer rounded-full p-2 hover:bg-soft">
                        <X className="size-5" />
                    </button>
                </div>
                {children}
            </div>
        </div>
    );
}
