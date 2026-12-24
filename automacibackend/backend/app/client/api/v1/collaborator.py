"""Espace collaborateur : demande et KYC, véhicules, essais reçus, ventes à conclure."""
from typing import Annotated

from fastapi import APIRouter, Depends, File, Form, Path, Query, Request, UploadFile
from fastapi_limiter.depends import RateLimiter

from backend.app.client.schema.collaborator import ApplyCollaboratorParam
from backend.app.client.schema.sale import ConcludeSaleParam
from backend.app.client.schema.test_drive import UpdateTestDriveStatusParam
from backend.app.client.schema.vehicle import CreateVehicleParam, UpdateVehicleParam
from backend.app.client.service.collaborator_service import collaborator_service
from backend.app.client.service.sale_service import sale_service
from backend.app.client.service.test_drive_service import test_drive_service
from backend.app.client.service.vehicle_service import vehicle_service
from backend.common.enums import KycDocumentKind, TestDriveStatus, VehicleDocumentKind, VehicleStatus
from backend.common.response.response_schema import ResponseModel, response_base
from backend.common.security.jwt import DependsJwtAuth
from backend.common.security.permissions import DependsCollaborator

router = APIRouter(prefix='/collaborator', tags=['Espace collaborateur'])


# --- Demande et KYC (tout compte connecté) -------------------------------------
@router.get('/profile', summary='Mon profil collaborateur (null si aucune demande)', dependencies=[DependsJwtAuth])
async def get_profile(request: Request) -> ResponseModel:
    return response_base.success(request=request, data=await collaborator_service.get_profile(user=request.user))


@router.post('/apply', summary='Demander à devenir collaborateur (charte à accepter)',
             dependencies=[DependsJwtAuth, Depends(RateLimiter(times=10, minutes=10))])
async def apply(request: Request, obj: ApplyCollaboratorParam) -> ResponseModel:
    data = await collaborator_service.apply(user=request.user, obj=obj)
    return response_base.success(request=request, data=data)


@router.post('/kyc-documents', summary='Envoyer une pièce KYC (PDF, JPG, PNG, WEBP) : jamais publique',
             dependencies=[DependsJwtAuth, Depends(RateLimiter(times=20, minutes=10))])
async def add_kyc_document(
    request: Request, kind: Annotated[KycDocumentKind, Form()], file: Annotated[UploadFile, File()]
) -> ResponseModel:
    data = await collaborator_service.add_kyc_document(user=request.user, kind=kind.value, file=file)
    return response_base.success(request=request, data=data)


# --- Tableau de bord -----------------------------------------------------------
@router.get('/dashboard', summary='Mes chiffres', dependencies=[DependsCollaborator])
async def collaborator_dashboard(request: Request) -> ResponseModel:
    return response_base.success(request=request, data=await collaborator_service.dashboard(user=request.user))


# --- Véhicules -----------------------------------------------------------------
@router.get('/vehicles', summary='Mes véhicules, tous statuts', dependencies=[DependsCollaborator])
async def my_vehicles(
    request: Request, status: Annotated[VehicleStatus | None, Query()] = None
) -> ResponseModel:
    data = await vehicle_service.my_vehicles(user=request.user, status=status.value if status else None)
    return response_base.success(request=request, data=data)


@router.post('/vehicles', summary='Créer un véhicule (brouillon)',
             dependencies=[DependsCollaborator, Depends(RateLimiter(times=30, minutes=10))])
async def create_vehicle(request: Request, obj: CreateVehicleParam) -> ResponseModel:
    data = await vehicle_service.create_vehicle(user=request.user, obj=obj)
    return response_base.success(request=request, data=data)


@router.put('/vehicles/{pk}', summary='Modifier mon véhicule (brouillon ou rejeté)', dependencies=[DependsCollaborator])
async def update_vehicle(request: Request, pk: Annotated[int, Path()], obj: UpdateVehicleParam) -> ResponseModel:
    data = await vehicle_service.update_vehicle(pk=pk, user=request.user, obj=obj)
    return response_base.success(request=request, data=data)


@router.post('/vehicles/{pk}/photos', summary='Ajouter une photo (JPG, PNG, WEBP), 12 maximum',
             dependencies=[DependsCollaborator, Depends(RateLimiter(times=60, minutes=10))])
async def add_photo(request: Request, pk: Annotated[int, Path()], file: Annotated[UploadFile, File()]) -> ResponseModel:
    data = await vehicle_service.add_photo(pk=pk, user=request.user, file=file)
    return response_base.success(request=request, data=data)


@router.delete('/vehicles/{pk}/photos', summary='Retirer une photo', dependencies=[DependsCollaborator])
async def remove_photo(
    request: Request, pk: Annotated[int, Path()], key: Annotated[str, Query(min_length=1, max_length=255)]
) -> ResponseModel:
    data = await vehicle_service.remove_photo(pk=pk, user=request.user, key=key)
    return response_base.success(request=request, data=data)


@router.get('/vehicles/{pk}/documents', summary='Pièces de mon véhicule et pièces manquantes',
            dependencies=[DependsCollaborator])
async def list_documents(request: Request, pk: Annotated[int, Path()]) -> ResponseModel:
    data = await vehicle_service.list_documents(pk=pk, user=request.user)
    return response_base.success(request=request, data=data)


@router.post('/vehicles/{pk}/documents', summary='Archiver une pièce du véhicule : privée, immuable, SHA-256',
             dependencies=[DependsCollaborator, Depends(RateLimiter(times=60, minutes=10))])
async def add_document(
    request: Request,
    pk: Annotated[int, Path()],
    kind: Annotated[VehicleDocumentKind, Form()],
    file: Annotated[UploadFile, File()],
    latitude: Annotated[float | None, Form(ge=-90, le=90)] = None,
    longitude: Annotated[float | None, Form(ge=-180, le=180)] = None,
) -> ResponseModel:
    data = await vehicle_service.add_document(
        pk=pk, user=request.user, kind=kind.value, file=file, latitude=latitude, longitude=longitude)
    return response_base.success(request=request, data=data)


@router.post('/vehicles/{pk}/submit', summary='Soumettre au contrôle (4 photos et toutes les pièces)',
             dependencies=[DependsCollaborator])
async def submit_vehicle(request: Request, pk: Annotated[int, Path()]) -> ResponseModel:
    return response_base.success(request=request, data=await vehicle_service.submit(pk=pk, user=request.user))


# --- Essais reçus --------------------------------------------------------------
@router.get('/test-drives', summary='Essais demandés sur mes véhicules', dependencies=[DependsCollaborator])
async def received_test_drives(
    request: Request, status: Annotated[TestDriveStatus | None, Query()] = None
) -> ResponseModel:
    data = await test_drive_service.received(user=request.user, status=status.value if status else None)
    return response_base.success(request=request, data=data)


@router.put('/test-drives/{pk}/status', summary='Confirmer ou marquer effectué', dependencies=[DependsCollaborator])
async def set_test_drive_status(
    request: Request, pk: Annotated[int, Path()], obj: UpdateTestDriveStatusParam
) -> ResponseModel:
    data = await test_drive_service.set_status(pk=pk, user=request.user, obj=obj)
    return response_base.success(request=request, data=data)


# --- Ventes --------------------------------------------------------------------
@router.get('/sales', summary='Mes ventes', dependencies=[DependsCollaborator])
async def my_sales(request: Request) -> ResponseModel:
    return response_base.success(request=request, data=await sale_service.for_collaborator(user=request.user))


@router.put('/sales/{pk}/conclude', summary="Conclure la vente : génère l'acte de cession",
            dependencies=[DependsCollaborator])
async def conclude_sale(request: Request, pk: Annotated[int, Path()], obj: ConcludeSaleParam) -> ResponseModel:
    data = await sale_service.conclude(pk=pk, user=request.user, obj=obj)
    return response_base.success(request=request, data=data)
