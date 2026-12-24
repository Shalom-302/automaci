import { toast } from "sonner";
import { apiErrorMessage } from "@/lib/api/client";

/**
 * Shows a private file (KYC piece, vehicle document) in a new tab.
 *
 * The file is read through the same-origin relay with the session of the
 * signed-in administrator, then handed to the tab as a blob: the tab is opened
 * first, inside the click, so the browser does not treat it as a pop-up.
 */
export async function openPrivateFile(load: () => Promise<Blob>): Promise<void> {
    const tab = window.open("", "_blank");
    if (tab) tab.document.title = "Chargement…";
    try {
        const blob = await load();
        const url = URL.createObjectURL(blob);
        if (tab) tab.location.href = url;
        else window.location.assign(url);
        // The tab keeps its own reference once loaded.
        window.setTimeout(() => URL.revokeObjectURL(url), 60_000);
    } catch (e) {
        tab?.close();
        toast.error(apiErrorMessage(e, "Impossible d'ouvrir ce fichier."));
    }
}
