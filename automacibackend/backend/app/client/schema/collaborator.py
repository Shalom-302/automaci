"""Schémas : profil collaborateur, KYC, tableau de bord."""
from datetime import datetime
from typing import Literal

from pydantic import Field

from backend.common.enums import CollaboratorKind, KycDocumentKind, KycStatus
from backend.common.schema import SchemaBase


class ApplyCollaboratorParam(SchemaBase):
    kind: CollaboratorKind
    business_name: str | None = Field(default=None, max_length=160)
    zone: str | None = Field(default=None, max_length=160)
    whatsapp: str | None = Field(default=None, max_length=30)
    # La charte anti-contournement doit être acceptée : true obligatoire.
    accept_charter: bool


class GetKycDocumentDetail(SchemaBase):
    id: int
    kind: KycDocumentKind
    sha256: str
    uploaded_at: datetime


class ProfileUser(SchemaBase):
    id: int
    full_name: str
    phone: str | None = None


class GetProfileDetail(SchemaBase):
    id: int
    user_id: int
    kind: CollaboratorKind
    business_name: str | None = None
    zone: str | None = None
    whatsapp: str | None = None
    kyc_status: KycStatus
    kyc_note: str | None = None
    charter_accepted_at: datetime | None = None
    reviewed_at: datetime | None = None
    created_time: datetime
    documents: list[GetKycDocumentDetail] = Field(default_factory=list)
    # Pièces KYC encore attendues pour que la demande soit complète.
    missing_documents: list[str] = Field(default_factory=list)
    # Renseigné seulement au back-office.
    user: ProfileUser | None = None


class KycDecisionParam(SchemaBase):
    decision: Literal['approuve', 'rejete']
    note: str | None = Field(default=None, max_length=2000)


class CommissionTotals(SchemaBase):
    estimee: int = 0
    validee: int = 0
    payee: int = 0


class CollaboratorDashboard(SchemaBase):
    vehicles_by_status: dict[str, int]
    test_drives_pending: int
    sales_open: int
    commissions: CommissionTotals
