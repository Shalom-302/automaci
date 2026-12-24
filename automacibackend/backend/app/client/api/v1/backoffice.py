"""Back-office AutomaCI : KYC, contrôle des dossiers, garages, inspections, ventes.

L'administration déclare un dossier « complet » (lisibilité, complétude) et le publie.
Elle ne porte aucune appréciation mécanique : score et rapport viennent du garage agréé.
"""
from typing import Annotated

from fastapi import APIRouter, Path, Query, Request, Response

from backend.app.client.api.responses import private_file
from backend.app.client.schema.collaborator import KycDecisionParam
from backend.app.client.schema.garage import CreateGarageParam, UpdateGarageParam
from backend.app.client.schema.inspection import AssignGarageParam, PaymentParam
from backend.app.client.schema.sale import CommissionParam
from backend.app.client.schema.vehicle import FeaturedParam, ReviewVehicleParam
from backend.app.client.service.backoffice_service import backoffice_service
from backend.app.client.service.collaborator_service import collaborator_service
from backend.app.client.service.garage_service import garage_service
from backend.app.client.service.inspection_service import inspection_service
from backend.app.client.service.sale_service import sale_service
from backend.app.client.service.vehicle_service import vehicle_service
from backend.common.enums import InspectionStatus, KycStatus, SaleStatus, VehicleStatus
from backend.common.response.response_schema import ResponseModel, response_base
from backend.common.security.permissions import DependsAdmin

router = APIRouter(prefix='/backoffice', tags=['Back-office'], dependencies=[DependsAdmin])

_Page = Annotated[int, Query(ge=1)]
_Size = Annotated[int, Query(ge=1, le=100)]


@router.get('/dashboard', summary='Compteurs du tableau de bord')
async def dashboard(request: Request) -> ResponseModel:
    return response_base.success(request=request, data=await backoffice_service.dashboard())


# --- KYC -----------------------------------------------------------------------
@router.get('/kyc', summary='Demandes de collaborateurs (en attente par défaut)')
async def list_kyc(
    request: Request, status: Annotated[KycStatus | None, Query()] = KycStatus.EN_ATTENTE
) -> ResponseModel:
    data = await collaborator_service.admin_list(status=status.value if status else None)
    return response_base.success(request=request, data=data)


@router.get('/kyc/{pk}/documents/{doc_id}', summary='Ouvrir une pièce KYC')
async def kyc_document(request: Request, pk: Annotated[int, Path()], doc_id: Annotated[int, Path()]) -> Response:
    content, content_type = await collaborator_service.admin_document(pk=pk, doc_id=doc_id)
    return private_file(content, content_type, f'kyc-{doc_id}')


@router.put('/kyc/{pk}', summary='Approuver (donne le rôle) ou rejeter avec motif (retire le rôle)')
async def decide_kyc(request: Request, pk: Annotated[int, Path()], obj: KycDecisionParam) -> ResponseModel:
    data = await collaborator_service.admin_decide(pk=pk, admin=request.user, obj=obj)
    return response_base.success(request=request, data=data)


# --- Véhicules -----------------------------------------------------------------
@router.get('/vehicles', summary='Véhicules par statut (en contrôle par défaut), avec pièces et manquants')
async def list_vehicles(
    request: Request,
    status: Annotated[VehicleStatus | None, Query()] = VehicleStatus.SOUMIS,
    page: _Page = 1,
    size: _Size = 20,
) -> ResponseModel:
    data = await vehicle_service.admin_list(
        admin=request.user, status=status.value if status else None, page=page, size=size)
    return response_base.success(request=request, data=data)


@router.get('/vehicles/{pk}/documents/{doc_id}', summary='Ouvrir une pièce du véhicule')
async def vehicle_document(request: Request, pk: Annotated[int, Path()], doc_id: Annotated[int, Path()]) -> Response:
    content, content_type = await vehicle_service.admin_document(pk=pk, doc_id=doc_id)
    return private_file(content, content_type, f'piece-{doc_id}')


@router.put('/vehicles/{pk}/review', summary='Dossier complet, publier, ou rejeter avec note')
async def review_vehicle(request: Request, pk: Annotated[int, Path()], obj: ReviewVehicleParam) -> ResponseModel:
    data = await vehicle_service.admin_review(pk=pk, admin=request.user, obj=obj)
    return response_base.success(request=request, data=data)


@router.put('/vehicles/{pk}/featured', summary='Mettre en avant (« Top Parc »)')
async def feature_vehicle(request: Request, pk: Annotated[int, Path()], obj: FeaturedParam) -> ResponseModel:
    data = await vehicle_service.admin_featured(pk=pk, admin=request.user, obj=obj)
    return response_base.success(request=request, data=data)


# --- Garages -------------------------------------------------------------------
@router.get('/garages', summary='Garages partenaires')
async def list_garages(request: Request) -> ResponseModel:
    return response_base.success(request=request, data=await garage_service.admin_list())


@router.post('/garages', summary='Agréer un garage : crée le compte au besoin et donne le rôle')
async def create_garage(request: Request, obj: CreateGarageParam) -> ResponseModel:
    return response_base.success(request=request, data=await garage_service.admin_create(obj=obj))


@router.put('/garages/{pk}', summary='Modifier ou désactiver un garage')
async def update_garage(request: Request, pk: Annotated[int, Path()], obj: UpdateGarageParam) -> ResponseModel:
    return response_base.success(request=request, data=await garage_service.admin_update(pk=pk, obj=obj))


# --- Inspections ---------------------------------------------------------------
@router.get('/inspections', summary='Inspections, par statut')
async def list_inspections(
    request: Request,
    status: Annotated[InspectionStatus | None, Query()] = None,
    page: _Page = 1,
    size: _Size = 20,
) -> ResponseModel:
    data = await inspection_service.admin_list(status=status.value if status else None, page=page, size=size)
    return response_base.success(request=request, data=data)


@router.put('/inspections/{pk}/payment', summary='Confirmer le paiement : affecte le garage le plus proche')
async def confirm_payment(request: Request, pk: Annotated[int, Path()], obj: PaymentParam) -> ResponseModel:
    data = await inspection_service.admin_confirm_payment(pk=pk, obj=obj)
    return response_base.success(request=request, data=data)


@router.put('/inspections/{pk}/assign', summary='Affecter un autre garage (avant le début)')
async def assign_garage(request: Request, pk: Annotated[int, Path()], obj: AssignGarageParam) -> ResponseModel:
    return response_base.success(request=request, data=await inspection_service.admin_assign(pk=pk, obj=obj))


@router.put('/inspections/{pk}/cancel', summary="Annuler (avant le début de l'inspection)")
async def cancel_inspection(request: Request, pk: Annotated[int, Path()]) -> ResponseModel:
    return response_base.success(request=request, data=await inspection_service.admin_cancel(pk=pk))


# --- Ventes et commissions -----------------------------------------------------
@router.get('/sales', summary='Dossiers de cession, par statut')
async def list_sales(
    request: Request,
    status: Annotated[SaleStatus | None, Query()] = None,
    page: _Page = 1,
    size: _Size = 20,
) -> ResponseModel:
    data = await sale_service.admin_list(status=status.value if status else None, page=page, size=size)
    return response_base.success(request=request, data=data)


@router.put('/sales/{pk}/commission', summary='Valider puis marquer payée la commission')
async def update_commission(request: Request, pk: Annotated[int, Path()], obj: CommissionParam) -> ResponseModel:
    return response_base.success(request=request, data=await sale_service.admin_commission(pk=pk, obj=obj))
