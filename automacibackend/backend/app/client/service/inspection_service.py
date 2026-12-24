"""Inspections Automa Check.

Règles tenues ici :
- le score, le badge et le rapport ne viennent QUE du garage affecté : l'administration
  confirme le paiement, affecte ou annule, mais ne touche ni à la grille ni au score ;
- la certification exige une grille sans point « non vérifié » et un rapport déposé ;
- après ``certifiee`` plus rien n'est modifiable ;
- le rapport PDF est privé, archivé avec son SHA-256.
"""
import math

from backend.app.client.schema import inspection as schema
from backend.app.client.schema.vehicle import SectionScore
from backend.app.client.service import inspection_grid, storage_service
from backend.app.client.service.domain_common import contact, load_private_file, page_data, vehicle_summary
from backend.app.client.service.garage_service import garage_of
from backend.app.client.service.vehicle_service import notify_alerts
from backend.common.enums import InspectionStatus, VehicleStatus
from backend.common.exception import errors
from backend.common.security.permissions import is_admin
from backend.core.conf import settings
from backend.crud.crud_garage import garage_dao
from backend.crud.crud_inspection import inspection_dao
from backend.crud.crud_sale import sale_dao
from backend.crud.crud_vehicle import vehicle_dao, vehicle_document_dao
from backend.crud.paging import fetch_page
from backend.database.db_postgres import async_db_session
from backend.models.garage import Garage
from backend.models.inspection import Inspection
from backend.models.vehicle import Vehicle
from backend.utils.timezone import timezone

S = InspectionStatus
_BEFORE_WORK = (S.COMMANDEE.value, S.PAYEE.value, S.ASSIGNEE.value)
_WITH_REPORT = (S.RAPPORT_DEPOSE.value, S.CERTIFIEE.value)
# Statuts où le garage affecté peut ouvrir les pièces privées du véhicule.
_GARAGE_READS_DOCUMENTS = (S.ASSIGNEE.value, S.EN_COURS.value, S.RAPPORT_DEPOSE.value)
_TIMELINE_LABELS = (
    ('collecte', 'Collecte des pièces'),
    ('preuves', 'Preuves archivées'),
    ('paiement', 'Paiement confirmé'),
    ('garage', 'Au garage'),
    ('rapport', 'Rapport certifié'),
    ('cession', 'Acte de cession'),
)


def _distance_km(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    p1, p2 = math.radians(lat1), math.radians(lat2)
    a = (
        math.sin((p2 - p1) / 2) ** 2
        + math.cos(p1) * math.cos(p2) * math.sin(math.radians(lon2 - lon1) / 2) ** 2
    )
    return 2 * 6371 * math.asin(math.sqrt(a))


async def nearest_garage(db, vehicle: Vehicle) -> Garage | None:
    """Garage actif le plus proche du véhicule, sinon de la même commune, sinon le premier actif."""
    garages = await garage_dao.get_all(db, active_only=True)
    if not garages:
        return None
    if vehicle.latitude is not None and vehicle.longitude is not None:
        located = [g for g in garages if g.latitude is not None and g.longitude is not None]
        if located:
            return min(located, key=lambda g: _distance_km(
                vehicle.latitude, vehicle.longitude, g.latitude, g.longitude))
    commune = (vehicle.commune or '').strip().lower()
    for garage in garages:
        if (garage.commune or '').strip().lower() == commune:
            return garage
    return garages[0]


async def _access(db, inspection: Inspection, user) -> str:
    """Qualité de l'appelant sur cette inspection ; 404 s'il n'en est pas un acteur."""
    if is_admin(user):
        return 'admin'
    if inspection.garage_id is not None:
        garage = await garage_dao.get_by_user(db, user.id)
        if garage is not None and garage.id == inspection.garage_id:
            return 'garage'
    if inspection.buyer_id == user.id:
        return 'buyer'
    if inspection.vehicle.owner_id == user.id:
        return 'owner'
    raise errors.NotFoundError(msg='Inspection introuvable.')


async def _timeline(db, inspection: Inspection) -> list[schema.TimelineStep]:
    vehicle = inspection.vehicle
    documents = list(vehicle.documents or [])
    sale = await sale_dao.get_concluded_for_vehicle(db, vehicle.id)
    complete = vehicle.status in (
        VehicleStatus.COMPLET.value, VehicleStatus.PUBLIE.value, VehicleStatus.VENDU.value)
    steps = {
        'collecte': (bool(documents), max((d.uploaded_at for d in documents), default=None)),
        'preuves': (complete, vehicle.published_at or vehicle.reviewed_at if complete else None),
        'paiement': (inspection.paid_at is not None, inspection.paid_at),
        'garage': (inspection.started_at is not None, inspection.started_at),
        'rapport': (inspection.certified_at is not None, inspection.certified_at),
        'cession': (sale is not None, sale.concluded_at if sale else None),
    }
    return [
        schema.TimelineStep(key=key, label=label, done=steps[key][0], at=steps[key][1])
        for key, label in _TIMELINE_LABELS
    ]


def _detail(
    inspection: Inspection, access: str, *,
    timeline: list[schema.TimelineStep] | None = None, with_documents: bool = False,
) -> schema.GetInspectionDetail:
    certified = inspection.status == S.CERTIFIEE.value
    # Le travail en cours du garage n'est montré qu'au garage et à l'administration.
    full = certified or access in ('admin', 'garage')
    grid = dict(inspection.grid or {})
    garage = inspection.garage
    # Rapport : garage et administration dès le dépôt ; acheteur et propriétaire à la certification.
    report_visible = bool(inspection.report_key) and (
        certified or (access in ('admin', 'garage') and inspection.status in _WITH_REPORT))
    return schema.GetInspectionDetail(
        id=inspection.id, vehicle_id=inspection.vehicle_id, vehicle=vehicle_summary(inspection.vehicle),
        buyer_id=inspection.buyer_id,
        buyer=contact(inspection.buyer) if access in ('admin', 'garage') else None,
        garage=schema.InspectionGarage(
            id=garage.id, name=garage.name, commune=garage.commune, address=garage.address, phone=garage.phone
        ) if garage else None,
        price=inspection.price, status=inspection.status,
        payment_reference=inspection.payment_reference if access in ('admin', 'buyer') else None,
        paid_at=inspection.paid_at, assigned_at=inspection.assigned_at, started_at=inspection.started_at,
        report_at=inspection.report_at, certified_at=inspection.certified_at,
        grid=grid if full else None,
        score=inspection.score if certified else None,
        sections=[SectionScore(**s) for s in inspection_grid.section_scores(grid)] if certified else None,
        obd_codes=list(inspection.obd_codes or []) if full else [],
        real_mileage_km=inspection.real_mileage_km if full else None,
        vin_verified=bool(inspection.vin_verified) if full else False,
        customs_verified=bool(inspection.customs_verified) if full else False,
        summary=inspection.summary if full else None,
        has_report=report_visible,
        report_sha256=inspection.report_sha256 if report_visible else None,
        created_time=inspection.created_time,
        timeline=timeline,
        documents=([
            schema.MissionDocument(id=d.id, kind=d.kind) for d in (inspection.vehicle.documents or [])
        ] if inspection.status in _GARAGE_READS_DOCUMENTS else []) if with_documents else None,
    )


async def _mission(db, pk: int, user, *, write: bool = False) -> Inspection:
    """Inspection affectée au garage du compte connecté.

    Écrire (démarrer, grille, rapport, signer) est réservé au compte du garage : un
    administrateur n'y a jamais droit, même si son compte est rattaché à un garage.
    """
    if write and is_admin(user):
        raise errors.ForbiddenError(msg="Seul le garage affecté peut réaliser et signer l'inspection.")
    garage = await garage_of(db, user)
    inspection = await inspection_dao.get(db, pk)
    if inspection is None or inspection.garage_id != garage.id:
        raise errors.NotFoundError(msg='Mission introuvable.')
    return inspection


class InspectionService:
    @staticmethod
    def grid_template() -> list[dict]:
        return inspection_grid.grid_template()

    # --- Acheteur --------------------------------------------------------------
    @staticmethod
    async def order(*, user, obj: schema.CreateInspectionParam) -> schema.GetInspectionDetail:
        async with async_db_session.begin() as db:
            vehicle = await vehicle_dao.get(db, obj.vehicle_id)
            if vehicle is None or vehicle.status != VehicleStatus.PUBLIE.value:
                raise errors.NotFoundError(msg="Ce véhicule n'est pas disponible.")
            if await inspection_dao.has_active(db, vehicle.id, user.id):
                raise errors.ForbiddenError(msg='Vous avez déjà une inspection en cours pour ce véhicule.')
            inspection = Inspection(
                vehicle_id=vehicle.id, buyer_id=user.id, price=settings.INSPECTION_PRICE,
                status=S.COMMANDEE.value,
            )
            db.add(inspection)
            await db.flush()
            await db.refresh(inspection)
            return _detail(inspection, 'buyer')

    @staticmethod
    async def mine(*, user) -> list[schema.GetInspectionDetail]:
        async with async_db_session() as db:
            rows = (await db.execute(inspection_dao.for_buyer(user.id).limit(200))).scalars().all()
            return [_detail(i, 'buyer') for i in rows]

    @staticmethod
    async def get(*, pk: int, user) -> schema.GetInspectionDetail:
        async with async_db_session() as db:
            inspection = await inspection_dao.get(db, pk)
            if inspection is None:
                raise errors.NotFoundError(msg='Inspection introuvable.')
            access = await _access(db, inspection, user)
            return _detail(
                inspection, access, timeline=await _timeline(db, inspection), with_documents=access == 'garage'
            )

    @staticmethod
    async def cancel_by_buyer(*, pk: int, user) -> schema.GetInspectionDetail:
        async with async_db_session.begin() as db:
            inspection = await inspection_dao.get(db, pk)
            if inspection is None or inspection.buyer_id != user.id:
                raise errors.NotFoundError(msg='Inspection introuvable.')
            if inspection.status != S.COMMANDEE.value:
                raise errors.ForbiddenError(
                    msg="Le paiement est déjà confirmé : contactez AutomaCI pour annuler cette inspection.")
            inspection.status = S.ANNULEE.value
            await db.flush()
            return _detail(inspection, 'buyer')

    @staticmethod
    async def report(*, pk: int, user) -> tuple[bytes, str]:
        async with async_db_session() as db:
            inspection = await inspection_dao.get(db, pk)
            if inspection is None:
                raise errors.NotFoundError(msg='Inspection introuvable.')
            access = await _access(db, inspection, user)
            if inspection.status not in _WITH_REPORT or not inspection.report_key:
                raise errors.NotFoundError(msg="Le rapport n'est pas encore déposé.")
            if access in ('buyer', 'owner') and inspection.status != S.CERTIFIEE.value:
                raise errors.NotFoundError(msg="Le rapport sera disponible une fois l'inspection certifiée.")
            key = inspection.report_key
        return await load_private_file(key)

    # --- Garage ----------------------------------------------------------------
    @staticmethod
    async def missions(*, user, status: str | None) -> list[schema.GetInspectionDetail]:
        async with async_db_session() as db:
            garage = await garage_of(db, user)
            rows = (await db.execute(inspection_dao.for_garage(garage.id, status).limit(200))).scalars().all()
            return [_detail(i, 'garage', with_documents=True) for i in rows]

    @staticmethod
    async def mission_document(*, pk: int, doc_id: int, user) -> tuple[bytes, str]:
        async with async_db_session() as db:
            inspection = await _mission(db, pk, user)
            if inspection.status not in _GARAGE_READS_DOCUMENTS:
                raise errors.ForbiddenError(
                    msg="Les pièces du véhicule ne sont consultables que pendant la mission.")
            doc = await vehicle_document_dao.get(db, doc_id)
            if doc is None or doc.vehicle_id != inspection.vehicle_id:
                raise errors.NotFoundError(msg='Pièce introuvable.')
            key = doc.storage_key
        return await load_private_file(key)

    @staticmethod
    async def start(*, pk: int, user) -> schema.GetInspectionDetail:
        async with async_db_session.begin() as db:
            inspection = await _mission(db, pk, user, write=True)
            if inspection.status != S.ASSIGNEE.value:
                raise errors.ForbiddenError(msg='Cette mission ne peut pas être démarrée dans son état actuel.')
            inspection.status = S.EN_COURS.value
            inspection.started_at = timezone.now()
            await db.flush()
            return _detail(inspection, 'garage', with_documents=True)

    @staticmethod
    async def save_grid(*, pk: int, user, obj: schema.SaveGridParam) -> schema.GetInspectionDetail:
        grid = {
            code: ({'result': point.result, 'note': point.note.strip()} if point.note and point.note.strip()
                   else {'result': point.result})
            for code, point in obj.grid.items()
        }
        unknown = inspection_grid.unknown_codes(grid)
        if unknown:
            raise errors.RequestError(msg='Points inconnus de la grille : ' + ', '.join(unknown[:5]) + '.')
        async with async_db_session.begin() as db:
            inspection = await _mission(db, pk, user, write=True)
            if inspection.status not in (S.EN_COURS.value, S.RAPPORT_DEPOSE.value):
                raise errors.ForbiddenError(
                    msg="La grille ne se saisit qu'une fois la mission démarrée et avant la certification.")
            # Enregistrable en plusieurs fois : les points envoyés complètent ou remplacent les précédents.
            inspection.grid = {**(inspection.grid or {}), **grid}
            inspection.obd_codes = [c.strip().upper()[:20] for c in obj.obd_codes if c and c.strip()]
            inspection.real_mileage_km = obj.real_mileage_km
            inspection.vin_verified = obj.vin_verified
            inspection.customs_verified = obj.customs_verified
            inspection.summary = (obj.summary or '').strip() or None
            await db.flush()
            return _detail(inspection, 'garage', with_documents=True)

    @staticmethod
    async def upload_report(*, pk: int, user, file) -> schema.GetInspectionDetail:
        content, ext = await storage_service.read_upload(
            file, storage_service.PDF_ONLY, 'le rapport au format PDF', settings.DOCUMENT_MAX_BYTES)
        async with async_db_session.begin() as db:
            inspection = await _mission(db, pk, user, write=True)
            if inspection.status not in (S.EN_COURS.value, S.RAPPORT_DEPOSE.value):
                raise errors.ForbiddenError(
                    msg="Le rapport se dépose une fois la mission démarrée et avant la certification.")
            # Un nouveau dépôt est une nouvelle pièce : l'ancienne reste dans les archives.
            inspection.report_key = await storage_service.store_private('inspection_report', pk, content, ext)
            inspection.report_sha256 = storage_service.sha256_hex(content)
            inspection.report_at = timezone.now()
            inspection.status = S.RAPPORT_DEPOSE.value
            await db.flush()
            return _detail(inspection, 'garage', with_documents=True)

    @staticmethod
    async def certify(*, pk: int, user) -> schema.GetInspectionDetail:
        async with async_db_session.begin() as db:
            inspection = await _mission(db, pk, user, write=True)
            if inspection.status != S.RAPPORT_DEPOSE.value or not inspection.report_key:
                raise errors.ForbiddenError(msg='Déposez le rapport PDF avant de signer.')
            grid = dict(inspection.grid or {})
            unverified = inspection_grid.unverified_codes(grid)
            if unverified:
                raise errors.ForbiddenError(
                    msg=f'{len(unverified)} point(s) de la grille restent à vérifier avant de signer.',
                    data={'unverified': unverified},
                )
            now = timezone.now()
            inspection.score = inspection_grid.compute_score(grid)
            inspection.status = S.CERTIFIEE.value
            inspection.certified_at = now
            # Report sur le véhicule : c'est ce que le catalogue affiche (badge, score).
            vehicle = inspection.vehicle
            vehicle.inspection_score = inspection.score
            vehicle.inspected_by = inspection.garage.name if inspection.garage else None
            vehicle.inspected_at = now
            vehicle.vin_verified = bool(inspection.vin_verified)
            vehicle.customs_verified = bool(inspection.customs_verified)
            vehicle_id = vehicle.id
            await db.flush()
            detail = _detail(inspection, 'garage', with_documents=True)
        await notify_alerts(vehicle_id, inspected_only=True)
        return detail

    # --- Back-office -----------------------------------------------------------
    @staticmethod
    async def admin_list(*, status: str | None, page: int, size: int) -> dict:
        async with async_db_session() as db:
            rows, total = await fetch_page(db, inspection_dao.get_list(status), page, size)
            return page_data([_detail(i, 'admin') for i in rows], total, page, size)

    @staticmethod
    async def admin_confirm_payment(*, pk: int, obj: schema.PaymentParam) -> schema.GetInspectionDetail:
        async with async_db_session.begin() as db:
            inspection = await inspection_dao.get(db, pk)
            if inspection is None:
                raise errors.NotFoundError(msg='Inspection introuvable.')
            if inspection.status != S.COMMANDEE.value:
                raise errors.ForbiddenError(msg='Le paiement de cette inspection est déjà traité.')
            now = timezone.now()
            inspection.payment_reference = obj.payment_reference.strip()
            inspection.paid_at = now
            inspection.status = S.PAYEE.value
            garage = await nearest_garage(db, inspection.vehicle)
            if garage is not None:
                inspection.garage_id = garage.id
                inspection.assigned_at = now
                inspection.status = S.ASSIGNEE.value
            await db.flush()
            await db.refresh(inspection)
            return _detail(inspection, 'admin')

    @staticmethod
    async def admin_assign(*, pk: int, obj: schema.AssignGarageParam) -> schema.GetInspectionDetail:
        async with async_db_session.begin() as db:
            inspection = await inspection_dao.get(db, pk)
            if inspection is None:
                raise errors.NotFoundError(msg='Inspection introuvable.')
            if inspection.status not in (S.PAYEE.value, S.ASSIGNEE.value):
                raise errors.ForbiddenError(
                    msg="Un garage s'affecte après la confirmation du paiement et avant le début de l'inspection.")
            garage = await garage_dao.get(db, obj.garage_id)
            if garage is None or not garage.is_active:
                raise errors.NotFoundError(msg='Garage introuvable ou inactif.')
            inspection.garage_id = garage.id
            inspection.assigned_at = timezone.now()
            inspection.status = S.ASSIGNEE.value
            await db.flush()
            await db.refresh(inspection)
            return _detail(inspection, 'admin')

    @staticmethod
    async def admin_cancel(*, pk: int) -> schema.GetInspectionDetail:
        async with async_db_session.begin() as db:
            inspection = await inspection_dao.get(db, pk)
            if inspection is None:
                raise errors.NotFoundError(msg='Inspection introuvable.')
            if inspection.status not in _BEFORE_WORK:
                raise errors.ForbiddenError(msg="L'inspection a commencé : elle ne peut plus être annulée.")
            inspection.status = S.ANNULEE.value
            await db.flush()
            return _detail(inspection, 'admin')


inspection_service: InspectionService = InspectionService()
