"""Tableau de bord du back-office : compteurs cliquables."""
from backend.app.client.schema.backoffice import BackofficeDashboard
from backend.common.enums import InspectionStatus, KycStatus, VehicleStatus
from backend.crud.crud_collaborator import profile_dao
from backend.crud.crud_inspection import inspection_dao
from backend.crud.crud_sale import sale_dao
from backend.crud.crud_vehicle import vehicle_dao
from backend.database.db_postgres import async_db_session


class BackofficeService:
    @staticmethod
    async def dashboard() -> BackofficeDashboard:
        async with async_db_session() as db:
            vehicles = await vehicle_dao.count_by_status(db)
            inspections = await inspection_dao.count_by_status(db)
            sales = await sale_dao.count_by_status(db)
            return BackofficeDashboard(
                vehicles_by_status={s.value: vehicles.get(s.value, 0) for s in VehicleStatus},
                kyc_pending=await profile_dao.count_by_status(db, KycStatus.EN_ATTENTE.value),
                inspections_by_status={s.value: inspections.get(s.value, 0) for s in InspectionStatus},
                sales_open=sales.get('ouverte', 0),
                sales_concluded=sales.get('conclue', 0),
                commissions_due=await sale_dao.commissions_due(db),
            )


backoffice_service: BackofficeService = BackofficeService()
