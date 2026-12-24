import type { Metadata, Viewport } from "next";
import { Inter } from "next/font/google";
import { Providers } from "@/components/providers";
import { BRAND } from "@/lib/brand";
import { cn } from "@/lib/utils/cn";
import "../styles/globals.css";

const inter = Inter({
    subsets: ["latin"],
    display: "swap",
    variable: "--font-inter",
});

export const metadata: Metadata = {
    title: {
        default: `${BRAND.name} · ${BRAND.tagline}`,
        template: `%s · ${BRAND.name}`,
    },
    description: BRAND.tagline,
    manifest: "/manifest.json",
    openGraph: { title: BRAND.name, description: BRAND.tagline, locale: "fr_FR", type: "website" },
};

export const viewport: Viewport = {
    themeColor: "#121c2d",
};

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
    return (
        <html lang="fr" className="scroll-smooth">
            <body className={cn(inter.variable, "min-h-dvh bg-paper text-ink antialiased")}>
                <Providers>{children}</Providers>
            </body>
        </html>
    );
}
