"""Schémas : essais routiers et visites vidéo."""
from datetime import datetime
from typing import Literal

from pydantic import Field

from backend.app.client.schema.vehicle import VehicleSummary
from backend.common.enums import TestDriveKind, TestDriveStatus
from backend.common.schema import SchemaBase


class CreateTestDriveParam(SchemaBase):
    vehicle_id: int
    kind: TestDriveKind
    scheduled_at: datetime
    note: str | None = Field(default=None, max_length=1000)


class CancelTestDriveParam(SchemaBase):
    reason: str | None = Field(default=None, max_length=1000)


class UpdateTestDriveStatusParam(SchemaBase):
    status: Literal['confirme', 'effectue']


class PersonContact(SchemaBase):
    full_name: str
    phone: str | None = None


class GetTestDriveDetail(SchemaBase):
    id: int
    vehicle_id: int
    vehicle: VehicleSummary
    buyer_id: int
    kind: TestDriveKind
    scheduled_at: datetime
    note: str | None = None
    status: TestDriveStatus
    cancel_reason: str | None = None
    created_time: datetime
    # Renseigné pour le collaborateur propriétaire du véhicule.
    buyer: PersonContact | None = None
