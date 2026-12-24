"""Accès aux données : essais et visites vidéo."""
from sqlalchemy import Select, desc, func, select
from sqlalchemy.ext.asyncio import AsyncSession

from backend.models.test_drive import TestDrive
from backend.models.vehicle import Vehicle

ACTIVE = ('demande', 'confirme')


class TestDriveDao:
    def for_buyer(self, buyer_id: int) -> Select:
        return select(TestDrive).where(TestDrive.buyer_id == buyer_id).order_by(desc(TestDrive.scheduled_at))

    def for_owner(self, owner_id: int, status: str | None = None) -> Select:
        stmt = (
            select(TestDrive).join(Vehicle, Vehicle.id == TestDrive.vehicle_id)
            .where(Vehicle.owner_id == owner_id).order_by(desc(TestDrive.scheduled_at))
        )
        if status:
            stmt = stmt.where(TestDrive.status == status)
        return stmt

    async def get(self, db: AsyncSession, pk: int) -> TestDrive | None:
        return (await db.execute(select(TestDrive).where(TestDrive.id == pk))).scalars().first()

    async def has_active(self, db: AsyncSession, vehicle_id: int, buyer_id: int) -> bool:
        return bool(await db.scalar(
            select(func.count(TestDrive.id)).where(
                TestDrive.vehicle_id == vehicle_id, TestDrive.buyer_id == buyer_id, TestDrive.status.in_(ACTIVE)
            )
        ))

    async def count_pending_for_owner(self, db: AsyncSession, owner_id: int) -> int:
        return int(await db.scalar(
            select(func.count(TestDrive.id)).join(Vehicle, Vehicle.id == TestDrive.vehicle_id).where(
                Vehicle.owner_id == owner_id, TestDrive.status == 'demande'
            )
        ) or 0)


test_drive_dao = TestDriveDao()
