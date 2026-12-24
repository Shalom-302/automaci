"""Essais routiers et visites vidéo WhatsApp, côté acheteur."""
from typing import Annotated

from fastapi import APIRouter, Depends, Path, Request
from fastapi_limiter.depends import RateLimiter

from backend.app.client.schema.test_drive import CancelTestDriveParam, CreateTestDriveParam
from backend.app.client.service.test_drive_service import test_drive_service
from backend.common.response.response_schema import ResponseModel, response_base
from backend.common.security.jwt import DependsJwtAuth

router = APIRouter(prefix='/test-drives', tags=['Essais'], dependencies=[DependsJwtAuth])


@router.post('', summary='Demander un essai ou une visite vidéo',
             dependencies=[Depends(RateLimiter(times=20, minutes=10))])
async def create_test_drive(request: Request, obj: CreateTestDriveParam) -> ResponseModel:
    data = await test_drive_service.create(user=request.user, obj=obj)
    return response_base.success(request=request, data=data)


@router.get('/mine', summary='Mes demandes')
async def my_test_drives(request: Request) -> ResponseModel:
    return response_base.success(request=request, data=await test_drive_service.mine(user=request.user))


@router.put('/{pk}/cancel', summary='Annuler (acheteur ou collaborateur propriétaire)')
async def cancel_test_drive(
    request: Request, pk: Annotated[int, Path()], obj: CancelTestDriveParam | None = None
) -> ResponseModel:
    data = await test_drive_service.cancel(pk=pk, user=request.user, obj=obj or CancelTestDriveParam())
    return response_base.success(request=request, data=data)
