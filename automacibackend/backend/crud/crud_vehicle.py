"""Accès aux données : véhicules, pièces, favoris, alertes."""
from sqlalchemy import Select, asc, desc, func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from backend.crud.paging import like
from backend.models.vehicle import SearchAlert, Vehicle, VehicleDocument, VehicleFavorite


class VehicleDao:
    def search(
        self,
        *,
        status: str | None = 'publie',
        owner_id: int | None = None,
        brand: str | None = None,
        model: str | None = None,
        year_min: int | None = None,
        year_max: int | None = None,
        fuel: str | None = None,
        transmission: str | None = None,
        mileage_max: int | None = None,
        price_min: int | None = None,
        price_max: int | None = None,
        commune: str | None = None,
        inspected_only: bool = False,
        q: str | None = None,
        sort: str = 'recent',
    ) -> Select:
        stmt = select(Vehicle)
        if status:
            stmt = stmt.where(Vehicle.status == status)
        if owner_id is not None:
            stmt = stmt.where(Vehicle.owner_id == owner_id)
        if brand and brand.strip():
            stmt = stmt.where(func.lower(Vehicle.brand) == brand.strip().lower())
        if model and model.strip():
            stmt = stmt.where(Vehicle.model.ilike(like(model), escape='\\'))
        if year_min is not None:
            stmt = stmt.where(Vehicle.year >= year_min)
        if year_max is not None:
            stmt = stmt.where(Vehicle.year <= year_max)
        if fuel:
            stmt = stmt.where(Vehicle.fuel == fuel)
        if transmission:
            stmt = stmt.where(Vehicle.transmission == transmission)
        if mileage_max is not None:
            stmt = stmt.where(Vehicle.mileage_km <= mileage_max)
        if price_min is not None:
            stmt = stmt.where(Vehicle.price >= price_min)
        if price_max is not None:
            stmt = stmt.where(Vehicle.price <= price_max)
        if commune and commune.strip():
            stmt = stmt.where(func.lower(Vehicle.commune) == commune.strip().lower())
        if inspected_only:
            stmt = stmt.where(Vehicle.inspection_score.is_not(None))
        if q and q.strip():
            pattern = like(q)
            stmt = stmt.where(or_(
                Vehicle.brand.ilike(pattern, escape='\\'),
                Vehicle.model.ilike(pattern, escape='\\'),
                (Vehicle.brand + ' ' + Vehicle.model).ilike(pattern, escape='\\'),
                Vehicle.commune.ilike(pattern, escape='\\'),
            ))
        if sort == 'price_asc':
            return stmt.order_by(asc(Vehicle.price), desc(Vehicle.is_featured), desc(Vehicle.id))
        if sort == 'price_desc':
            return stmt.order_by(desc(Vehicle.price), desc(Vehicle.is_featured), desc(Vehicle.id))
        # « recent » : les véhicules mis en avant d'abord, puis les plus récents.
        return stmt.order_by(
            desc(Vehicle.is_featured), desc(func.coalesce(Vehicle.published_at, Vehicle.created_time)), desc(Vehicle.id)
        )

    def favorites_of(self, user_id: int) -> Select:
        return (
            select(Vehicle)
            .join(VehicleFavorite, VehicleFavorite.vehicle_id == Vehicle.id)
            .where(VehicleFavorite.user_id == user_id, Vehicle.status.in_(('publie', 'vendu')))
            .order_by(desc(VehicleFavorite.id))
        )

    async def get(self, db: AsyncSession, pk: int) -> Vehicle | None:
        return (await db.execute(select(Vehicle).where(Vehicle.id == pk))).scalars().first()

    async def get_by_vin(self, db: AsyncSession, vin: str) -> Vehicle | None:
        return (await db.execute(select(Vehicle).where(Vehicle.vin == vin))).scalars().first()

    async def count_by_status(self, db: AsyncSession, owner_id: int | None = None) -> dict[str, int]:
        stmt = select(Vehicle.status, func.count(Vehicle.id)).group_by(Vehicle.status)
        if owner_id is not None:
            stmt = stmt.where(Vehicle.owner_id == owner_id)
        return {status: count for status, count in (await db.execute(stmt)).all()}

    async def brands(self, db: AsyncSession) -> list[tuple[str, int]]:
        rows = await db.execute(
            select(Vehicle.brand, func.count(Vehicle.id))
            .where(Vehicle.status == 'publie')
            .group_by(Vehicle.brand)
            .order_by(desc(func.count(Vehicle.id)), Vehicle.brand)
        )
        return [(brand, count) for brand, count in rows.all()]

    async def published_prices(self, db: AsyncSession, brand: str, model: str, year: int) -> list[int]:
        """Prix affichés des véhicules publiés comparables (année ± 2)."""
        rows = await db.execute(
            select(Vehicle.price).where(
                Vehicle.status == 'publie',
                func.lower(Vehicle.brand) == brand.strip().lower(),
                func.lower(Vehicle.model) == model.strip().lower(),
                Vehicle.year.between(year - 2, year + 2),
            )
        )
        return [int(p) for p in rows.scalars().all()]


class VehicleDocumentDao:
    async def get(self, db: AsyncSession, pk: int) -> VehicleDocument | None:
        return (await db.execute(select(VehicleDocument).where(VehicleDocument.id == pk))).scalars().first()


class FavoriteDao:
    async def ids_for_user(self, db: AsyncSession, user_id: int, vehicle_ids: list[int]) -> set[int]:
        if not vehicle_ids:
            return set()
        rows = await db.execute(
            select(VehicleFavorite.vehicle_id).where(
                VehicleFavorite.user_id == user_id, VehicleFavorite.vehicle_id.in_(vehicle_ids)
            )
        )
        return set(rows.scalars().all())

    async def get(self, db: AsyncSession, user_id: int, vehicle_id: int) -> VehicleFavorite | None:
        return (await db.execute(
            select(VehicleFavorite).where(
                VehicleFavorite.user_id == user_id, VehicleFavorite.vehicle_id == vehicle_id
            )
        )).scalars().first()


class AlertDao:
    async def for_user(self, db: AsyncSession, user_id: int) -> list[SearchAlert]:
        rows = await db.execute(
            select(SearchAlert).where(SearchAlert.user_id == user_id).order_by(desc(SearchAlert.id))
        )
        return list(rows.scalars().all())

    async def count_for_user(self, db: AsyncSession, user_id: int) -> int:
        return int(await db.scalar(
            select(func.count(SearchAlert.id)).where(SearchAlert.user_id == user_id)
        ) or 0)

    async def get(self, db: AsyncSession, pk: int) -> SearchAlert | None:
        return (await db.execute(select(SearchAlert).where(SearchAlert.id == pk))).scalars().first()

    async def matching(self, db: AsyncSession, vehicle: Vehicle, inspected_only: bool | None = None) -> list[SearchAlert]:
        """Alertes actives que ce véhicule satisfait (hors celles de son propriétaire)."""
        stmt = select(SearchAlert).where(
            SearchAlert.is_active.is_(True),
            SearchAlert.user_id != vehicle.owner_id,
            or_(SearchAlert.brand.is_(None), func.lower(SearchAlert.brand) == vehicle.brand.lower()),
            or_(SearchAlert.model.is_(None), func.lower(SearchAlert.model) == vehicle.model.lower()),
            or_(SearchAlert.max_price.is_(None), SearchAlert.max_price >= vehicle.price),
            or_(SearchAlert.commune.is_(None), func.lower(SearchAlert.commune) == vehicle.commune.lower()),
        )
        if inspected_only is not None:
            stmt = stmt.where(SearchAlert.inspected_only.is_(inspected_only))
        return list((await db.execute(stmt.limit(200))).scalars().all())


vehicle_dao = VehicleDao()
vehicle_document_dao = VehicleDocumentDao()
favorite_dao = FavoriteDao()
alert_dao = AlertDao()
