"""Schémas : véhicules, pièces du véhicule, favoris, alertes, cote."""
import re
from datetime import datetime

from pydantic import Field, field_validator

from backend.common.enums import (
    FuelType,
    KycStatus,
    Transmission,
    VehicleDocumentKind,
    VehicleOrigin,
    VehicleStatus,
)
from backend.common.schema import SchemaBase

_VIN_RE = re.compile(r'^[A-Z0-9]{17}$')


def _clean_vin(value: str | None) -> str | None:
    if value is None:
        return None
    vin = value.strip().upper().replace(' ', '')
    if not vin:
        return None
    if not _VIN_RE.match(vin):
        raise ValueError('Le numéro de châssis (VIN) compte 17 lettres et chiffres.')
    return vin


def _clean_url(value: str | None) -> str | None:
    if value is None or not value.strip():
        return None
    url = value.strip()
    if not url.lower().startswith(('http://', 'https://')):
        raise ValueError('Le lien vidéo doit commencer par http:// ou https://.')
    return url


class VehicleBase(SchemaBase):
    brand: str = Field(min_length=2, max_length=60)
    model: str = Field(min_length=1, max_length=80)
    year: int = Field(ge=1980, le=2100)
    fuel: FuelType
    transmission: Transmission
    mileage_km: int = Field(ge=0, le=2_000_000)
    price: int = Field(gt=0, le=100_000_000_000, description='Prix en FCFA')
    commune: str = Field(min_length=2, max_length=80)
    quartier: str | None = Field(default=None, max_length=120)
    origin: VehicleOrigin
    color: str | None = Field(default=None, max_length=40)
    description: str | None = Field(default=None, max_length=5000)
    vin: str | None = Field(default=None, max_length=40)
    video_url: str | None = Field(default=None, max_length=500)
    latitude: float | None = Field(default=None, ge=-90, le=90)
    longitude: float | None = Field(default=None, ge=-180, le=180)


class CreateVehicleParam(VehicleBase):
    @field_validator('vin')
    @classmethod
    def check_vin(cls, value: str | None) -> str | None:
        return _clean_vin(value)

    @field_validator('video_url')
    @classmethod
    def check_video_url(cls, value: str | None) -> str | None:
        return _clean_url(value)


class UpdateVehicleParam(SchemaBase):
    brand: str | None = Field(default=None, min_length=2, max_length=60)
    model: str | None = Field(default=None, min_length=1, max_length=80)
    year: int | None = Field(default=None, ge=1980, le=2100)
    fuel: FuelType | None = None
    transmission: Transmission | None = None
    mileage_km: int | None = Field(default=None, ge=0, le=2_000_000)
    price: int | None = Field(default=None, gt=0, le=100_000_000_000)
    commune: str | None = Field(default=None, min_length=2, max_length=80)
    quartier: str | None = Field(default=None, max_length=120)
    origin: VehicleOrigin | None = None
    color: str | None = Field(default=None, max_length=40)
    description: str | None = Field(default=None, max_length=5000)
    vin: str | None = Field(default=None, max_length=40)
    video_url: str | None = Field(default=None, max_length=500)
    latitude: float | None = Field(default=None, ge=-90, le=90)
    longitude: float | None = Field(default=None, ge=-180, le=180)

    @field_validator('vin')
    @classmethod
    def check_vin(cls, value: str | None) -> str | None:
        return _clean_vin(value)

    @field_validator('video_url')
    @classmethod
    def check_video_url(cls, value: str | None) -> str | None:
        return _clean_url(value)


class VehicleOwner(SchemaBase):
    id: int
    full_name: str
    business_name: str | None = None
    # Numéro pour WhatsApp (chiffres, indicatif compris).
    whatsapp: str | None = None
    kyc_status: KycStatus | None = None


class VehicleSummary(SchemaBase):
    """Véhicule résumé, joint aux essais, inspections et ventes."""

    id: int
    brand: str
    model: str
    year: int
    # Déjà public dans le détail du véhicule ; sert au garage pour le contrôle du châssis.
    vin: str | None = None
    price: int
    commune: str
    fuel: FuelType
    transmission: Transmission
    mileage_km: int
    status: VehicleStatus
    # Première photo (clé à passer par /api/v1/media/<clé>), ou null.
    photo: str | None = None
    is_inspected: bool = False
    inspection_score: int | None = None


class SectionScore(SchemaBase):
    key: str
    label: str
    score: int


class PublicInspectionSummary(SchemaBase):
    """Ce que le public voit de la dernière inspection certifiée."""

    id: int
    score: int
    garage: str | None = None
    date: datetime | None = None
    vin_verified: bool = False
    customs_verified: bool = False
    report_sha256: str | None = None
    sections: list[SectionScore] = Field(default_factory=list)


class GetVehicleDocumentDetail(SchemaBase):
    id: int
    kind: VehicleDocumentKind
    sha256: str
    uploaded_at: datetime
    latitude: float | None = None
    longitude: float | None = None
    original_name: str | None = None


class VehicleDocumentsDetail(SchemaBase):
    documents: list[GetVehicleDocumentDetail] = Field(default_factory=list)
    missing: list[str] = Field(default_factory=list)


class GetVehicleDetail(VehicleBase):
    id: int
    owner_id: int
    # Clés publiques : URL = <API>/api/v1/media/<clé>.
    photos: list[str] = Field(default_factory=list)
    status: VehicleStatus
    # Note de la dernière décision : visible du propriétaire et de l'administration.
    review_note: str | None = None
    reviewed_at: datetime | None = None
    published_at: datetime | None = None
    is_featured: bool = False
    inspection_score: int | None = None
    inspected_by: str | None = None
    inspected_at: datetime | None = None
    vin_verified: bool = False
    customs_verified: bool = False
    is_inspected: bool = False
    is_favorite: bool = False
    created_time: datetime
    owner: VehicleOwner
    # Renseigné seulement par GET /vehicles/{id}.
    inspection: PublicInspectionSummary | None = None
    # Renseignés seulement au back-office.
    documents: list[GetVehicleDocumentDetail] | None = None
    missing: list[str] | None = None


class FavoriteParam(SchemaBase):
    favorite: bool


class ReviewVehicleParam(SchemaBase):
    decision: VehicleStatus
    note: str | None = Field(default=None, max_length=2000)


class FeaturedParam(SchemaBase):
    is_featured: bool


class BrandCount(SchemaBase):
    brand: str
    count: int


class CoteDetail(SchemaBase):
    count: int
    low: int | None = None
    median: int | None = None
    high: int | None = None


# --- Alertes d'arrivage ---------------------------------------------------------
class CreateAlertParam(SchemaBase):
    brand: str | None = Field(default=None, max_length=60)
    model: str | None = Field(default=None, max_length=80)
    max_price: int | None = Field(default=None, gt=0, le=100_000_000_000)
    commune: str | None = Field(default=None, max_length=80)
    inspected_only: bool = False


class GetAlertDetail(SchemaBase):
    id: int
    brand: str | None = None
    model: str | None = None
    max_price: int | None = None
    commune: str | None = None
    inspected_only: bool = False
    is_active: bool = True
    created_time: datetime
