"""Véhicules, pièces du véhicule, favoris et alertes d'arrivage. Montants en FCFA entiers."""
from datetime import datetime

import sqlalchemy as sa
from sqlalchemy.orm import Mapped, mapped_column, relationship

from backend.common.model import Base, id_key


class Vehicle(Base):
    __tablename__ = 'vehicle'

    id: Mapped[id_key] = mapped_column(init=False)
    owner_id: Mapped[int] = mapped_column(sa.ForeignKey('user.id', ondelete='CASCADE'), index=True)
    brand: Mapped[str] = mapped_column(sa.String(60), index=True)
    model: Mapped[str] = mapped_column(sa.String(80), index=True)
    year: Mapped[int] = mapped_column(sa.Integer, index=True)
    fuel: Mapped[str] = mapped_column(sa.String(20))
    transmission: Mapped[str] = mapped_column(sa.String(20))
    mileage_km: Mapped[int] = mapped_column(sa.Integer)
    price: Mapped[int] = mapped_column(sa.BigInteger, index=True)
    commune: Mapped[str] = mapped_column(sa.String(80), index=True)
    origin: Mapped[str] = mapped_column(sa.String(20), default='local', server_default='local')
    quartier: Mapped[str | None] = mapped_column(sa.String(120), default=None)
    color: Mapped[str | None] = mapped_column(sa.String(40), default=None)
    description: Mapped[str | None] = mapped_column(sa.Text, default=None)
    # 17 caractères en majuscules ; unique quand il est renseigné.
    vin: Mapped[str | None] = mapped_column(sa.String(17), unique=True, default=None)
    # Clés des photos publiques (servies par /api/v1/media/<clé>).
    photos: Mapped[list] = mapped_column(sa.JSON, default_factory=list)
    video_url: Mapped[str | None] = mapped_column(sa.String(500), default=None)
    latitude: Mapped[float | None] = mapped_column(sa.Float, default=None)
    longitude: Mapped[float | None] = mapped_column(sa.Float, default=None)
    status: Mapped[str] = mapped_column(sa.String(20), default='brouillon', server_default='brouillon', index=True)
    # Décision de l'administration : complétude du dossier, jamais l'état mécanique.
    review_note: Mapped[str | None] = mapped_column(sa.Text, default=None)
    reviewed_by_id: Mapped[int | None] = mapped_column(sa.ForeignKey('user.id', ondelete='SET NULL'), default=None)
    reviewed_at: Mapped[datetime | None] = mapped_column(sa.DateTime(timezone=True), default=None)
    published_at: Mapped[datetime | None] = mapped_column(sa.DateTime(timezone=True), default=None)
    is_featured: Mapped[bool] = mapped_column(sa.Boolean, default=False, server_default='0')
    # Report de la dernière inspection certifiée (écrit uniquement à la signature du garage).
    inspection_score: Mapped[int | None] = mapped_column(sa.Integer, default=None)
    inspected_by: Mapped[str | None] = mapped_column(sa.String(160), default=None)
    inspected_at: Mapped[datetime | None] = mapped_column(sa.DateTime(timezone=True), default=None)
    vin_verified: Mapped[bool] = mapped_column(sa.Boolean, default=False, server_default='0')
    customs_verified: Mapped[bool] = mapped_column(sa.Boolean, default=False, server_default='0')

    owner: Mapped['User'] = relationship(init=False, lazy='selectin', foreign_keys=[owner_id])  # noqa: F821
    documents: Mapped[list['VehicleDocument']] = relationship(
        init=False, lazy='selectin', cascade='all, delete-orphan', order_by='VehicleDocument.id'
    )


class VehicleDocument(Base):
    """Pièce du véhicule (carte grise, douane...). Privée et immuable."""

    __tablename__ = 'vehicle_document'

    id: Mapped[id_key] = mapped_column(init=False)
    vehicle_id: Mapped[int] = mapped_column(sa.ForeignKey('vehicle.id', ondelete='CASCADE'), index=True)
    kind: Mapped[str] = mapped_column(sa.String(30))
    # Clé dans le bucket PRIVÉ : jamais renvoyée au client.
    storage_key: Mapped[str] = mapped_column(sa.String(255))
    sha256: Mapped[str] = mapped_column(sa.String(64))
    uploaded_at: Mapped[datetime] = mapped_column(sa.DateTime(timezone=True))
    uploaded_by_id: Mapped[int | None] = mapped_column(sa.ForeignKey('user.id', ondelete='SET NULL'), default=None)
    latitude: Mapped[float | None] = mapped_column(sa.Float, default=None)
    longitude: Mapped[float | None] = mapped_column(sa.Float, default=None)
    original_name: Mapped[str | None] = mapped_column(sa.String(255), default=None)


class VehicleFavorite(Base):
    __tablename__ = 'vehicle_favorite'
    __table_args__ = (sa.UniqueConstraint('user_id', 'vehicle_id', name='uq_favorite_user_vehicle'),)

    id: Mapped[id_key] = mapped_column(init=False)
    user_id: Mapped[int] = mapped_column(sa.ForeignKey('user.id', ondelete='CASCADE'), index=True)
    vehicle_id: Mapped[int] = mapped_column(sa.ForeignKey('vehicle.id', ondelete='CASCADE'), index=True)


class SearchAlert(Base):
    """Alerte d'arrivage : message WhatsApp quand un véhicule correspondant est publié."""

    __tablename__ = 'search_alert'

    id: Mapped[id_key] = mapped_column(init=False)
    user_id: Mapped[int] = mapped_column(sa.ForeignKey('user.id', ondelete='CASCADE'), index=True)
    brand: Mapped[str | None] = mapped_column(sa.String(60), default=None)
    model: Mapped[str | None] = mapped_column(sa.String(80), default=None)
    max_price: Mapped[int | None] = mapped_column(sa.BigInteger, default=None)
    commune: Mapped[str | None] = mapped_column(sa.String(80), default=None)
    inspected_only: Mapped[bool] = mapped_column(sa.Boolean, default=False, server_default='0')
    is_active: Mapped[bool] = mapped_column(sa.Boolean, default=True, server_default='1')

    user: Mapped['User'] = relationship(init=False, lazy='selectin', foreign_keys=[user_id])  # noqa: F821
