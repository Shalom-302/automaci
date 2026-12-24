"""Demandes d'essai routier ou de visite vidéo WhatsApp."""
from datetime import datetime

import sqlalchemy as sa
from sqlalchemy.orm import Mapped, mapped_column, relationship

from backend.common.model import Base, id_key


class TestDrive(Base):
    """Sert aussi de preuve d'antériorité pour la commission du collaborateur."""

    __tablename__ = 'test_drive'

    id: Mapped[id_key] = mapped_column(init=False)
    vehicle_id: Mapped[int] = mapped_column(sa.ForeignKey('vehicle.id', ondelete='CASCADE'), index=True)
    buyer_id: Mapped[int] = mapped_column(sa.ForeignKey('user.id', ondelete='CASCADE'), index=True)
    kind: Mapped[str] = mapped_column(sa.String(20))                      # essai | video_whatsapp
    scheduled_at: Mapped[datetime] = mapped_column(sa.DateTime(timezone=True))
    note: Mapped[str | None] = mapped_column(sa.Text, default=None)
    status: Mapped[str] = mapped_column(sa.String(20), default='demande', server_default='demande', index=True)
    cancel_reason: Mapped[str | None] = mapped_column(sa.Text, default=None)

    vehicle: Mapped['Vehicle'] = relationship(init=False, lazy='selectin')  # noqa: F821
    buyer: Mapped['User'] = relationship(init=False, lazy='selectin', foreign_keys=[buyer_id])  # noqa: F821
