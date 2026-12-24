"""Accès aux données : profils collaborateurs et pièces KYC."""
from sqlalchemy import Select, func, select
from sqlalchemy.ext.asyncio import AsyncSession

from backend.models.collaborator import CollaboratorProfile, KycDocument


class ProfileDao:
    async def get(self, db: AsyncSession, pk: int) -> CollaboratorProfile | None:
        return (await db.execute(select(CollaboratorProfile).where(CollaboratorProfile.id == pk))).scalars().first()

    async def get_by_user(self, db: AsyncSession, user_id: int) -> CollaboratorProfile | None:
        return (await db.execute(
            select(CollaboratorProfile).where(CollaboratorProfile.user_id == user_id)
        )).scalars().first()

    async def get_map(self, db: AsyncSession, user_ids: list[int]) -> dict[int, CollaboratorProfile]:
        if not user_ids:
            return {}
        rows = await db.execute(select(CollaboratorProfile).where(CollaboratorProfile.user_id.in_(user_ids)))
        return {p.user_id: p for p in rows.scalars().all()}

    def get_list(self, status: str | None = None) -> Select:
        # Les plus anciennes demandes d'abord.
        stmt = select(CollaboratorProfile).order_by(CollaboratorProfile.id)
        if status:
            stmt = stmt.where(CollaboratorProfile.kyc_status == status)
        return stmt

    async def count_by_status(self, db: AsyncSession, status: str) -> int:
        return int(await db.scalar(
            select(func.count(CollaboratorProfile.id)).where(CollaboratorProfile.kyc_status == status)
        ) or 0)


class KycDocumentDao:
    async def get(self, db: AsyncSession, pk: int) -> KycDocument | None:
        return (await db.execute(select(KycDocument).where(KycDocument.id == pk))).scalars().first()


profile_dao = ProfileDao()
kyc_document_dao = KycDocumentDao()
