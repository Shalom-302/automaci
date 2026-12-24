"""Outils partagés par les services du domaine AutomaCI."""
from backend.app.client.schema.test_drive import PersonContact
from backend.app.client.schema.vehicle import VehicleSummary
from backend.app.client.service import storage_service
from backend.common.exception import errors
from backend.core.conf import settings
from backend.crud.crud_role import role_dao
from backend.crud.crud_user import user_dao
from backend.database.db_redis import redis_client
from backend.models import Role
from backend.utils.timezone import timezone


def display_name(user, fallback: str = 'Utilisateur AutomaCI') -> str:
    if user is None:
        return fallback
    return (getattr(user, 'full_name', None) or getattr(user, 'pseudo', None) or fallback).strip()


def contact(user) -> PersonContact:
    return PersonContact(full_name=display_name(user), phone=getattr(user, 'phone', None))


def page_data(items: list, total: int, page: int, size: int) -> dict:
    """Forme des listes paginées du contrat : ``{items, total, page, size}``."""
    return {'items': items, 'total': total, 'page': page, 'size': size}


def money(amount: int) -> str:
    """12 500 000 FCFA (espaces insécables remplacés par des espaces simples)."""
    return f'{int(amount):,}'.replace(',', ' ') + ' FCFA'


def aware(value):
    """Date avec fuseau : une date naïve est lue dans le fuseau de l'application."""
    return value if value.tzinfo else value.replace(tzinfo=timezone.tz_info)


def vehicle_summary(vehicle) -> VehicleSummary:
    photos = list(vehicle.photos or [])
    return VehicleSummary(
        id=vehicle.id, brand=vehicle.brand, model=vehicle.model, year=vehicle.year, vin=vehicle.vin,
        price=vehicle.price,
        commune=vehicle.commune, fuel=vehicle.fuel, transmission=vehicle.transmission,
        mileage_km=vehicle.mileage_km, status=vehicle.status, photo=photos[0] if photos else None,
        is_inspected=vehicle.inspection_score is not None, inspection_score=vehicle.inspection_score,
    )


async def load_private_file(key: str | None) -> tuple[bytes, str]:
    """Contenu et type d'une pièce privée ; 404 lisible si l'archive ne la trouve pas."""
    if not key:
        raise errors.NotFoundError(msg='Fichier introuvable.')
    try:
        content = await storage_service.load_private(key)
    except Exception as exc:  # noqa: BLE001
        raise errors.NotFoundError(msg='Fichier introuvable dans les archives.') from exc
    return content, storage_service.content_type_for(storage_service.ext_of(key))


async def grant_role(db, user_id: int, role_name: str) -> str:
    """Ajoute un rôle à un compte et renvoie son x_id (pour vider le cache de session)."""
    user = await user_dao.get_with_relation(db, id=user_id, populates=['roles'])
    if user is None:
        raise errors.NotFoundError(msg='Compte introuvable.')
    if role_name not in {r.name for r in user.roles}:
        role = await role_dao.get_by_name(db, role_name)
        if role is None:
            role = Role(name=role_name)
            db.add(role)
            await db.flush()
        user.roles.append(role)
        await db.flush()
    return user.x_id


async def revoke_role(db, user_id: int, role_name: str) -> str | None:
    user = await user_dao.get_with_relation(db, id=user_id, populates=['roles'])
    if user is None:
        return None
    if role_name in {r.name for r in user.roles}:
        user.roles[:] = [r for r in user.roles if r.name != role_name]
        await db.flush()
    return user.x_id


async def drop_session_cache(x_id: str | None) -> None:
    """Le middleware JWT met les rôles en cache : on l'invalide après un changement de rôle."""
    if not x_id:
        return
    try:
        await redis_client.delete(f'{settings.JWT_USER_REDIS_PREFIX}:{x_id}')
    except Exception:  # noqa: BLE001 - le cache expirera de lui-même
        pass
