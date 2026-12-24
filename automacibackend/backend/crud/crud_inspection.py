"""Accès aux données : inspections Automa Check."""
from sqlalchemy import Select, desc, func, select
from sqlalchemy.ext.asyncio import AsyncSession

from backend.models.inspection import Inspection

CLOSED = ('certifiee', 'annulee')


class InspectionDao:
    def get_list(self, status: str | None = None) -> Select:
        stmt = select(Inspection).order_by(desc(Inspection.id))
        if status:
            stmt = stmt.where(Inspection.status == status)
        return stmt

    def for_buyer(self, buyer_id: int) -> Select:
        return select(Inspection).where(Inspection.buyer_id == buyer_id).order_by(desc(Inspection.id))

    def for_garage(self, garage_id: int, status: str | None = None) -> Select:
        stmt = select(Inspection).where(Inspection.garage_id == garage_id).order_by(desc(Inspection.id))
        if status:
            stmt = stmt.where(Inspection.status == status)
        return stmt

    async def get(self, db: AsyncSession, pk: int) -> Inspection | None:
        return (await db.execute(select(Inspection).where(Inspection.id == pk))).scalars().first()

    async def has_active(self, db: AsyncSession, vehicle_id: int, buyer_id: int) -> bool:
        return bool(await db.scalar(
            select(func.count(Inspection.id)).where(
                Inspection.vehicle_id == vehicle_id, Inspection.buyer_id == buyer_id,
                Inspection.status.not_in(CLOSED),
            )
        ))

    async def latest_certified(self, db: AsyncSession, vehicle_id: int) -> Inspection | None:
        return (await db.execute(
            select(Inspection)
            .where(Inspection.vehicle_id == vehicle_id, Inspection.status == 'certifiee')
            .order_by(desc(Inspection.certified_at), desc(Inspection.id)).limit(1)
        )).scalars().first()

    async def garage_has_mission(self, db: AsyncSession, garage_id: int, vehicle_id: int) -> bool:
        return bool(await db.scalar(
            select(func.count(Inspection.id)).where(
                Inspection.garage_id == garage_id, Inspection.vehicle_id == vehicle_id
            )
        ))

    async def count_by_status(self, db: AsyncSession) -> dict[str, int]:
        rows = await db.execute(select(Inspection.status, func.count(Inspection.id)).group_by(Inspection.status))
        return {status: count for status, count in rows.all()}


inspection_dao = InspectionDao()
