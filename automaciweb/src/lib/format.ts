import type {
    CollaboratorKind,
    CommissionStatus,
    FuelType,
    InspectionStatus,
    KycDocumentKind,
    KycStatus,
    PaymentMethod,
    SaleStatus,
    Transmission,
    VehicleDocumentKind,
    VehicleOrigin,
    VehicleStatus,
} from "@/types/automaci";

const fcfa = new Intl.NumberFormat("fr-FR", { maximumFractionDigits: 0 });

/** 12500 -> "12 500 FCFA". Amounts are integers, never floats. */
export function formatFCFA(amount: number): string {
    return `${fcfa.format(amount)} FCFA`;
}

/** "2250788016204" -> "+225 07 88 01 62 04" */
export function formatPhone(phone: string | null | undefined): string {
    if (!phone) return "";
    if (phone.startsWith("225") && phone.length === 13) {
        const local = phone.slice(3).replace(/(\d{2})(?=\d)/g, "$1 ");
        return `+225 ${local}`;
    }
    return `+${phone}`;
}

/** The API sends "YYYY-MM-DD HH:MM:SS" or ISO 8601. */
export function formatDate(value: string): string {
    return new Date(value.replace(" ", "T")).toLocaleString("fr-FR", {
        day: "2-digit",
        month: "short",
        year: "numeric",
        hour: "2-digit",
        minute: "2-digit",
    });
}

/** "2026-12-24 10:00:00" -> "24 déc. 2026" */
export function formatDay(value: string): string {
    return new Date(value.replace(" ", "T")).toLocaleDateString("fr-FR", { day: "2-digit", month: "short", year: "numeric" });
}

const km = new Intl.NumberFormat("fr-FR", { maximumFractionDigits: 0 });

/** 62000 -> "62 000 km" */
export function formatKm(value: number): string {
    return `${km.format(value)} km`;
}

/** First characters of a SHA-256, enough to compare by eye. */
export function shortHash(hash: string | null | undefined): string {
    return hash ? `${hash.slice(0, 12)}…` : "";
}

// Labels and badge tones of the domain enums, one Record per enum, keyed by
// the API value (CONTRAT.md, section 3).

export const FUEL_LABEL: Record<FuelType, string> = {
    essence: "Essence",
    diesel: "Diesel",
    hybride: "Hybride",
    electrique: "Électrique",
};

export const TRANSMISSION_LABEL: Record<Transmission, string> = {
    automatique: "Automatique",
    manuelle: "Manuelle",
};

export const ORIGIN_LABEL: Record<VehicleOrigin, string> = {
    local: "Vendu en Côte d'Ivoire",
    importe: "Importé",
};

export const VEHICLE_STATUS_LABEL: Record<VehicleStatus, string> = {
    brouillon: "Brouillon",
    soumis: "En contrôle",
    complet: "Dossier complet",
    publie: "Publié",
    rejete: "À corriger",
    vendu: "Vendu",
};

export const VEHICLE_STATUS_TONE: Record<VehicleStatus, string> = {
    brouillon: "bg-soft text-ink",
    soumis: "bg-brand-soft text-brand-dark",
    complet: "bg-sky-50 text-sky-800",
    publie: "bg-emerald-soft text-emerald",
    rejete: "bg-red-50 text-red-700",
    vendu: "bg-ink text-paper",
};

export const VEHICLE_DOCUMENT_LABEL: Record<VehicleDocumentKind, string> = {
    carte_grise: "Carte grise",
    douane: "Déclaration en douane",
    visite_technique: "Visite technique",
    assurance: "Assurance",
    vin_photo: "Photo du numéro de châssis",
    cni_proprietaire: "Pièce du propriétaire",
    mandat: "Mandat de vente",
};

export const COLLABORATOR_KIND_LABEL: Record<CollaboratorKind, string> = {
    independant: "Démarcheur indépendant",
    parc: "Parc automobile",
};

export const KYC_STATUS_LABEL: Record<KycStatus, string> = {
    en_attente: "En attente",
    approuve: "Approuvé",
    rejete: "Rejeté",
};

export const KYC_STATUS_TONE: Record<KycStatus, string> = {
    en_attente: "bg-brand-soft text-brand-dark",
    approuve: "bg-emerald-soft text-emerald",
    rejete: "bg-red-50 text-red-700",
};

export const KYC_DOCUMENT_LABEL: Record<KycDocumentKind, string> = {
    piece_identite: "CNI ou passeport",
    selfie: "Selfie",
    rccm: "RCCM",
    dfe: "DFE",
};

/** Pieces a complete request holds (contract, KycDocument). Display only: the API decides. */
export const KYC_REQUIRED: Record<CollaboratorKind, KycDocumentKind[]> = {
    independant: ["piece_identite", "selfie"],
    parc: ["rccm", "dfe", "piece_identite"],
};

export const INSPECTION_STATUS_LABEL: Record<InspectionStatus, string> = {
    commandee: "Commandée",
    payee: "Paiement confirmé",
    assignee: "Garage désigné",
    en_cours: "Au garage",
    rapport_depose: "Rapport déposé",
    certifiee: "Certifiée",
    annulee: "Annulée",
};

export const INSPECTION_STATUS_TONE: Record<InspectionStatus, string> = {
    commandee: "bg-brand-soft text-brand-dark",
    payee: "bg-sky-50 text-sky-800",
    assignee: "bg-sky-50 text-sky-800",
    en_cours: "bg-violet-50 text-violet-800",
    rapport_depose: "bg-violet-50 text-violet-800",
    certifiee: "bg-emerald-soft text-emerald",
    annulee: "bg-soft text-muted",
};

export const SALE_STATUS_LABEL: Record<SaleStatus, string> = {
    ouverte: "Ouverte",
    conclue: "Conclue",
    annulee: "Annulée",
};

export const SALE_STATUS_TONE: Record<SaleStatus, string> = {
    ouverte: "bg-brand-soft text-brand-dark",
    conclue: "bg-emerald-soft text-emerald",
    annulee: "bg-soft text-muted",
};

export const PAYMENT_METHOD_LABEL: Record<PaymentMethod, string> = {
    virement: "Virement bancaire",
    cheque_banque: "Chèque de banque certifié",
    sequestre: "Compte séquestre",
};

export const COMMISSION_STATUS_LABEL: Record<CommissionStatus, string> = {
    estimee: "Estimée",
    validee: "Validée",
    payee: "Payée",
};

export const COMMISSION_STATUS_TONE: Record<CommissionStatus, string> = {
    estimee: "bg-soft text-ink",
    validee: "bg-sky-50 text-sky-800",
    payee: "bg-emerald-soft text-emerald",
};

/** Lists offered by the clients (the server takes free text). */
export const COMMUNES = [
    "Cocody", "Marcory", "Yopougon", "Koumassi", "Plateau", "Treichville", "Abobo", "Adjamé",
    "Port-Bouët", "Bingerville", "Bouaké", "Yamoussoukro", "San-Pédro",
];

export const BRANDS = [
    "Toyota", "Hyundai", "Kia", "Mercedes", "Peugeot", "Suzuki", "Nissan", "Honda", "Renault",
    "Ford", "BMW", "Volkswagen", "Mitsubishi", "Mazda",
];

/** Above this agreed price the escrow account is mandatory (ESCROW_THRESHOLD). */
export const ESCROW_THRESHOLD = 5_000_000;
