"""Dossiers de cession.

Non-custodial : AutomaCI n'encaisse jamais le prix de vente. Une vente n'enregistre que
le mode de paiement DÉCLARÉ ; au-delà du seuil, le compte séquestre est obligatoire.
À la conclusion, l'acte de cession PDF est généré, archivé en privé avec son SHA-256,
et le véhicule passe à ``vendu``.
"""
from backend.app.client.schema import sale as schema
from backend.app.client.service import pdf_service, storage_service
from backend.app.client.service.domain_common import (
    contact,
    display_name,
    load_private_file,
    money,
    page_data,
    vehicle_summary,
)
from backend.common.enums import CommissionStatus, PaymentMethod, SaleStatus, VehicleStatus
from backend.common.exception import errors
from backend.common.security.permissions import is_admin
from backend.core.conf import settings
from backend.crud.crud_collaborator import profile_dao
from backend.crud.crud_sale import sale_dao
from backend.crud.crud_vehicle import vehicle_dao
from backend.crud.paging import fetch_page
from backend.database.db_postgres import async_db_session
from backend.models.sale import Sale
from backend.utils.timezone import timezone

PAYMENT_LABELS = {
    PaymentMethod.VIREMENT.value: 'Virement bancaire',
    PaymentMethod.CHEQUE_BANQUE.value: 'Chèque de banque certifié',
    PaymentMethod.SEQUESTRE.value: 'Compte séquestre',
}
_FUEL_LABELS = {'essence': 'Essence', 'diesel': 'Diesel', 'hybride': 'Hybride', 'electrique': 'Électrique'}
_GEARBOX_LABELS = {'automatique': 'Automatique', 'manuelle': 'Manuelle'}


def commission_for(agreed_price: int, rate_percent: float) -> int:
    """Commission en FCFA entiers."""
    return int(agreed_price * rate_percent / 100 + 0.5)


def check_escrow(agreed_price: int, payment_method: str) -> None:
    if agreed_price > settings.ESCROW_THRESHOLD and payment_method != PaymentMethod.SEQUESTRE.value:
        raise errors.ForbiddenError(
            msg=f'Au-delà de {money(settings.ESCROW_THRESHOLD)}, le paiement passe obligatoirement '
            'par un compte séquestre.')


def build_deed(*, sale_id: int, vehicle, agreed_price: int, payment_method: str, buyer_full_name: str,
               buyer_id_number: str, seller_full_name: str, seller_id_number: str, concluded_at) -> bytes:
    """Acte de cession PDF : identités, véhicule, VIN, prix, mode de paiement, mention non-custodial."""
    brand = settings.BRAND_NAME
    lines = [
        f'Dossier de cession n° {sale_id}, conclu le {concluded_at.strftime("%d/%m/%Y à %H:%M")} (UTC).',
        '',
        '# Le vendeur',
        f'Nom et prénoms : {seller_full_name}',
        f"Pièce d'identité n° : {seller_id_number}",
        '',
        "# L'acheteur",
        f'Nom et prénoms : {buyer_full_name}',
        f"Pièce d'identité n° : {buyer_id_number}",
        '',
        '# Le véhicule',
        f'Marque et modèle : {vehicle.brand} {vehicle.model}',
        f'Année : {vehicle.year}',
        f'Numéro de châssis (VIN) : {vehicle.vin or "non renseigné"}',
        f'Kilométrage déclaré : {int(vehicle.mileage_km):,} km'.replace(',', ' '),
        f'Carburant : {_FUEL_LABELS.get(vehicle.fuel, vehicle.fuel)}    '
        f'Boîte : {_GEARBOX_LABELS.get(vehicle.transmission, vehicle.transmission)}',
        f'Couleur : {vehicle.color or "non renseignée"}',
        '',
        '# Le prix',
        f'Prix convenu : {money(agreed_price)}',
        f'Mode de paiement déclaré : {PAYMENT_LABELS.get(payment_method, payment_method)}',
        '',
        '# Déclarations',
        'Le vendeur déclare céder le véhicule désigné ci-dessus à l\'acheteur, qui l\'accepte, '
        'au prix convenu ci-dessus.',
        f"{brand} n'est pas partie au paiement : le prix de vente est réglé directement entre "
        f"l'acheteur et le vendeur, ou par le compte séquestre désigné. Aucun fonds ne transite par {brand}.",
        f"{brand} ne garantit pas l'état mécanique du véhicule. Seul le rapport d'un garage agréé, "
        "lorsqu'il existe, décrit cet état à la date de l'inspection.",
        '',
        '# Signatures (à la main, précédées de la mention « lu et approuvé »)',
        '',
        'Le vendeur :                                                    L\'acheteur :',
        '',
        '',
        '',
        'Fait à ____________________, le ____ / ____ / ________',
    ]
    return pdf_service.build_pdf(
        'ACTE DE CESSION DE VÉHICULE', lines, footer=f'{brand} - dossier de cession n° {sale_id}')


async def _details(db, sales: list[Sale]) -> list[schema.GetSaleDetail]:
    profiles = await profile_dao.get_map(db, list({s.collaborator_id for s in sales}))
    result = []
    for s in sales:
        profile = profiles.get(s.collaborator_id)
        phone = getattr(s.collaborator, 'phone', None)
        result.append(schema.GetSaleDetail(
            id=s.id, vehicle_id=s.vehicle_id, vehicle=vehicle_summary(s.vehicle), buyer_id=s.buyer_id,
            collaborator_id=s.collaborator_id, agreed_price=s.agreed_price, payment_method=s.payment_method,
            status=s.status, buyer_full_name=s.buyer_full_name, buyer_id_number=s.buyer_id_number,
            seller_full_name=s.seller_full_name, seller_id_number=s.seller_id_number,
            concluded_at=s.concluded_at, has_deed=bool(s.deed_key), deed_sha256=s.deed_sha256,
            commission_rate=s.commission_rate, commission_amount=s.commission_amount,
            commission_status=s.commission_status, created_time=s.created_time,
            buyer=contact(s.buyer),
            collaborator=schema.SaleCollaborator(
                id=s.collaborator_id, full_name=display_name(s.collaborator, 'Collaborateur AutomaCI'),
                business_name=profile.business_name if profile else None,
                whatsapp=(profile.whatsapp if profile and profile.whatsapp else phone),
            ),
        ))
    return result


async def _detail(db, sale: Sale) -> schema.GetSaleDetail:
    return (await _details(db, [sale]))[0]


async def _get_party(db, pk: int, user) -> Sale:
    """Vente dont l'appelant est l'acheteur, le collaborateur, ou l'administration."""
    sale = await sale_dao.get(db, pk)
    if sale is None or not (is_admin(user) or user.id in (sale.buyer_id, sale.collaborator_id)):
        raise errors.NotFoundError(msg='Dossier de cession introuvable.')
    return sale


class SaleService:
    @staticmethod
    async def create(*, user, obj: schema.CreateSaleParam) -> schema.GetSaleDetail:
        check_escrow(obj.agreed_price, obj.payment_method)
        async with async_db_session.begin() as db:
            vehicle = await vehicle_dao.get(db, obj.vehicle_id)
            if vehicle is None or vehicle.status != VehicleStatus.PUBLIE.value:
                raise errors.NotFoundError(msg="Ce véhicule n'est pas disponible.")
            if vehicle.owner_id == user.id:
                raise errors.ForbiddenError(msg='Vous ne pouvez pas acheter votre propre véhicule.')
            if await sale_dao.get_open_for_vehicle(db, vehicle.id) is not None:
                raise errors.ForbiddenError(msg='Un dossier de cession est déjà ouvert sur ce véhicule.')
            rate = float(settings.COMMISSION_RATE_PERCENT)
            sale = Sale(
                vehicle_id=vehicle.id, buyer_id=user.id, collaborator_id=vehicle.owner_id,
                agreed_price=obj.agreed_price, payment_method=obj.payment_method,
                buyer_full_name=obj.buyer_full_name.strip(), buyer_id_number=obj.buyer_id_number.strip(),
                # Taux figé à l'ouverture ; montant calculé par le serveur, jamais saisi.
                commission_rate=rate, commission_amount=commission_for(obj.agreed_price, rate),
            )
            db.add(sale)
            await db.flush()
            await db.refresh(sale)
            return await _detail(db, sale)

    @staticmethod
    async def mine(*, user) -> list[schema.GetSaleDetail]:
        async with async_db_session() as db:
            rows = list((await db.execute(sale_dao.for_buyer(user.id).limit(200))).scalars().all())
            return await _details(db, rows)

    @staticmethod
    async def for_collaborator(*, user) -> list[schema.GetSaleDetail]:
        async with async_db_session() as db:
            rows = list((await db.execute(sale_dao.for_collaborator(user.id).limit(200))).scalars().all())
            return await _details(db, rows)

    @staticmethod
    async def get(*, pk: int, user) -> schema.GetSaleDetail:
        async with async_db_session() as db:
            return await _detail(db, await _get_party(db, pk, user))

    @staticmethod
    async def cancel(*, pk: int, user) -> schema.GetSaleDetail:
        async with async_db_session.begin() as db:
            sale = await _get_party(db, pk, user)
            if user.id not in (sale.buyer_id, sale.collaborator_id):
                raise errors.ForbiddenError(msg="Seuls l'acheteur et le collaborateur peuvent annuler ce dossier.")
            if sale.status != SaleStatus.OUVERTE.value:
                raise errors.ForbiddenError(msg="Seul un dossier ouvert peut être annulé.")
            sale.status = SaleStatus.ANNULEE.value
            await db.flush()
            return await _detail(db, sale)

    @staticmethod
    async def deed(*, pk: int, user) -> tuple[bytes, str]:
        async with async_db_session() as db:
            sale = await _get_party(db, pk, user)
            if sale.status != SaleStatus.CONCLUE.value or not sale.deed_key:
                raise errors.NotFoundError(msg="L'acte de cession n'existe qu'une fois la vente conclue.")
            key = sale.deed_key
        return await load_private_file(key)

    @staticmethod
    async def conclude(*, pk: int, user, obj: schema.ConcludeSaleParam) -> schema.GetSaleDetail:
        async with async_db_session.begin() as db:
            sale = await sale_dao.get(db, pk)
            # Seul le collaborateur de la vente conclut : l'administration ne signe pas à sa place.
            if sale is None or sale.collaborator_id != user.id:
                raise errors.NotFoundError(msg='Dossier de cession introuvable.')
            if sale.status != SaleStatus.OUVERTE.value:
                raise errors.ForbiddenError(msg="Seul un dossier ouvert peut être conclu.")
            vehicle = sale.vehicle
            if vehicle.status != VehicleStatus.PUBLIE.value:
                raise errors.ForbiddenError(msg="Ce véhicule n'est plus en vente : la cession ne peut pas être conclue.")
            # Le seuil du séquestre est revérifié : il a pu changer depuis l'ouverture.
            check_escrow(sale.agreed_price, sale.payment_method)
            now = timezone.now()
            sale.seller_full_name = obj.seller_full_name.strip()
            sale.seller_id_number = obj.seller_id_number.strip()
            content = build_deed(
                sale_id=sale.id, vehicle=vehicle, agreed_price=sale.agreed_price,
                payment_method=sale.payment_method, buyer_full_name=sale.buyer_full_name,
                buyer_id_number=sale.buyer_id_number, seller_full_name=sale.seller_full_name,
                seller_id_number=sale.seller_id_number, concluded_at=timezone.f_utc(now),
            )
            sale.deed_key = await storage_service.store_private('deed', sale.id, content, 'pdf')
            sale.deed_sha256 = storage_service.sha256_hex(content)
            sale.concluded_at = now
            sale.status = SaleStatus.CONCLUE.value
            vehicle.status = VehicleStatus.VENDU.value
            await db.flush()
            return await _detail(db, sale)

    # --- Back-office -----------------------------------------------------------
    @staticmethod
    async def admin_list(*, status: str | None, page: int, size: int) -> dict:
        async with async_db_session() as db:
            rows, total = await fetch_page(db, sale_dao.get_list(status), page, size)
            return page_data(await _details(db, rows), total, page, size)

    @staticmethod
    async def admin_commission(*, pk: int, obj: schema.CommissionParam) -> schema.GetSaleDetail:
        async with async_db_session.begin() as db:
            sale = await sale_dao.get(db, pk)
            if sale is None:
                raise errors.NotFoundError(msg='Dossier de cession introuvable.')
            if sale.status != SaleStatus.CONCLUE.value:
                raise errors.ForbiddenError(msg="La commission n'est due que sur une vente conclue.")
            expected = {
                CommissionStatus.VALIDEE.value: CommissionStatus.ESTIMEE.value,
                CommissionStatus.PAYEE.value: CommissionStatus.VALIDEE.value,
            }[obj.status]
            if sale.commission_status != expected:
                raise errors.ForbiddenError(msg={
                    CommissionStatus.VALIDEE.value: 'Cette commission est déjà validée.',
                    CommissionStatus.PAYEE.value: "Validez d'abord la commission avant de la marquer payée.",
                }[obj.status])
            sale.commission_status = obj.status
            await db.flush()
            return await _detail(db, sale)


sale_service: SaleService = SaleService()
