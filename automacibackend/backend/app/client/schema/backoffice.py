"""Schémas : tableau de bord du back-office."""
from backend.common.schema import SchemaBase


class BackofficeDashboard(SchemaBase):
    vehicles_by_status: dict[str, int]
    kyc_pending: int
    inspections_by_status: dict[str, int]
    sales_open: int
    sales_concluded: int
    # Commissions des ventes conclues qui ne sont pas encore payées (FCFA).
    commissions_due: int
