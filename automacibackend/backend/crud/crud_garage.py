"""Accès aux données : garages partenaires."""
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from backend.models.garage import Garage


class GarageDao:
    async def get(self, db: AsyncSession, pk: int) -> Garage | None:
        return (await db.execute(select(Garage).where(Garage.id == pk))).scalars().first()

    async def get_by_user(self, db: AsyncSession, user_id: int) -> Garage | None:
        return (await db.execute(select(Garage).where(Garage.user_id == user_id))).scalars().first()

    async def get_all(self, db: AsyncSession, active_only: bool = False) -> list[Garage]:
        stmt = select(Garage).order_by(Garage.id)
        if active_only:
            stmt = stmt.where(Garage.is_active.is_(True))
        return list((await db.execute(stmt)).scalars().all())


garage_dao = GarageDao()
