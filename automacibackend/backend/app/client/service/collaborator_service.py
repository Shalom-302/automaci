"""Collaborateurs : demande, pièces KYC, tableau de bord, décision de l'administration.

Le rôle ``collaborator`` n'est donné qu'à l'approbation du KYC, et retiré au rejet.
Les pièces KYC sont privées et immuables : une correction est une nouvelle pièce.
"""
from datetime import UTC, datetime

from backend.app.client.schema import collaborator as schema
from backend.app.client.service import storage_service
from backend.app.client.service.domain_common import (
    display_name,
    drop_session_cache,
    grant_role,
    load_private_file,
    revoke_role,
)
from backend.common.enums import CollaboratorKind, KycDocumentKind, KycStatus, VehicleStatus
from backend.common.enums import Role as RoleEnum
from backend.common.exception import errors
from backend.core.conf import settings
from backend.crud.crud_collaborator import kyc_document_dao, profile_dao
from backend.crud.crud_sale import sale_dao
from backend.crud.crud_test_drive import test_drive_dao
from backend.crud.crud_vehicle import vehicle_dao
from backend.database.db_postgres import async_db_session
from backend.models.collaborator import CollaboratorProfile, KycDocument
from backend.utils.phone import normalize_phone
from backend.utils.timezone import timezone

REQUIRED_KYC = {
    CollaboratorKind.INDEPENDANT.value: (KycDocumentKind.PIECE_IDENTITE.value, KycDocumentKind.SELFIE.value),
    CollaboratorKind.PARC.value: (
        KycDocumentKind.RCCM.value, KycDocumentKind.DFE.value, KycDocumentKind.PIECE_IDENTITE.value),
}


def missing_kyc(profile: CollaboratorProfile) -> list[str]:
    present = {d.kind for d in (profile.documents or [])}
    return [kind for kind in REQUIRED_KYC.get(profile.kind, ()) if kind not in present]


def _document_detail(doc: KycDocument) -> schema.GetKycDocumentDetail:
    return schema.GetKycDocumentDetail(id=doc.id, kind=doc.kind, sha256=doc.sha256, uploaded_at=doc.uploaded_at)


def _profile_detail(profile: CollaboratorProfile, with_user: bool = False) -> schema.GetProfileDetail:
    return schema.GetProfileDetail(
        id=profile.id, user_id=profile.user_id, kind=profile.kind, business_name=profile.business_name,
        zone=profile.zone, whatsapp=profile.whatsapp, kyc_status=profile.kyc_status, kyc_note=profile.kyc_note,
        charter_accepted_at=profile.charter_accepted_at, reviewed_at=profile.reviewed_at,
        created_time=profile.created_time,
        documents=[_document_detail(d) for d in (profile.documents or [])],
        missing_documents=missing_kyc(profile),
        user=schema.ProfileUser(
            id=profile.user_id, full_name=display_name(profile.user), phone=getattr(profile.user, 'phone', None)
        ) if with_user else None,
    )


def _clean_whatsapp(value: str | None) -> str | None:
    if value is None or not value.strip():
        return None
    try:
        return normalize_phone(value)
    except ValueError as exc:
        raise errors.RequestError(msg='Numéro WhatsApp invalide (indicatif + numéro).') from exc


class CollaboratorService:
    @staticmethod
    async def get_profile(*, user) -> schema.GetProfileDetail | None:
        async with async_db_session() as db:
            profile = await profile_dao.get_by_user(db, user.id)
            return _profile_detail(profile) if profile else None

    @staticmethod
    async def apply(*, user, obj: schema.ApplyCollaboratorParam) -> schema.GetProfileDetail:
        if not obj.accept_charter:
            raise errors.ForbiddenError(msg='Vous devez accepter la charte anti-contournement pour devenir collaborateur.')
        business_name = (obj.business_name or '').strip() or None
        if obj.kind == CollaboratorKind.PARC.value and not business_name:
            raise errors.RequestError(msg='Indiquez le nom du parc automobile.')
        zone = (obj.zone or '').strip() or None
        whatsapp = _clean_whatsapp(obj.whatsapp)
        now = timezone.now()
        async with async_db_session.begin() as db:
            profile = await profile_dao.get_by_user(db, user.id)
            if profile is None:
                profile = CollaboratorProfile(
                    user_id=user.id, kind=obj.kind, business_name=business_name, zone=zone,
                    whatsapp=whatsapp, kyc_status=KycStatus.EN_ATTENTE.value, charter_accepted_at=now,
                )
                db.add(profile)
            elif profile.kyc_status == KycStatus.APPROUVE.value:
                # Déjà approuvé : seules les coordonnées se mettent à jour, sans repasser le KYC.
                profile.zone = zone
                profile.whatsapp = whatsapp
            else:
                profile.kind = obj.kind
                profile.business_name = business_name
                profile.zone = zone
                profile.whatsapp = whatsapp
                profile.charter_accepted_at = now
                if profile.kyc_status == KycStatus.REJETE.value:
                    profile.kyc_status = KycStatus.EN_ATTENTE.value
                    profile.kyc_note = None
                    profile.reviewed_by_id = None
                    profile.reviewed_at = None
            await db.flush()
            await db.refresh(profile)
            return _profile_detail(profile)

    @staticmethod
    async def add_kyc_document(*, user, kind: str, file) -> schema.GetKycDocumentDetail:
        content, ext = await storage_service.read_upload(
            file, storage_service.PIECE_TYPES, 'un PDF, un JPG, un PNG ou un WEBP', settings.DOCUMENT_MAX_BYTES)
        async with async_db_session.begin() as db:
            profile = await profile_dao.get_by_user(db, user.id)
            if profile is None:
                raise errors.ForbiddenError(msg="Déposez d'abord votre demande de collaborateur.")
            key = await storage_service.store_private('kyc', profile.id, content, ext)
            doc = KycDocument(
                profile_id=profile.id, kind=kind, storage_key=key,
                sha256=storage_service.sha256_hex(content), uploaded_at=datetime.now(UTC),
            )
            db.add(doc)
            await db.flush()
            await db.refresh(doc)
            return _document_detail(doc)

    @staticmethod
    async def dashboard(*, user) -> schema.CollaboratorDashboard:
        async with async_db_session() as db:
            counts = await vehicle_dao.count_by_status(db, owner_id=user.id)
            sales = await sale_dao.count_by_status(db, collaborator_id=user.id)
            totals = await sale_dao.commission_totals(db, user.id)
            return schema.CollaboratorDashboard(
                vehicles_by_status={s.value: counts.get(s.value, 0) for s in VehicleStatus},
                test_drives_pending=await test_drive_dao.count_pending_for_owner(db, user.id),
                sales_open=sales.get('ouverte', 0),
                commissions=schema.CommissionTotals(
                    estimee=totals.get('estimee', 0), validee=totals.get('validee', 0), payee=totals.get('payee', 0)
                ),
            )

    # --- Back-office -----------------------------------------------------------
    @staticmethod
    async def admin_list(*, status: str | None) -> list[schema.GetProfileDetail]:
        async with async_db_session() as db:
            rows = (await db.execute(profile_dao.get_list(status).limit(200))).scalars().all()
            return [_profile_detail(p, with_user=True) for p in rows]

    @staticmethod
    async def admin_document(*, pk: int, doc_id: int) -> tuple[bytes, str]:
        async with async_db_session() as db:
            doc = await kyc_document_dao.get(db, doc_id)
            if doc is None or doc.profile_id != pk:
                raise errors.NotFoundError(msg='Pièce introuvable.')
            key = doc.storage_key
        return await load_private_file(key)

    @staticmethod
    async def admin_decide(*, pk: int, admin, obj: schema.KycDecisionParam) -> schema.GetProfileDetail:
        note = (obj.note or '').strip() or None
        if obj.decision == KycStatus.REJETE.value and not note:
            raise errors.ForbiddenError(msg='Un rejet doit être motivé par écrit.')
        async with async_db_session.begin() as db:
            profile = await profile_dao.get(db, pk)
            if profile is None:
                raise errors.NotFoundError(msg='Demande introuvable.')
            if obj.decision == KycStatus.APPROUVE.value:
                missing = missing_kyc(profile)
                if missing:
                    raise errors.ForbiddenError(
                        msg='Demande incomplète, pièces manquantes : '
                        + ', '.join(m.replace('_', ' ') for m in missing) + '.',
                        data={'missing': missing},
                    )
                if profile.charter_accepted_at is None:
                    raise errors.ForbiddenError(msg="La charte n'a pas été acceptée.")
                x_id = await grant_role(db, profile.user_id, RoleEnum.COLLABORATOR.value)
            else:
                x_id = await revoke_role(db, profile.user_id, RoleEnum.COLLABORATOR.value)
            profile.kyc_status = obj.decision
            profile.kyc_note = note
            profile.reviewed_by_id = admin.id
            profile.reviewed_at = timezone.now()
            await db.flush()
            await db.refresh(profile)
            detail = _profile_detail(profile, with_user=True)
        await drop_session_cache(x_id)
        return detail


collaborator_service: CollaboratorService = CollaboratorService()
