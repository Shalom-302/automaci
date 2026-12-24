"""Accès aux données : dossiers de cession et commissions."""
from sqlalchemy import Select, desc, func, select
from sqlalchemy.ext.asyncio import AsyncSession

from backend.models.sale import Sale
from backend.models.vehicle import Vehicle


class SaleDao:
    def get_list(self, status: str | None = None) -> Select:
        stmt = select(Sale).order_by(desc(Sale.id))
        if status:
            stmt = stmt.where(Sale.status == status)
        return stmt

    def for_buyer(self, buyer_id: int) -> Select:
        return select(Sale).where(Sale.buyer_id == buyer_id).order_by(desc(Sale.id))

    def for_collaborator(self, collaborator_id: int) -> Select:
        return select(Sale).where(Sale.collaborator_id == collaborator_id).order_by(desc(Sale.id))

    async def get(self, db: AsyncSession, pk: int) -> Sale | None:
        return (await db.execute(select(Sale).where(Sale.id == pk))).scalars().first()

    async def get_open_for_vehicle(self, db: AsyncSession, vehicle_id: int) -> Sale | None:
        return (await db.execute(
            select(Sale).where(Sale.vehicle_id == vehicle_id, Sale.status == 'ouverte')
        )).scalars().first()

    async def get_concluded_for_vehicle(self, db: AsyncSession, vehicle_id: int) -> Sale | None:
        return (await db.execute(
            select(Sale).where(Sale.vehicle_id == vehicle_id, Sale.status == 'conclue').order_by(desc(Sale.id))
        )).scalars().first()

    async def count_by_status(self, db: AsyncSession, collaborator_id: int | None = None) -> dict[str, int]:
        stmt = select(Sale.status, func.count(Sale.id)).group_by(Sale.status)
        if collaborator_id is not None:
            stmt = stmt.where(Sale.collaborator_id == collaborator_id)
        return {status: count for status, count in (await db.execute(stmt)).all()}

    async def commission_totals(self, db: AsyncSession, collaborator_id: int) -> dict[str, int]:
        """Somme des commissions par état, hors ventes annulées."""
        rows = await db.execute(
            select(Sale.commission_status, func.coalesce(func.sum(Sale.commission_amount), 0))
            .where(Sale.collaborator_id == collaborator_id, Sale.status != 'annulee')
            .group_by(Sale.commission_status)
        )
        return {status: int(total) for status, total in rows.all()}

    async def commissions_due(self, db: AsyncSession) -> int:
        """Commissions des ventes conclues qui ne sont pas encore payées."""
        return int(await db.scalar(
            select(func.coalesce(func.sum(Sale.commission_amount), 0)).where(
                Sale.status == 'conclue', Sale.commission_status != 'payee'
            )
        ) or 0)

    async def concluded_prices(self, db: AsyncSession, brand: str, model: str, year: int) -> list[int]:
        """Prix convenus des ventes conclues sur des véhicules comparables (année ± 2)."""
        rows = await db.execute(
            select(Sale.agreed_price).join(Vehicle, Vehicle.id == Sale.vehicle_id).where(
                Sale.status == 'conclue',
                func.lower(Vehicle.brand) == brand.strip().lower(),
                func.lower(Vehicle.model) == model.strip().lower(),
                Vehicle.year.between(year - 2, year + 2),
            )
        )
        return [int(p) for p in rows.scalars().all()]


sale_dao = SaleDao()
