"""Alertes d'arrivage : un message WhatsApp quand un véhicule correspondant est publié."""
from typing import Annotated

from fastapi import APIRouter, Depends, Path, Request
from fastapi_limiter.depends import RateLimiter

from backend.app.client.schema.vehicle import CreateAlertParam
from backend.app.client.service.vehicle_service import vehicle_service
from backend.common.response.response_schema import ResponseModel, response_base
from backend.common.security.jwt import DependsJwtAuth

router = APIRouter(prefix='/alerts', tags=['Alertes'], dependencies=[DependsJwtAuth])


@router.get('', summary='Mes alertes')
async def list_alerts(request: Request) -> ResponseModel:
    return response_base.success(request=request, data=await vehicle_service.list_alerts(user=request.user))


@router.post('', summary='Créer une alerte (5 maximum)', dependencies=[Depends(RateLimiter(times=20, minutes=10))])
async def create_alert(request: Request, obj: CreateAlertParam) -> ResponseModel:
    data = await vehicle_service.create_alert(user=request.user, obj=obj)
    return response_base.success(request=request, data=data)


@router.delete('/{pk}', summary='Supprimer une alerte')
async def delete_alert(request: Request, pk: Annotated[int, Path()]) -> ResponseModel:
    await vehicle_service.delete_alert(pk=pk, user=request.user)
    return response_base.success(request=request)
