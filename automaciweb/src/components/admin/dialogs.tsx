"use client";

import { useState } from "react";
import { field } from "@/components/admin/ui";
import { Button } from "@/components/ui/button";

type Reason = { label: string; placeholder?: string; required?: boolean };

/**
 * Confirmation before a write. With `reason`, a text is asked for and, when
 * required, the action stays disabled until something is typed.
 */
export function ConfirmDialog({
    title,
    message,
    confirmLabel = "Confirmer",
    danger = false,
    loading = false,
    reason,
    onConfirm,
    onClose,
}: {
    title: string;
    message?: React.ReactNode;
    confirmLabel?: string;
    danger?: boolean;
    loading?: boolean;
    reason?: Reason;
    onConfirm: (reason: string) => void;
    onClose: () => void;
}) {
    const [text, setText] = useState("");
    const missing = !!reason?.required && text.trim().length === 0;

    return (
        <div className="fixed inset-0 z-50 flex items-end justify-center bg-ink/40 p-4 sm:items-center" onClick={onClose}>
            <form
                role="dialog"
                aria-modal="true"
                aria-label={title}
                className="w-full max-w-md rounded-3xl bg-paper p-6 shadow-lift"
                onClick={(e) => e.stopPropagation()}
                onSubmit={(e) => {
                    e.preventDefault();
                    if (!missing) onConfirm(text.trim());
                }}
            >
                <h2 className="text-lg font-semibold">{title}</h2>
                {message && <div className="mt-2 text-sm text-muted">{message}</div>}
                {reason && (
                    <label className="mt-4 block text-sm font-medium">
                        {reason.label}
                        {reason.required && <span className="text-red-600"> *</span>}
                        <textarea
                            autoFocus
                            rows={3}
                            maxLength={500}
                            value={text}
                            onChange={(e) => setText(e.target.value)}
                            placeholder={reason.placeholder}
                            className={`${field} h-auto py-2.5`}
                        />
                    </label>
                )}
                <div className="mt-6 flex flex-wrap justify-end gap-2">
                    <Button type="button" variant="ghost" onClick={onClose} disabled={loading}>
                        Annuler
                    </Button>
                    <Button type="submit" variant={danger ? "danger" : "primary"} loading={loading} disabled={missing}>
                        {confirmLabel}
                    </Button>
                </div>
            </form>
        </div>
    );
}

/** The three states every back-office list shows around its rows. */
export function ListState({
    loading,
    error,
    empty,
    emptyTitle,
    emptyHint,
    onRetry,
}: {
    loading: boolean;
    error: boolean;
    empty: boolean;
    emptyTitle: string;
    emptyHint?: string;
    onRetry: () => void;
}) {
    if (loading) {
        return (
            <div className="space-y-3" aria-busy="true" aria-label="Chargement">
                {[0, 1, 2].map((i) => (
                    <div key={i} className="h-24 animate-pulse rounded-3xl bg-soft" />
                ))}
            </div>
        );
    }
    if (error) {
        return (
            <div className="rounded-3xl border border-dashed border-red-200 bg-red-50/50 px-6 py-10 text-center">
                <p className="font-semibold text-red-800">Chargement impossible</p>
                <p className="mt-1 text-sm text-muted">Vérifiez votre connexion puis réessayez.</p>
                <Button variant="outline" size="sm" className="mt-4" onClick={onRetry}>
                    Réessayer
                </Button>
            </div>
        );
    }
    if (empty) {
        return (
            <div className="rounded-3xl border border-dashed border-line px-6 py-12 text-center">
                <p className="font-semibold">{emptyTitle}</p>
                {emptyHint && <p className="mt-1 text-sm text-muted">{emptyHint}</p>}
            </div>
        );
    }
    return null;
}

export function Tabs<T extends string>({
    value,
    options,
    onChange,
    label,
}: {
    value: T;
    options: { value: T; label: string }[];
    onChange: (v: T) => void;
    label: string;
}) {
    return (
        <div role="tablist" aria-label={label} className="flex gap-1.5 overflow-x-auto scrollbar-hide">
            {options.map((o) => (
                <button
                    key={o.value}
                    type="button"
                    role="tab"
                    aria-selected={o.value === value}
                    onClick={() => onChange(o.value)}
                    className={
                        o.value === value
                            ? "shrink-0 cursor-pointer rounded-full bg-ink px-4 py-2 text-sm font-semibold text-paper"
                            : "shrink-0 cursor-pointer rounded-full bg-surface px-4 py-2 text-sm font-medium text-ink/75 shadow-soft hover:text-ink"
                    }
                >
                    {o.label}
                </button>
            ))}
        </div>
    );
}

export function Pager({ page, total, size, onPage }: { page: number; total: number; size: number; onPage: (p: number) => void }) {
    const pages = Math.max(1, Math.ceil(total / Math.max(1, size)));
    if (pages <= 1) return null;
    return (
        <div className="mt-4 flex items-center justify-end gap-3 text-sm">
            <Button variant="outline" size="sm" disabled={page <= 1} onClick={() => onPage(page - 1)}>
                Précédent
            </Button>
            <span className="text-muted">
                {page} / {pages}
            </span>
            <Button variant="outline" size="sm" disabled={page >= pages} onClick={() => onPage(page + 1)}>
                Suivant
            </Button>
        </div>
    );
}
