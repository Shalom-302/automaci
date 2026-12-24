"""Schémas : inspections Automa Check."""
from datetime import datetime

from pydantic import Field

from backend.app.client.schema.test_drive import PersonContact
from backend.app.client.schema.vehicle import SectionScore, VehicleSummary
from backend.common.enums import InspectionStatus, PointResult
from backend.common.schema import SchemaBase


class CreateInspectionParam(SchemaBase):
    vehicle_id: int


class GridPoint(SchemaBase):
    result: PointResult
    note: str | None = Field(default=None, max_length=500)


class SaveGridParam(SchemaBase):
    # {code du point: {result, note?}} ; enregistrable en plusieurs fois (grille partielle admise).
    grid: dict[str, GridPoint] = Field(default_factory=dict)
    obd_codes: list[str] = Field(default_factory=list, max_length=60)
    real_mileage_km: int | None = Field(default=None, ge=0, le=2_000_000)
    vin_verified: bool = False
    customs_verified: bool = False
    summary: str | None = Field(default=None, max_length=5000)


class PaymentParam(SchemaBase):
    payment_reference: str = Field(min_length=2, max_length=120)


class AssignGarageParam(SchemaBase):
    garage_id: int


class InspectionGarage(SchemaBase):
    id: int
    name: str
    commune: str
    address: str | None = None
    phone: str | None = None


class TimelineStep(SchemaBase):
    key: str
    label: str
    done: bool
    at: datetime | None = None


class MissionDocument(SchemaBase):
    id: int
    kind: str


class GetInspectionDetail(SchemaBase):
    id: int
    vehicle_id: int
    vehicle: VehicleSummary
    buyer_id: int
    buyer: PersonContact | None = None
    garage: InspectionGarage | None = None
    price: int
    status: InspectionStatus
    payment_reference: str | None = None
    paid_at: datetime | None = None
    assigned_at: datetime | None = None
    started_at: datetime | None = None
    report_at: datetime | None = None
    certified_at: datetime | None = None
    # Grille détaillée : null tant que l'appelant n'a pas le droit de la voir.
    grid: dict | None = None
    score: int | None = None
    sections: list[SectionScore] | None = None
    obd_codes: list[str] = Field(default_factory=list)
    real_mileage_km: int | None = None
    vin_verified: bool = False
    customs_verified: bool = False
    summary: str | None = None
    has_report: bool = False
    report_sha256: str | None = None
    created_time: datetime
    # Renseigné seulement par GET /inspections/{id}.
    timeline: list[TimelineStep] | None = None
    # Pièces du véhicule (missions du garage) : à ouvrir par /garage/missions/{id}/documents/{doc_id}.
    documents: list[MissionDocument] | None = None
