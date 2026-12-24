"""Espace garage : missions Automa Check, grille, rapport, certification."""
from typing import Annotated

from fastapi import APIRouter, Depends, File, Path, Query, Request, Response, UploadFile
from fastapi_limiter.depends import RateLimiter

from backend.app.client.api.responses import private_file
from backend.app.client.schema.inspection import SaveGridParam
from backend.app.client.service.garage_service import garage_service
from backend.app.client.service.inspection_service import inspection_service
from backend.common.enums import InspectionStatus
from backend.common.response.response_schema import ResponseModel, response_base
from backend.common.security.permissions import DependsGarage

router = APIRouter(prefix='/garage', tags=['Espace garage'], dependencies=[DependsGarage])


@router.get('/me', summary='Mon garage')
async def my_garage(request: Request) -> ResponseModel:
    return response_base.success(request=request, data=await garage_service.me(user=request.user))


@router.get('/missions', summary='Inspections qui me sont affectées')
async def list_missions(
    request: Request, status: Annotated[InspectionStatus | None, Query()] = None
) -> ResponseModel:
    data = await inspection_service.missions(user=request.user, status=status.value if status else None)
    return response_base.success(request=request, data=data)


@router.get('/missions/{pk}/documents/{doc_id}', summary='Ouvrir une pièce du véhicule de la mission')
async def mission_document(request: Request, pk: Annotated[int, Path()], doc_id: Annotated[int, Path()]) -> Response:
    content, content_type = await inspection_service.mission_document(pk=pk, doc_id=doc_id, user=request.user)
    return private_file(content, content_type, f'piece-{doc_id}')


@router.put('/missions/{pk}/start', summary="Démarrer l'inspection (véhicule au garage)")
async def start_mission(request: Request, pk: Annotated[int, Path()]) -> ResponseModel:
    return response_base.success(request=request, data=await inspection_service.start(pk=pk, user=request.user))


@router.put('/missions/{pk}/grid', summary='Enregistrer la grille (en plusieurs fois si besoin)')
async def save_grid(request: Request, pk: Annotated[int, Path()], obj: SaveGridParam) -> ResponseModel:
    data = await inspection_service.save_grid(pk=pk, user=request.user, obj=obj)
    return response_base.success(request=request, data=data)


@router.post('/missions/{pk}/report', summary='Déposer le rapport PDF : privé, SHA-256',
             dependencies=[Depends(RateLimiter(times=20, minutes=10))])
async def upload_report(
    request: Request, pk: Annotated[int, Path()], file: Annotated[UploadFile, File()]
) -> ResponseModel:
    data = await inspection_service.upload_report(pk=pk, user=request.user, file=file)
    return response_base.success(request=request, data=data)


@router.put('/missions/{pk}/certify', summary="Signer : certifie l'inspection et pose le score sur le véhicule")
async def certify_mission(request: Request, pk: Annotated[int, Path()]) -> ResponseModel:
    return response_base.success(request=request, data=await inspection_service.certify(pk=pk, user=request.user))
