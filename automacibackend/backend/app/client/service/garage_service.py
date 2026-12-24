"""Garages partenaires : création par l'administration (compte + rôle ``garage``)."""
from backend.app.client.schema import garage as schema
from backend.app.client.service.domain_common import drop_session_cache, grant_role
from backend.common.enums import Role as RoleEnum
from backend.common.exception import errors
from backend.common.security.permissions import is_admin
from backend.crud.crud_garage import garage_dao
from backend.crud.crud_user import user_dao
from backend.database.db_postgres import async_db_session
from backend.models.garage import Garage
from backend.utils.phone import normalize_phone
from backend.utils.timezone import timezone


def garage_detail(garage: Garage) -> schema.GetGarageDetail:
    return schema.GetGarageDetail(
        id=garage.id, user_id=garage.user_id, name=garage.name, commune=garage.commune,
        address=garage.address, phone=garage.phone, latitude=garage.latitude, longitude=garage.longitude,
        is_active=bool(garage.is_active), approved_at=garage.approved_at, created_time=garage.created_time,
    )


def _phone(value: str) -> str:
    try:
        return normalize_phone(value)
    except ValueError as exc:
        raise errors.RequestError(msg='Numéro de téléphone invalide (indicatif + numéro).') from exc


async def garage_of(db, user) -> Garage:
    """Garage du compte connecté ; 404 s'il n'en a pas."""
    garage = await garage_dao.get_by_user(db, user.id)
    if garage is None:
        raise errors.NotFoundError(msg="Aucun garage n'est rattaché à ce compte.")
    return garage


class GarageService:
    @staticmethod
    async def me(*, user) -> schema.GetGarageDetail:
        async with async_db_session() as db:
            return garage_detail(await garage_of(db, user))

    @staticmethod
    async def admin_list() -> list[schema.GetGarageDetail]:
        async with async_db_session() as db:
            return [garage_detail(g) for g in await garage_dao.get_all(db)]

    @staticmethod
    async def admin_create(*, obj: schema.CreateGarageParam) -> schema.GetGarageDetail:
        phone = _phone(obj.phone)
        async with async_db_session.begin() as db:
            user = await user_dao.get_by_phone(db, phone)
            if user is None:
                user = await user_dao.add_whatsapp_customer(db, phone, full_name=obj.name.strip())
            elif is_admin(user):
                # Qui confirme les paiements et affecte les garages ne peut pas aussi certifier.
                raise errors.ForbiddenError(msg="Un compte administrateur ne peut pas être rattaché à un garage.")
            elif await garage_dao.get_by_user(db, user.id) is not None:
                raise errors.ForbiddenError(msg='Un garage est déjà rattaché à ce numéro.')
            garage = Garage(
                user_id=user.id, name=obj.name.strip(), commune=obj.commune.strip(), phone=phone,
                address=(obj.address or '').strip() or None, latitude=obj.latitude, longitude=obj.longitude,
                is_active=True, approved_at=timezone.now(),
            )
            db.add(garage)
            await db.flush()
            await db.refresh(garage)
            x_id = await grant_role(db, user.id, RoleEnum.GARAGE.value)
            detail = garage_detail(garage)
        await drop_session_cache(x_id)
        return detail

    @staticmethod
    async def admin_update(*, pk: int, obj: schema.UpdateGarageParam) -> schema.GetGarageDetail:
        async with async_db_session.begin() as db:
            garage = await garage_dao.get(db, pk)
            if garage is None:
                raise errors.NotFoundError(msg='Garage introuvable.')
            for field, value in obj.model_dump(exclude_unset=True).items():
                if field == 'phone' and value:
                    value = _phone(value)
                if isinstance(value, str):
                    value = value.strip() or None
                # Nom, commune, téléphone et état ne peuvent pas être effacés.
                if value is None and field in ('name', 'commune', 'phone', 'is_active'):
                    continue
                setattr(garage, field, value)
            await db.flush()
            await db.refresh(garage)
            return garage_detail(garage)


garage_service: GarageService = GarageService()
