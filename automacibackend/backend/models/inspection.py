"""Inspections Automa Check : commande, paiement confirmé, garage, grille, rapport, certification."""
from datetime import datetime

import sqlalchemy as sa
from sqlalchemy.orm import Mapped, mapped_column, relationship

from backend.common.model import Base, id_key


class Inspection(Base):
    __tablename__ = 'inspection'

    id: Mapped[id_key] = mapped_column(init=False)
    vehicle_id: Mapped[int] = mapped_column(sa.ForeignKey('vehicle.id', ondelete='CASCADE'), index=True)
    buyer_id: Mapped[int] = mapped_column(sa.ForeignKey('user.id', ondelete='CASCADE'), index=True)
    # Forfait en FCFA, figé à la commande.
    price: Mapped[int] = mapped_column(sa.BigInteger)
    garage_id: Mapped[int | None] = mapped_column(
        sa.ForeignKey('garage.id', ondelete='SET NULL'), default=None, index=True
    )
    status: Mapped[str] = mapped_column(sa.String(20), default='commandee', server_default='commandee', index=True)
    payment_reference: Mapped[str | None] = mapped_column(sa.String(120), default=None)
    paid_at: Mapped[datetime | None] = mapped_column(sa.DateTime(timezone=True), default=None)
    assigned_at: Mapped[datetime | None] = mapped_column(sa.DateTime(timezone=True), default=None)
    started_at: Mapped[datetime | None] = mapped_column(sa.DateTime(timezone=True), default=None)
    report_at: Mapped[datetime | None] = mapped_column(sa.DateTime(timezone=True), default=None)
    certified_at: Mapped[datetime | None] = mapped_column(sa.DateTime(timezone=True), default=None)
    # {code du point: {result, note?}} : voir inspection_grid.py.
    grid: Mapped[dict] = mapped_column(sa.JSON, default_factory=dict)
    score: Mapped[int | None] = mapped_column(sa.Integer, default=None)
    obd_codes: Mapped[list] = mapped_column(sa.JSON, default_factory=list)
    real_mileage_km: Mapped[int | None] = mapped_column(sa.Integer, default=None)
    vin_verified: Mapped[bool] = mapped_column(sa.Boolean, default=False, server_default='0')
    customs_verified: Mapped[bool] = mapped_column(sa.Boolean, default=False, server_default='0')
    summary: Mapped[str | None] = mapped_column(sa.Text, default=None)
    # Rapport PDF dans le bucket PRIVÉ, avec son empreinte.
    report_key: Mapped[str | None] = mapped_column(sa.String(255), default=None)
    report_sha256: Mapped[str | None] = mapped_column(sa.String(64), default=None)

    vehicle: Mapped['Vehicle'] = relationship(init=False, lazy='selectin')  # noqa: F821
    buyer: Mapped['User'] = relationship(init=False, lazy='selectin', foreign_keys=[buyer_id])  # noqa: F821
    garage: Mapped['Garage'] = relationship(init=False, lazy='selectin')  # noqa: F821
