"""Garages partenaires agréés : seuls auteurs d'un score Automa Check."""
from datetime import datetime

import sqlalchemy as sa
from sqlalchemy.orm import Mapped, mapped_column

from backend.common.model import Base, id_key


class Garage(Base):
    __tablename__ = 'garage'

    id: Mapped[id_key] = mapped_column(init=False)
    # Compte qui se connecte pour ce garage.
    user_id: Mapped[int] = mapped_column(sa.ForeignKey('user.id', ondelete='CASCADE'), unique=True, index=True)
    name: Mapped[str] = mapped_column(sa.String(160))
    commune: Mapped[str] = mapped_column(sa.String(80), index=True)
    phone: Mapped[str] = mapped_column(sa.String(20))
    address: Mapped[str | None] = mapped_column(sa.String(255), default=None)
    latitude: Mapped[float | None] = mapped_column(sa.Float, default=None)
    longitude: Mapped[float | None] = mapped_column(sa.Float, default=None)
    is_active: Mapped[bool] = mapped_column(sa.Boolean, default=True, server_default='1')
    approved_at: Mapped[datetime | None] = mapped_column(sa.DateTime(timezone=True), default=None)
