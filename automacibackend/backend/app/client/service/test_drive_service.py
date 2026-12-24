"""Essais routiers et visites vidéo WhatsApp.

Un acheteur n'a qu'une demande active par véhicule. Le collaborateur propriétaire
confirme puis marque effectué ; l'acheteur ou le collaborateur peut annuler tant
que l'essai n'est pas effectué.
"""
from backend.app.client.schema import test_drive as schema
from backend.app.client.service.domain_common import aware, contact, vehicle_summary
from backend.common.enums import TestDriveStatus, VehicleStatus
from backend.common.exception import errors
from backend.crud.crud_test_drive import test_drive_dao
from backend.crud.crud_vehicle import vehicle_dao
from backend.database.db_postgres import async_db_session
from backend.models.test_drive import TestDrive
from backend.utils.timezone import timezone


def _detail(drive: TestDrive, with_buyer: bool) -> schema.GetTestDriveDetail:
    return schema.GetTestDriveDetail(
        id=drive.id, vehicle_id=drive.vehicle_id, vehicle=vehicle_summary(drive.vehicle),
        buyer_id=drive.buyer_id, kind=drive.kind,
        scheduled_at=drive.scheduled_at, note=drive.note, status=drive.status,
        cancel_reason=drive.cancel_reason, created_time=drive.created_time,
        buyer=contact(drive.buyer) if with_buyer else None,
    )


class TestDriveService:
    @staticmethod
    async def create(*, user, obj: schema.CreateTestDriveParam) -> schema.GetTestDriveDetail:
        scheduled = aware(obj.scheduled_at)
        if scheduled <= timezone.now():
            raise errors.ForbiddenError(msg='Choisissez une date à venir.')
        async with async_db_session.begin() as db:
            vehicle = await vehicle_dao.get(db, obj.vehicle_id)
            if vehicle is None or vehicle.status != VehicleStatus.PUBLIE.value:
                raise errors.NotFoundError(msg="Ce véhicule n'est pas disponible.")
            if vehicle.owner_id == user.id:
                raise errors.ForbiddenError(msg='Vous ne pouvez pas demander un essai sur votre propre véhicule.')
            if await test_drive_dao.has_active(db, vehicle.id, user.id):
                raise errors.ForbiddenError(msg='Vous avez déjà une demande en cours pour ce véhicule.')
            drive = TestDrive(
                vehicle_id=vehicle.id, buyer_id=user.id, kind=obj.kind, scheduled_at=scheduled, note=obj.note,
            )
            db.add(drive)
            await db.flush()
            await db.refresh(drive)
            return _detail(drive, with_buyer=False)

    @staticmethod
    async def mine(*, user) -> list[schema.GetTestDriveDetail]:
        async with async_db_session() as db:
            rows = (await db.execute(test_drive_dao.for_buyer(user.id).limit(200))).scalars().all()
            return [_detail(d, with_buyer=False) for d in rows]

    @staticmethod
    async def received(*, user, status: str | None) -> list[schema.GetTestDriveDetail]:
        async with async_db_session() as db:
            rows = (await db.execute(test_drive_dao.for_owner(user.id, status).limit(200))).scalars().all()
            return [_detail(d, with_buyer=True) for d in rows]

    @staticmethod
    async def cancel(*, pk: int, user, obj: schema.CancelTestDriveParam) -> schema.GetTestDriveDetail:
        async with async_db_session.begin() as db:
            drive = await test_drive_dao.get(db, pk)
            if drive is None:
                raise errors.NotFoundError(msg='Demande introuvable.')
            # Acheteur ou collaborateur propriétaire seulement : pour un tiers (administration
            # comprise), la demande n'existe pas.
            manages = drive.vehicle.owner_id == user.id
            if not (manages or drive.buyer_id == user.id):
                raise errors.NotFoundError(msg='Demande introuvable.')
            if drive.status in (TestDriveStatus.EFFECTUE.value, TestDriveStatus.ANNULE.value):
                raise errors.ForbiddenError(msg='Cette demande est déjà clôturée.')
            drive.status = TestDriveStatus.ANNULE.value
            drive.cancel_reason = (obj.reason or '').strip() or None
            await db.flush()
            return _detail(drive, with_buyer=manages)

    @staticmethod
    async def set_status(*, pk: int, user, obj: schema.UpdateTestDriveStatusParam) -> schema.GetTestDriveDetail:
        async with async_db_session.begin() as db:
            drive = await test_drive_dao.get(db, pk)
            if drive is None:
                raise errors.NotFoundError(msg='Demande introuvable.')
            if drive.vehicle.owner_id != user.id:
                raise errors.NotFoundError(msg='Demande introuvable.')
            expected = {
                TestDriveStatus.CONFIRME.value: TestDriveStatus.DEMANDE.value,
                TestDriveStatus.EFFECTUE.value: TestDriveStatus.CONFIRME.value,
            }[obj.status]
            if drive.status != expected:
                raise errors.ForbiddenError(msg={
                    TestDriveStatus.CONFIRME.value: 'Seule une demande en attente peut être confirmée.',
                    TestDriveStatus.EFFECTUE.value: "Confirmez d'abord la demande avant de la marquer effectuée.",
                }[obj.status])
            drive.status = obj.status
            await db.flush()
            return _detail(drive, with_buyer=True)


test_drive_service: TestDriveService = TestDriveService()
