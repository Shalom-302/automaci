"""Inspections Automa Check, côté acheteur (commande, suivi, rapport)."""
from typing import Annotated

from fastapi import APIRouter, Depends, Path, Request, Response
from fastapi_limiter.depends import RateLimiter

from backend.app.client.api.responses import private_file
from backend.app.client.schema.inspection import CreateInspectionParam
from backend.app.client.service.inspection_service import inspection_service
from backend.common.response.response_schema import ResponseModel, response_base
from backend.common.security.jwt import DependsJwtAuth

router = APIRouter(prefix='/inspections', tags=['Inspections'])


# Les chemins fixes passent AVANT /{pk}.
@router.get('/grid-template', summary='Grille 120 points : 8 rubriques de 15 points')
async def grid_template(request: Request) -> ResponseModel:
    return response_base.success(request=request, data=inspection_service.grid_template())


@router.get('/mine', summary='Mes inspections', dependencies=[DependsJwtAuth])
async def my_inspections(request: Request) -> ResponseModel:
    return response_base.success(request=request, data=await inspection_service.mine(user=request.user))


@router.post('', summary='Commander une inspection Automa Check',
             dependencies=[DependsJwtAuth, Depends(RateLimiter(times=10, minutes=10))])
async def order_inspection(request: Request, obj: CreateInspectionParam) -> ResponseModel:
    data = await inspection_service.order(user=request.user, obj=obj)
    return response_base.success(request=request, data=data)


@router.get('/{pk}', summary='Suivi : inspection, frise et véhicule', dependencies=[DependsJwtAuth])
async def get_inspection(request: Request, pk: Annotated[int, Path()]) -> ResponseModel:
    data = await inspection_service.get(pk=pk, user=request.user)
    return response_base.success(request=request, data=data)


@router.put('/{pk}/cancel', summary='Annuler ma commande (avant le paiement)', dependencies=[DependsJwtAuth])
async def inspections_cancel_inspection(request: Request, pk: Annotated[int, Path()]) -> ResponseModel:
    data = await inspection_service.cancel_by_buyer(pk=pk, user=request.user)
    return response_base.success(request=request, data=data)


@router.get('/{pk}/report', summary='Rapport PDF (une fois déposé)', dependencies=[DependsJwtAuth])
async def get_report(request: Request, pk: Annotated[int, Path()]) -> Response:
    content, content_type = await inspection_service.report(pk=pk, user=request.user)
    return private_file(content, content_type, f'rapport-inspection-{pk}')
