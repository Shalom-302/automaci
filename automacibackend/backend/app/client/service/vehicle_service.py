"""Véhicules : catalogue public, espace du collaborateur, pièces, favoris, alertes, cote,
contrôle par l'administration.

Règles tenues ici :
- seuls les véhicules ``publie`` sont au catalogue ; ``vendu`` reste lisible par lien direct ;
- le propriétaire ne modifie son véhicule qu'en ``brouillon`` ou ``rejete`` ;
- l'administration juge la COMPLÉTUDE du dossier (``complet``), jamais l'état mécanique ;
- une pièce du véhicule est privée et immuable : aucune fonction ne la modifie ni ne la supprime.
"""
import asyncio
import statistics
from datetime import UTC, datetime

from backend.app.client.schema import vehicle as schema
from backend.app.client.service import inspection_grid, storage_service
from backend.app.client.service.domain_common import display_name, load_private_file, money, page_data
from backend.app.client.service.otp_service import send_whatsapp_text
from backend.common.enums import VehicleDocumentKind, VehicleOrigin, VehicleStatus
from backend.common.exception import errors
from backend.common.log import log
from backend.common.enums import Role as RoleEnum
from backend.common.security.permissions import has_role, is_admin
from backend.core.conf import settings
from backend.crud.crud_collaborator import profile_dao
from backend.crud.crud_inspection import inspection_dao
from backend.crud.crud_sale import sale_dao
from backend.crud.crud_vehicle import alert_dao, favorite_dao, vehicle_dao, vehicle_document_dao
from backend.crud.paging import fetch_page
from backend.database.db_postgres import async_db_session
from backend.models.vehicle import SearchAlert, Vehicle, VehicleDocument, VehicleFavorite
from backend.utils.timezone import timezone

MIN_PHOTOS = 4
MAX_PHOTOS = 12
MAX_ALERTS = 5
EDITABLE = (VehicleStatus.BROUILLON.value, VehicleStatus.REJETE.value)
PUBLIC = (VehicleStatus.PUBLIE.value, VehicleStatus.VENDU.value)
REQUIRED_DOCUMENTS = (
    VehicleDocumentKind.CARTE_GRISE.value,
    VehicleDocumentKind.VISITE_TECHNIQUE.value,
    VehicleDocumentKind.ASSURANCE.value,
    VehicleDocumentKind.VIN_PHOTO.value,
    VehicleDocumentKind.CNI_PROPRIETAIRE.value,
    VehicleDocumentKind.MANDAT.value,
)
_REQUIRED_FIELDS = {
    'brand', 'model', 'year', 'fuel', 'transmission', 'mileage_km', 'price', 'commune', 'origin',
}
_STRIPPED_FIELDS = {'brand', 'model', 'commune', 'quartier', 'color'}
# Champs qui identifient le véhicule inspecté : les modifier périme le badge d'inspection.
_IDENTITY_FIELDS = ('vin', 'brand', 'model', 'year', 'mileage_km', 'origin')

# Tâches d'envoi WhatsApp en cours (référence gardée pour qu'elles ne soient pas ramassées).
_background: set[asyncio.Task] = set()


def required_documents(vehicle: Vehicle) -> list[str]:
    kinds = list(REQUIRED_DOCUMENTS)
    if vehicle.origin == VehicleOrigin.IMPORTE.value:
        kinds.append(VehicleDocumentKind.DOUANE.value)
    return kinds


def missing_documents(vehicle: Vehicle) -> list[str]:
    present = {d.kind for d in (vehicle.documents or [])}
    return [kind for kind in required_documents(vehicle) if kind not in present]


def document_detail(doc: VehicleDocument) -> schema.GetVehicleDocumentDetail:
    return schema.GetVehicleDocumentDetail(
        id=doc.id, kind=doc.kind, sha256=doc.sha256, uploaded_at=doc.uploaded_at,
        latitude=doc.latitude, longitude=doc.longitude, original_name=doc.original_name,
    )


def _clean(field: str, value):
    value = getattr(value, 'value', value)
    if field in _STRIPPED_FIELDS and isinstance(value, str):
        value = value.strip() or None
    return value


def _check_year(year: int) -> None:
    limit = timezone.now().year + 1
    if year > limit:
        raise errors.RequestError(msg=f"L'année du véhicule ne peut pas dépasser {limit}.")


async def _check_vin_free(db, vin: str | None, vehicle_id: int | None) -> None:
    if not vin:
        return
    other = await vehicle_dao.get_by_vin(db, vin)
    if other is not None and other.id != vehicle_id:
        raise errors.ForbiddenError(msg='Ce numéro de châssis (VIN) est déjà enregistré sur un autre véhicule.')


async def build_details(
    db, vehicles: list[Vehicle], viewer, with_documents: bool = False
) -> list[schema.GetVehicleDetail]:
    viewer_id = getattr(viewer, 'id', None)
    admin = viewer is not None and is_admin(viewer)
    profiles = await profile_dao.get_map(db, list({v.owner_id for v in vehicles}))
    favorites = await favorite_dao.ids_for_user(db, viewer_id, [v.id for v in vehicles]) if viewer_id else set()
    result = []
    for v in vehicles:
        profile = profiles.get(v.owner_id)
        owner_phone = getattr(v.owner, 'phone', None)
        if not (owner_phone or '').isdigit():
            owner_phone = None
        manages = admin or (viewer_id is not None and viewer_id == v.owner_id)
        result.append(schema.GetVehicleDetail(
            id=v.id, owner_id=v.owner_id, brand=v.brand, model=v.model, year=v.year, fuel=v.fuel,
            transmission=v.transmission, mileage_km=v.mileage_km, price=v.price, commune=v.commune,
            quartier=v.quartier, origin=v.origin, color=v.color, description=v.description, vin=v.vin,
            video_url=v.video_url, latitude=v.latitude, longitude=v.longitude,
            photos=list(v.photos or []), status=v.status,
            review_note=v.review_note if manages else None,
            reviewed_at=v.reviewed_at, published_at=v.published_at, is_featured=bool(v.is_featured),
            inspection_score=v.inspection_score, inspected_by=v.inspected_by, inspected_at=v.inspected_at,
            vin_verified=bool(v.vin_verified), customs_verified=bool(v.customs_verified),
            is_inspected=v.inspection_score is not None, is_favorite=v.id in favorites,
            created_time=v.created_time,
            owner=schema.VehicleOwner(
                id=v.owner_id, full_name=display_name(v.owner, 'Collaborateur AutomaCI'),
                business_name=profile.business_name if profile else None,
                whatsapp=(profile.whatsapp if profile and profile.whatsapp else owner_phone),
                kyc_status=profile.kyc_status if profile else None,
            ),
            documents=[document_detail(d) for d in v.documents] if with_documents else None,
            missing=missing_documents(v) if with_documents else None,
        ))
    return result


async def _detail(db, vehicle: Vehicle, viewer) -> schema.GetVehicleDetail:
    return (await build_details(db, [vehicle], viewer))[0]


async def get_owned(db, pk: int, user, *, write: bool = True) -> Vehicle:
    """Véhicule de l'appelant. Toute écriture est réservée au propriétaire : l'administration
    ne peut que lire (``write=False``), jamais agir à la place d'un collaborateur."""
    vehicle = await vehicle_dao.get(db, pk)
    if vehicle is None:
        raise errors.NotFoundError(msg='Véhicule introuvable.')
    if vehicle.owner_id != user.id and not (is_admin(user) and not write):
        raise errors.ForbiddenError(msg='Ce véhicule ne vous appartient pas.')
    return vehicle


def _reset_inspection(vehicle: Vehicle) -> None:
    """Périme le badge : l'inspection reste en base comme preuve, mais ne décrit plus ce véhicule."""
    vehicle.inspection_score = None
    vehicle.inspected_by = None
    vehicle.inspected_at = None
    vehicle.vin_verified = False
    vehicle.customs_verified = False


def _require_editable(vehicle: Vehicle) -> None:
    if vehicle.status not in EDITABLE:
        raise errors.ForbiddenError(
            msg="Ce véhicule est en contrôle ou publié : il n'est modifiable qu'en brouillon ou après un rejet.")


async def public_inspection(db, vehicle: Vehicle) -> schema.PublicInspectionSummary | None:
    # Le badge porté par le véhicule fait foi : remis à zéro (identité modifiée après
    # l'inspection), l'ancienne inspection n'est plus servie au public.
    if vehicle.inspection_score is None or vehicle.inspected_at is None:
        return None
    inspection = await inspection_dao.latest_certified(db, vehicle.id)
    if inspection is None or inspection.score is None or inspection.certified_at is None:
        return None
    if inspection.certified_at < vehicle.inspected_at:
        return None
    return schema.PublicInspectionSummary(
        id=inspection.id, score=inspection.score,
        garage=inspection.garage.name if inspection.garage else None,
        date=inspection.certified_at, vin_verified=bool(inspection.vin_verified),
        customs_verified=bool(inspection.customs_verified), report_sha256=inspection.report_sha256,
        sections=[schema.SectionScore(**s) for s in inspection_grid.section_scores(inspection.grid or {})],
    )


async def _send_alerts(messages: list[tuple[str, str]]) -> None:
    for phone, text in messages:
        try:
            await send_whatsapp_text(phone, text)
        except Exception as exc:  # noqa: BLE001 - au mieux : un échec d'envoi ne bloque rien
            log.warning(f'alerte WhatsApp non envoyée à {phone}: {getattr(exc, "msg", exc)}')


async def notify_alerts(vehicle_id: int, inspected_only: bool | None = None) -> None:
    """Prévient par WhatsApp les alertes d'arrivage satisfaites, sans jamais lever d'erreur.

    ``inspected_only=True`` ne vise que les alertes « inspectés seulement » (appel à la
    certification d'une inspection, pour ne pas renvoyer celles déjà servies à la publication).
    """
    try:
        messages: list[tuple[str, str]] = []
        async with async_db_session() as db:
            vehicle = await vehicle_dao.get(db, vehicle_id)
            if vehicle is None or vehicle.status != VehicleStatus.PUBLIE.value:
                return
            seen: set[str] = set()
            for alert in await alert_dao.matching(db, vehicle, inspected_only):
                if alert.inspected_only and vehicle.inspection_score is None:
                    continue
                phone = getattr(alert.user, 'phone', None)
                if not phone or not phone.isdigit() or phone in seen:
                    continue
                seen.add(phone)
                badge = f', inspecté {vehicle.inspection_score}/100' if vehicle.inspection_score is not None else ''
                link = f' {settings.SITE_URL.rstrip("/")}/vehicules/{vehicle.id}' if settings.SITE_URL else ''
                messages.append((phone, (
                    f'{settings.BRAND_NAME} : un véhicule correspond à votre alerte. '
                    f'{vehicle.brand} {vehicle.model} {vehicle.year}, {money(vehicle.price)}, '
                    f'{vehicle.commune}{badge}.{link}'
                )))
        if messages:
            task = asyncio.get_running_loop().create_task(_send_alerts(messages))
            _background.add(task)
            task.add_done_callback(_background.discard)
    except Exception as exc:  # noqa: BLE001
        log.warning(f"alertes d'arrivage ignorées pour le véhicule {vehicle_id}: {exc}")


class VehicleService:
    # --- Catalogue public ------------------------------------------------------
    @staticmethod
    async def search(*, viewer, page: int, size: int, **filters) -> dict:
        async with async_db_session() as db:
            stmt = vehicle_dao.search(status=VehicleStatus.PUBLIE.value, **filters)
            vehicles, total = await fetch_page(db, stmt, page, size)
            return page_data(await build_details(db, vehicles, viewer), total, page, size)

    @staticmethod
    async def brands() -> list[schema.BrandCount]:
        async with async_db_session() as db:
            return [schema.BrandCount(brand=brand, count=count) for brand, count in await vehicle_dao.brands(db)]

    @staticmethod
    async def cote(*, brand: str, model: str, year: int) -> schema.CoteDetail:
        async with async_db_session() as db:
            prices = sorted(
                await vehicle_dao.published_prices(db, brand, model, year)
                + await sale_dao.concluded_prices(db, brand, model, year)
            )
        if len(prices) < 3:
            return schema.CoteDetail(count=len(prices))
        return schema.CoteDetail(
            count=len(prices), low=prices[0], median=int(statistics.median(prices)), high=prices[-1]
        )

    @staticmethod
    async def get_vehicle(*, pk: int, viewer) -> schema.GetVehicleDetail:
        async with async_db_session() as db:
            vehicle = await vehicle_dao.get(db, pk)
            visible = vehicle is not None and (
                vehicle.status in PUBLIC
                or (viewer is not None and (is_admin(viewer) or viewer.id == vehicle.owner_id))
            )
            # 404 dans tous les autres cas : ne pas révéler qu'un véhicule non publié existe.
            if not visible:
                raise errors.NotFoundError(msg='Véhicule introuvable.')
            detail = await _detail(db, vehicle, viewer)
            detail.inspection = await public_inspection(db, vehicle)
            return detail

    # --- Favoris ---------------------------------------------------------------
    @staticmethod
    async def favorites(*, user) -> list[schema.GetVehicleDetail]:
        async with async_db_session() as db:
            vehicles = list((await db.execute(vehicle_dao.favorites_of(user.id).limit(200))).scalars().all())
            return await build_details(db, vehicles, user)

    @staticmethod
    async def set_favorite(*, pk: int, user, obj: schema.FavoriteParam) -> dict:
        async with async_db_session.begin() as db:
            existing = await favorite_dao.get(db, user.id, pk)
            if not obj.favorite:
                if existing:
                    await db.delete(existing)
                return {'is_favorite': False}
            vehicle = await vehicle_dao.get(db, pk)
            if vehicle is None or vehicle.status not in PUBLIC:
                raise errors.NotFoundError(msg='Véhicule introuvable.')
            if existing is None:
                db.add(VehicleFavorite(user_id=user.id, vehicle_id=pk))
            return {'is_favorite': True}

    # --- Alertes d'arrivage ----------------------------------------------------
    @staticmethod
    def _alert_detail(alert: SearchAlert) -> schema.GetAlertDetail:
        return schema.GetAlertDetail(
            id=alert.id, brand=alert.brand, model=alert.model, max_price=alert.max_price,
            commune=alert.commune, inspected_only=bool(alert.inspected_only),
            is_active=bool(alert.is_active), created_time=alert.created_time,
        )

    @staticmethod
    async def list_alerts(*, user) -> list[schema.GetAlertDetail]:
        async with async_db_session() as db:
            return [VehicleService._alert_detail(a) for a in await alert_dao.for_user(db, user.id)]

    @staticmethod
    async def create_alert(*, user, obj: schema.CreateAlertParam) -> schema.GetAlertDetail:
        async with async_db_session.begin() as db:
            if await alert_dao.count_for_user(db, user.id) >= MAX_ALERTS:
                raise errors.ForbiddenError(msg=f'{MAX_ALERTS} alertes maximum. Supprimez-en une pour en créer une autre.')
            alert = SearchAlert(
                user_id=user.id, brand=(obj.brand or '').strip() or None, model=(obj.model or '').strip() or None,
                max_price=obj.max_price, commune=(obj.commune or '').strip() or None,
                inspected_only=obj.inspected_only,
            )
            db.add(alert)
            await db.flush()
            await db.refresh(alert)
            return VehicleService._alert_detail(alert)

    @staticmethod
    async def delete_alert(*, pk: int, user) -> None:
        async with async_db_session.begin() as db:
            alert = await alert_dao.get(db, pk)
            if alert is None or alert.user_id != user.id:
                raise errors.NotFoundError(msg='Alerte introuvable.')
            await db.delete(alert)

    # --- Espace collaborateur --------------------------------------------------
    @staticmethod
    async def my_vehicles(*, user, status: str | None) -> list[schema.GetVehicleDetail]:
        async with async_db_session() as db:
            stmt = vehicle_dao.search(status=status, owner_id=user.id).limit(200)
            vehicles = list((await db.execute(stmt)).scalars().all())
            return await build_details(db, vehicles, user)

    @staticmethod
    async def create_vehicle(*, user, obj: schema.CreateVehicleParam) -> schema.GetVehicleDetail:
        _check_year(obj.year)
        if not has_role(user, RoleEnum.COLLABORATOR):
            raise errors.ForbiddenError(msg='Seul un collaborateur peut ajouter un véhicule.')
        async with async_db_session.begin() as db:
            await _check_vin_free(db, obj.vin, None)
            vehicle = Vehicle(
                owner_id=user.id, brand=obj.brand.strip(), model=obj.model.strip(), year=obj.year,
                fuel=obj.fuel, transmission=obj.transmission, mileage_km=obj.mileage_km, price=obj.price,
                commune=obj.commune.strip(), origin=obj.origin,
                quartier=(obj.quartier or '').strip() or None, color=(obj.color or '').strip() or None,
                description=obj.description, vin=obj.vin, video_url=obj.video_url,
                latitude=obj.latitude, longitude=obj.longitude,
                status=VehicleStatus.BROUILLON.value,
            )
            db.add(vehicle)
            await db.flush()
            await db.refresh(vehicle)
            return await _detail(db, vehicle, user)

    @staticmethod
    async def update_vehicle(*, pk: int, user, obj: schema.UpdateVehicleParam) -> schema.GetVehicleDetail:
        if obj.year is not None:
            _check_year(obj.year)
        async with async_db_session.begin() as db:
            vehicle = await get_owned(db, pk, user)
            _require_editable(vehicle)
            changes = obj.model_dump(exclude_unset=True)
            if changes.get('vin'):
                await _check_vin_free(db, changes['vin'], vehicle.id)
            identity_before = tuple(getattr(vehicle, f) for f in _IDENTITY_FIELDS)
            for field, value in changes.items():
                value = _clean(field, value)
                # Un champ obligatoire envoyé à null est ignoré plutôt que d'effacer la valeur.
                if value is None and field in _REQUIRED_FIELDS:
                    continue
                setattr(vehicle, field, value)
            # Règle d'or 1 : un score ne vaut que pour le véhicule que le garage a vu.
            if identity_before != tuple(getattr(vehicle, f) for f in _IDENTITY_FIELDS):
                _reset_inspection(vehicle)
            await db.flush()
            await db.refresh(vehicle)
            return await _detail(db, vehicle, user)

    @staticmethod
    async def add_photo(*, pk: int, user, file) -> schema.GetVehicleDetail:
        content, ext = await storage_service.read_upload(
            file, storage_service.PHOTO_TYPES, 'un JPG, un PNG ou un WEBP')
        async with async_db_session.begin() as db:
            vehicle = await get_owned(db, pk, user)
            _require_editable(vehicle)
            if len(vehicle.photos or []) >= MAX_PHOTOS:
                raise errors.ForbiddenError(msg=f'{MAX_PHOTOS} photos maximum par véhicule.')
            key = await storage_service.store_public('vehicle', pk, content, ext)
            vehicle.photos = [*(vehicle.photos or []), key]  # nouvelle liste : SQLAlchemy voit le changement
            await db.flush()
            await db.refresh(vehicle)
            return await _detail(db, vehicle, user)

    @staticmethod
    async def remove_photo(*, pk: int, user, key: str) -> schema.GetVehicleDetail:
        async with async_db_session.begin() as db:
            vehicle = await get_owned(db, pk, user)
            _require_editable(vehicle)
            photos = list(vehicle.photos or [])
            if key not in photos:
                raise errors.NotFoundError(msg='Photo introuvable.')
            photos.remove(key)
            vehicle.photos = photos
            await db.flush()
            await db.refresh(vehicle)
            detail = await _detail(db, vehicle, user)
        await storage_service.delete_public(key)
        return detail

    @staticmethod
    async def list_documents(*, pk: int, user) -> schema.VehicleDocumentsDetail:
        async with async_db_session() as db:
            vehicle = await get_owned(db, pk, user, write=False)
            return schema.VehicleDocumentsDetail(
                documents=[document_detail(d) for d in vehicle.documents], missing=missing_documents(vehicle)
            )

    @staticmethod
    async def add_document(
        *, pk: int, user, kind: str, file, latitude: float | None, longitude: float | None
    ) -> schema.GetVehicleDocumentDetail:
        content, ext = await storage_service.read_upload(
            file, storage_service.PIECE_TYPES, 'un PDF, un JPG, un PNG ou un WEBP', settings.DOCUMENT_MAX_BYTES)
        async with async_db_session.begin() as db:
            vehicle = await get_owned(db, pk, user)
            _require_editable(vehicle)
            key = await storage_service.store_private('vehicle_doc', pk, content, ext)
            # Le nom d'origine n'est qu'un libellé : il ne sert jamais de chemin.
            name = (getattr(file, 'filename', None) or 'document').replace('\\', '/').split('/')[-1][:255]
            doc = VehicleDocument(
                vehicle_id=vehicle.id, kind=kind, storage_key=key, sha256=storage_service.sha256_hex(content),
                uploaded_at=datetime.now(UTC), uploaded_by_id=user.id,
                latitude=latitude, longitude=longitude, original_name=name,
            )
            db.add(doc)
            await db.flush()
            await db.refresh(doc)
            return document_detail(doc)

    @staticmethod
    async def submit(*, pk: int, user) -> schema.GetVehicleDetail:
        async with async_db_session.begin() as db:
            vehicle = await get_owned(db, pk, user)
            if vehicle.status not in EDITABLE:
                raise errors.ForbiddenError(msg='Ce véhicule a déjà été soumis.')
            if len(vehicle.photos or []) < MIN_PHOTOS:
                raise errors.ForbiddenError(msg=f'Ajoutez au moins {MIN_PHOTOS} photos avant de soumettre.')
            missing = missing_documents(vehicle)
            if missing:
                raise errors.ForbiddenError(
                    msg='Pièces manquantes : ' + ', '.join(m.replace('_', ' ') for m in missing) + '.',
                    data={'missing': missing},
                )
            vehicle.status = VehicleStatus.SOUMIS.value
            await db.flush()
            await db.refresh(vehicle)
            return await _detail(db, vehicle, user)

    # --- Back-office -----------------------------------------------------------
    @staticmethod
    async def admin_list(*, admin, status: str | None, page: int, size: int) -> dict:
        async with async_db_session() as db:
            stmt = vehicle_dao.search(status=status)
            vehicles, total = await fetch_page(db, stmt, page, size)
            return page_data(await build_details(db, vehicles, admin, with_documents=True), total, page, size)

    @staticmethod
    async def admin_document(*, pk: int, doc_id: int) -> tuple[bytes, str]:
        async with async_db_session() as db:
            doc = await vehicle_document_dao.get(db, doc_id)
            if doc is None or doc.vehicle_id != pk:
                raise errors.NotFoundError(msg='Pièce introuvable.')
            key = doc.storage_key
        return await load_private_file(key)

    @staticmethod
    async def admin_review(*, pk: int, admin, obj: schema.ReviewVehicleParam) -> schema.GetVehicleDetail:
        decision = obj.decision
        note = (obj.note or '').strip() or None
        allowed_from = {
            VehicleStatus.COMPLET.value: (VehicleStatus.SOUMIS.value,),
            VehicleStatus.PUBLIE.value: (VehicleStatus.COMPLET.value,),
            VehicleStatus.REJETE.value: (
                VehicleStatus.SOUMIS.value, VehicleStatus.COMPLET.value, VehicleStatus.PUBLIE.value),
        }
        if decision not in allowed_from:
            raise errors.RequestError(msg='Décision attendue : complet, publie ou rejete.')
        if decision == VehicleStatus.REJETE.value and not note:
            raise errors.ForbiddenError(msg='Un rejet doit être motivé par écrit.')
        async with async_db_session.begin() as db:
            vehicle = await vehicle_dao.get(db, pk)
            if vehicle is None:
                raise errors.NotFoundError(msg='Véhicule introuvable.')
            if vehicle.status not in allowed_from[decision]:
                raise errors.ForbiddenError(msg={
                    VehicleStatus.COMPLET.value: 'Seul un véhicule en contrôle peut être déclaré complet.',
                    VehicleStatus.PUBLIE.value: "Le dossier doit d'abord être déclaré complet.",
                    VehicleStatus.REJETE.value: 'Ce véhicule ne peut pas être rejeté dans son état actuel.',
                }[decision])
            now = timezone.now()
            vehicle.status = decision
            vehicle.review_note = note
            vehicle.reviewed_by_id = admin.id
            vehicle.reviewed_at = now
            if decision == VehicleStatus.PUBLIE.value:
                vehicle.published_at = now
            await db.flush()
            await db.refresh(vehicle)
            detail = (await build_details(db, [vehicle], admin, with_documents=True))[0]
        if decision == VehicleStatus.PUBLIE.value:
            await notify_alerts(pk)
        return detail

    @staticmethod
    async def admin_featured(*, pk: int, admin, obj: schema.FeaturedParam) -> schema.GetVehicleDetail:
        async with async_db_session.begin() as db:
            vehicle = await vehicle_dao.get(db, pk)
            if vehicle is None:
                raise errors.NotFoundError(msg='Véhicule introuvable.')
            vehicle.is_featured = obj.is_featured
            await db.flush()
            await db.refresh(vehicle)
            return (await build_details(db, [vehicle], admin, with_documents=True))[0]


vehicle_service: VehicleService = VehicleService()
