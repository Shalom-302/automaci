"""Dossiers de cession. Non-custodial : aucun prix de vente ne transite par AutomaCI."""
from datetime import datetime

import sqlalchemy as sa
from sqlalchemy.orm import Mapped, mapped_column, relationship

from backend.common.model import Base, id_key


class Sale(Base):
    __tablename__ = 'sale'

    id: Mapped[id_key] = mapped_column(init=False)
    vehicle_id: Mapped[int] = mapped_column(sa.ForeignKey('vehicle.id', ondelete='CASCADE'), index=True)
    buyer_id: Mapped[int] = mapped_column(sa.ForeignKey('user.id', ondelete='CASCADE'), index=True)
    # Propriétaire du véhicule au moment de l'ouverture.
    collaborator_id: Mapped[int] = mapped_column(sa.ForeignKey('user.id', ondelete='CASCADE'), index=True)
    agreed_price: Mapped[int] = mapped_column(sa.BigInteger)
    # Mode de paiement DÉCLARÉ : virement | cheque_banque | sequestre.
    payment_method: Mapped[str] = mapped_column(sa.String(20))
    buyer_full_name: Mapped[str] = mapped_column(sa.String(160))
    buyer_id_number: Mapped[str] = mapped_column(sa.String(60))
    # Taux en pourcentage, figé à l'ouverture.
    commission_rate: Mapped[float] = mapped_column(sa.Float)
    commission_amount: Mapped[int] = mapped_column(sa.BigInteger)
    status: Mapped[str] = mapped_column(sa.String(20), default='ouverte', server_default='ouverte', index=True)
    seller_full_name: Mapped[str | None] = mapped_column(sa.String(160), default=None)
    seller_id_number: Mapped[str | None] = mapped_column(sa.String(60), default=None)
    concluded_at: Mapped[datetime | None] = mapped_column(sa.DateTime(timezone=True), default=None)
    # Acte de cession PDF dans le bucket PRIVÉ, avec son empreinte.
    deed_key: Mapped[str | None] = mapped_column(sa.String(255), default=None)
    deed_sha256: Mapped[str | None] = mapped_column(sa.String(64), default=None)
    commission_status: Mapped[str] = mapped_column(sa.String(20), default='estimee', server_default='estimee')

    vehicle: Mapped['Vehicle'] = relationship(init=False, lazy='selectin')  # noqa: F821
    buyer: Mapped['User'] = relationship(init=False, lazy='selectin', foreign_keys=[buyer_id])  # noqa: F821
    collaborator: Mapped['User'] = relationship(  # noqa: F821
        init=False, lazy='selectin', foreign_keys=[collaborator_id]
    )
