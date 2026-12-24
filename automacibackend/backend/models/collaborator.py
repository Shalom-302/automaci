"""Collaborateurs (démarcheurs, parcs) et leurs pièces KYC."""
from datetime import datetime

import sqlalchemy as sa
from sqlalchemy.orm import Mapped, mapped_column, relationship

from backend.common.model import Base, id_key


class CollaboratorProfile(Base):
    """Demande et fiche d'un collaborateur. Le rôle n'est donné qu'à l'approbation du KYC."""

    __tablename__ = 'collaborator_profile'

    id: Mapped[id_key] = mapped_column(init=False)
    user_id: Mapped[int] = mapped_column(sa.ForeignKey('user.id', ondelete='CASCADE'), unique=True, index=True)
    kind: Mapped[str] = mapped_column(sa.String(20))                      # independant | parc
    business_name: Mapped[str | None] = mapped_column(sa.String(160), default=None)
    zone: Mapped[str | None] = mapped_column(sa.String(160), default=None)
    # Numéro affiché aux acheteurs (sinon : numéro du compte).
    whatsapp: Mapped[str | None] = mapped_column(sa.String(20), default=None)
    kyc_status: Mapped[str] = mapped_column(
        sa.String(20), default='en_attente', server_default='en_attente', index=True
    )
    kyc_note: Mapped[str | None] = mapped_column(sa.Text, default=None)
    charter_accepted_at: Mapped[datetime | None] = mapped_column(sa.DateTime(timezone=True), default=None)
    reviewed_by_id: Mapped[int | None] = mapped_column(sa.ForeignKey('user.id', ondelete='SET NULL'), default=None)
    reviewed_at: Mapped[datetime | None] = mapped_column(sa.DateTime(timezone=True), default=None)

    user: Mapped['User'] = relationship(init=False, lazy='selectin', foreign_keys=[user_id])  # noqa: F821
    documents: Mapped[list['KycDocument']] = relationship(
        init=False, lazy='selectin', cascade='all, delete-orphan', order_by='KycDocument.id'
    )


class KycDocument(Base):
    """Pièce KYC. Privée et immuable : une correction est une nouvelle pièce."""

    __tablename__ = 'kyc_document'

    id: Mapped[id_key] = mapped_column(init=False)
    profile_id: Mapped[int] = mapped_column(sa.ForeignKey('collaborator_profile.id', ondelete='CASCADE'), index=True)
    kind: Mapped[str] = mapped_column(sa.String(30))
    # Clé dans le bucket PRIVÉ : jamais renvoyée au client.
    storage_key: Mapped[str] = mapped_column(sa.String(255))
    sha256: Mapped[str] = mapped_column(sa.String(64))
    uploaded_at: Mapped[datetime] = mapped_column(sa.DateTime(timezone=True))
