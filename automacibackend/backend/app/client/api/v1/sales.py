"""Dossiers de cession, côté acheteur."""
from typing import Annotated

from fastapi import APIRouter, Depends, Path, Request, Response
from fastapi_limiter.depends import RateLimiter

from backend.app.client.api.responses import private_file
from backend.app.client.schema.sale import CreateSaleParam
from backend.app.client.service.sale_service import sale_service
from backend.common.response.response_schema import ResponseModel, response_base
from backend.common.security.jwt import DependsJwtAuth

router = APIRouter(prefix='/sales', tags=['Cessions'], dependencies=[DependsJwtAuth])


@router.post('', summary='Ouvrir un dossier de cession',
             dependencies=[Depends(RateLimiter(times=10, minutes=10))])
async def create_sale(request: Request, obj: CreateSaleParam) -> ResponseModel:
    data = await sale_service.create(user=request.user, obj=obj)
    return response_base.success(request=request, data=data)


# Le chemin fixe passe AVANT /{pk}.
@router.get('/mine', summary='Mes dossiers de cession')
async def sales_my_sales(request: Request) -> ResponseModel:
    return response_base.success(request=request, data=await sale_service.mine(user=request.user))


@router.get('/{pk}', summary="Dossier de cession (acheteur, collaborateur ou administration)")
async def get_sale(request: Request, pk: Annotated[int, Path()]) -> ResponseModel:
    return response_base.success(request=request, data=await sale_service.get(pk=pk, user=request.user))


@router.put('/{pk}/cancel', summary='Annuler un dossier ouvert')
async def cancel_sale(request: Request, pk: Annotated[int, Path()]) -> ResponseModel:
    return response_base.success(request=request, data=await sale_service.cancel(pk=pk, user=request.user))


@router.get('/{pk}/deed', summary='Acte de cession PDF (une fois la vente conclue)')
async def get_deed(request: Request, pk: Annotated[int, Path()]) -> Response:
    content, content_type = await sale_service.deed(pk=pk, user=request.user)
    return private_file(content, content_type, f'acte-de-cession-{pk}')
