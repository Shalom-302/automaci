"""Schémas : garages partenaires."""
from datetime import datetime

from pydantic import Field

from backend.common.schema import SchemaBase


class CreateGarageParam(SchemaBase):
    # Numéro WhatsApp du compte qui se connectera pour ce garage.
    phone: str = Field(min_length=8, max_length=30)
    name: str = Field(min_length=2, max_length=160)
    commune: str = Field(min_length=2, max_length=80)
    address: str | None = Field(default=None, max_length=255)
    latitude: float | None = Field(default=None, ge=-90, le=90)
    longitude: float | None = Field(default=None, ge=-180, le=180)


class UpdateGarageParam(SchemaBase):
    name: str | None = Field(default=None, min_length=2, max_length=160)
    commune: str | None = Field(default=None, min_length=2, max_length=80)
    address: str | None = Field(default=None, max_length=255)
    # Numéro de contact affiché (le compte de connexion ne change pas).
    phone: str | None = Field(default=None, min_length=8, max_length=30)
    latitude: float | None = Field(default=None, ge=-90, le=90)
    longitude: float | None = Field(default=None, ge=-180, le=180)
    is_active: bool | None = None


class GetGarageDetail(SchemaBase):
    id: int
    user_id: int
    name: str
    commune: str
    address: str | None = None
    phone: str
    latitude: float | None = None
    longitude: float | None = None
    is_active: bool
    approved_at: datetime | None = None
    created_time: datetime
