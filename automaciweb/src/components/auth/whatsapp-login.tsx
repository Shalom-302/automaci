"use client";

import { useMutation } from "@tanstack/react-query";
import { ArrowLeft, MessageCircle, ShieldCheck, UserRound } from "lucide-react";
import { useRouter, useSearchParams } from "next/navigation";
import { useEffect, useRef, useState } from "react";
import { Button } from "@/components/ui/button";
import { useHydrated } from "@/hooks/use-hydrated";
import { apiErrorMessage } from "@/lib/api/client";
import { BRAND } from "@/lib/brand";
import { formatPhone } from "@/lib/format";
import { authApi } from "@/services/auth";
import { useAuthStore } from "@/store/auth";

const CODE_LENGTH = 6;
const input =
    "mt-2 h-13 w-full rounded-2xl border border-line bg-paper px-4 text-base outline-none focus:border-brand focus:ring-2 focus:ring-brand/25";

/** Only same-site paths: never redirect to an attacker-supplied URL. */
function safeNext(next: string | null): string {
    return next && next.startsWith("/") && !next.startsWith("//") ? next : "/";
}

export function WhatsappLogin() {
    const router = useRouter();
    const params = useSearchParams();
    const hydrated = useHydrated();
    const next = safeNext(params.get("next"));
    const { user, setSession, setUser } = useAuthStore();

    const [step, setStep] = useState<"phone" | "code" | "name">("phone");
    const [phone, setPhone] = useState("");
    const [normalized, setNormalized] = useState("");
    const [code, setCode] = useState("");
    const [fullName, setFullName] = useState("");
    const [error, setError] = useState<string | null>(null);
    const [cooldown, setCooldown] = useState(0);
    const codeRef = useRef<HTMLInputElement>(null);

    // Logged in: go on, unless the account still has no name.
    useEffect(() => {
        if (!hydrated || !user) return;
        if (user.full_name) router.replace(next);
        else setStep("name");
    }, [hydrated, user, next, router]);

    useEffect(() => {
        if (cooldown <= 0) return;
        const t = setTimeout(() => setCooldown((c) => c - 1), 1000);
        return () => clearTimeout(t);
    }, [cooldown]);

    const request = useMutation({
        mutationFn: (p: string) => authApi.requestOtp(p),
        onSuccess: (data) => {
            setNormalized(data.phone);
            setStep("code");
            setCode("");
            setError(null);
            setCooldown(data.resend_in);
            setTimeout(() => codeRef.current?.focus(), 50);
        },
        onError: (e) => setError(apiErrorMessage(e, "Envoi du code impossible pour le moment.")),
    });

    const verify = useMutation({
        mutationFn: () => authApi.verifyOtp(normalized, code),
        onSuccess: (data) => {
            setError(null);
            setSession(data.access_token, data.user);
            if (data.needs_profile) setStep("name");
            else router.replace(next);
        },
        onError: (e) => {
            setError(apiErrorMessage(e, "Vérification impossible pour le moment."));
            setCode("");
        },
    });

    const saveName = useMutation({
        mutationFn: (value: string) => authApi.updateMe({ full_name: value }),
        onSuccess: (_, value) => {
            if (user) setUser({ ...user, full_name: value });
            router.replace(next);
        },
        onError: (e) => setError(apiErrorMessage(e, "Ce nom n'a pas pu être enregistré.")),
    });

    useEffect(() => {
        if (step === "code" && code.length === CODE_LENGTH && !verify.isPending) verify.mutate();
        // eslint-disable-next-line react-hooks/exhaustive-deps
    }, [code]);

    const cleanName = fullName.trim().replace(/\s+/g, " ");
    const alert = error && (
        <p role="alert" className="mt-4 rounded-xl bg-red-50 px-4 py-3 text-sm text-red-700">
            {error}
        </p>
    );

    return (
        <div className="mx-auto flex max-w-md flex-col px-4 py-10 md:py-16">
            <div className="rounded-[2rem] bg-surface p-6 shadow-lift sm:p-8">
                {step === "name" ? (
                    <form
                        onSubmit={(e) => {
                            e.preventDefault();
                            setError(null);
                            if (cleanName.length >= 2) saveName.mutate(cleanName);
                        }}
                    >
                        <span className="flex size-14 items-center justify-center rounded-2xl bg-soft text-ink">
                            <UserRound className="size-7" />
                        </span>
                        <h1 className="mt-5 text-2xl font-bold">Votre nom complet</h1>
                        <p className="mt-2 text-sm text-muted">Il nous permet de vous reconnaître. Vous pourrez le modifier plus tard.</p>
                        <label htmlFor="full_name" className="mt-6 block text-sm font-medium">
                            Nom complet
                        </label>
                        <input
                            id="full_name"
                            autoFocus
                            autoComplete="name"
                            maxLength={120}
                            value={fullName}
                            onChange={(e) => setFullName(e.target.value)}
                            className={input}
                        />
                        {alert}
                        <Button type="submit" size="lg" className="mt-6 w-full" loading={saveName.isPending} disabled={cleanName.length < 2}>
                            Continuer
                        </Button>
                    </form>
                ) : (
                    <>
                        <span className="flex size-14 items-center justify-center rounded-2xl bg-[#25D366]/15 text-[#128C7E]">
                            <MessageCircle className="size-7" />
                        </span>

                        {step === "phone" ? (
                            <form
                                onSubmit={(e) => {
                                    e.preventDefault();
                                    setError(null);
                                    request.mutate(phone);
                                }}
                            >
                                <h1 className="mt-5 text-2xl font-bold">Connexion avec WhatsApp</h1>
                                <p className="mt-2 text-sm text-muted">
                                    Recevez un code sur WhatsApp. Pas de mot de passe, votre compte est créé automatiquement.
                                </p>
                                <label htmlFor="phone" className="mt-6 block text-sm font-medium">
                                    Numéro WhatsApp
                                </label>
                                <div className="mt-2 flex h-13 items-center rounded-2xl border border-line bg-paper px-4 focus-within:border-brand focus-within:ring-2 focus-within:ring-brand/25">
                                    <span className="pr-3 text-sm font-medium text-muted">+225</span>
                                    <input
                                        id="phone"
                                        type="tel"
                                        inputMode="tel"
                                        autoComplete="tel"
                                        required
                                        value={phone}
                                        onChange={(e) => setPhone(e.target.value)}
                                        placeholder="07 00 00 00 00"
                                        className="h-full flex-1 bg-transparent text-base outline-none placeholder:text-muted/60"
                                    />
                                </div>
                                <p className="mt-2 text-xs text-muted">Autre pays ? Saisissez le numéro avec son indicatif (+33…).</p>
                                {alert}
                                <Button type="submit" size="lg" className="mt-6 w-full" loading={request.isPending} disabled={phone.replace(/\D/g, "").length < 8}>
                                    Recevoir mon code
                                </Button>
                            </form>
                        ) : (
                            <form
                                onSubmit={(e) => {
                                    e.preventDefault();
                                    if (code.length === CODE_LENGTH) verify.mutate();
                                }}
                            >
                                <button
                                    type="button"
                                    onClick={() => setStep("phone")}
                                    className="mt-5 inline-flex cursor-pointer items-center gap-1 text-sm text-muted hover:text-ink"
                                >
                                    <ArrowLeft className="size-4" /> Changer de numéro
                                </button>
                                <h1 className="mt-3 text-2xl font-bold">Entrez votre code</h1>
                                <p className="mt-2 text-sm text-muted">
                                    Code envoyé sur WhatsApp au <span className="font-semibold text-ink">{formatPhone(normalized)}</span>.
                                </p>
                                <label htmlFor="otp" className="sr-only">
                                    Code à {CODE_LENGTH} chiffres
                                </label>
                                <input
                                    id="otp"
                                    ref={codeRef}
                                    inputMode="numeric"
                                    autoComplete="one-time-code"
                                    pattern="\d*"
                                    maxLength={CODE_LENGTH}
                                    value={code}
                                    onChange={(e) => setCode(e.target.value.replace(/\D/g, "").slice(0, CODE_LENGTH))}
                                    className="mt-6 h-16 w-full rounded-2xl border border-line bg-paper text-center font-display text-3xl font-semibold tracking-[0.5em] outline-none focus:border-brand focus:ring-2 focus:ring-brand/25"
                                    placeholder="••••••"
                                />
                                {alert}
                                <Button type="submit" size="lg" className="mt-6 w-full" loading={verify.isPending} disabled={code.length !== CODE_LENGTH}>
                                    Valider
                                </Button>
                                <button
                                    type="button"
                                    disabled={cooldown > 0 || request.isPending}
                                    onClick={() => request.mutate(normalized)}
                                    className="mt-4 w-full cursor-pointer text-center text-sm font-medium text-ink underline disabled:cursor-default disabled:text-muted disabled:no-underline"
                                >
                                    {cooldown > 0 ? `Renvoyer le code dans ${cooldown} s` : "Renvoyer le code"}
                                </button>
                            </form>
                        )}
                    </>
                )}
            </div>
            <p className="mt-6 flex items-center justify-center gap-2 text-xs text-muted">
                <ShieldCheck className="size-4" /> {BRAND.name} ne vous demandera jamais ce code.
            </p>
        </div>
    );
}
