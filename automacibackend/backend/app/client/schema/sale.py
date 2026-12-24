"""Schémas : dossiers de cession et commissions."""
from datetime import datetime
from typing import Literal

from pydantic import Field

from backend.app.client.schema.test_drive import PersonContact
from backend.app.client.schema.vehicle import VehicleSummary
from backend.common.enums import CommissionStatus, PaymentMethod, SaleStatus
from backend.common.schema import SchemaBase


class CreateSaleParam(SchemaBase):
    vehicle_id: int
    agreed_price: int = Field(gt=0, le=100_000_000_000, description='Prix convenu en FCFA')
    payment_method: PaymentMethod
    buyer_full_name: str = Field(min_length=2, max_length=160)
    buyer_id_number: str = Field(min_length=3, max_length=60)


class ConcludeSaleParam(SchemaBase):
    seller_full_name: str = Field(min_length=2, max_length=160)
    seller_id_number: str = Field(min_length=3, max_length=60)


class CommissionParam(SchemaBase):
    status: Literal['validee', 'payee']


class SaleCollaborator(SchemaBase):
    id: int
    full_name: str
    business_name: str | None = None
    whatsapp: str | None = None


class GetSaleDetail(SchemaBase):
    id: int
    vehicle_id: int
    vehicle: VehicleSummary
    buyer_id: int
    collaborator_id: int
    agreed_price: int
    payment_method: PaymentMethod
    status: SaleStatus
    buyer_full_name: str
    buyer_id_number: str
    seller_full_name: str | None = None
    seller_id_number: str | None = None
    concluded_at: datetime | None = None
    has_deed: bool = False
    deed_sha256: str | None = None
    commission_rate: float
    commission_amount: int
    commission_status: CommissionStatus
    created_time: datetime
    buyer: PersonContact | None = None
    collaborator: SaleCollaborator | None = None
