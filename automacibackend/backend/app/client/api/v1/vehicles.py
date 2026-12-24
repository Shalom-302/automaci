"""Catalogue public des véhicules, cote et favoris."""
from typing import Annotated, Literal

from fastapi import APIRouter, Path, Query, Request

from backend.app.client.api.responses import viewer
from backend.app.client.schema.vehicle import FavoriteParam
from backend.app.client.service.vehicle_service import vehicle_service
from backend.common.enums import FuelType, Transmission
from backend.common.response.response_schema import ResponseModel, response_base
from backend.common.security.jwt import DependsJwtAuth

router = APIRouter(prefix='/vehicles', tags=['Véhicules'])


@router.get('', summary='Rechercher des véhicules publiés')
async def search_vehicles(
    request: Request,
    brand: Annotated[str | None, Query(max_length=60)] = None,
    model: Annotated[str | None, Query(max_length=80)] = None,
    year_min: Annotated[int | None, Query(ge=1900, le=2100)] = None,
    year_max: Annotated[int | None, Query(ge=1900, le=2100)] = None,
    fuel: Annotated[FuelType | None, Query()] = None,
    transmission: Annotated[Transmission | None, Query()] = None,
    mileage_max: Annotated[int | None, Query(ge=0)] = None,
    price_min: Annotated[int | None, Query(ge=0)] = None,
    price_max: Annotated[int | None, Query(ge=0)] = None,
    commune: Annotated[str | None, Query(max_length=80)] = None,
    inspected_only: Annotated[bool, Query(description='Inspectés par un garage agréé uniquement')] = False,
    q: Annotated[str | None, Query(max_length=100)] = None,
    sort: Annotated[Literal['recent', 'price_asc', 'price_desc'], Query()] = 'recent',
    page: Annotated[int, Query(ge=1)] = 1,
    size: Annotated[int, Query(ge=1, le=100)] = 20,
) -> ResponseModel:
    data = await vehicle_service.search(
        viewer=viewer(request), page=page, size=size,
        brand=brand, model=model, year_min=year_min, year_max=year_max,
        fuel=fuel.value if fuel else None, transmission=transmission.value if transmission else None,
        mileage_max=mileage_max, price_min=price_min, price_max=price_max, commune=commune,
        inspected_only=inspected_only, q=q, sort=sort,
    )
    return response_base.success(request=request, data=data)


# Les chemins fixes passent AVANT /{pk}, sinon « brands » serait lu comme un identifiant.
@router.get('/brands', summary='Marques des véhicules publiés, avec leur nombre')
async def list_brands(request: Request) -> ResponseModel:
    return response_base.success(request=request, data=await vehicle_service.brands())


@router.get('/cote', summary='Cote : fourchette de prix pour une marque, un modèle et une année')
async def get_cote(
    request: Request,
    brand: Annotated[str, Query(min_length=1, max_length=60)],
    model: Annotated[str, Query(min_length=1, max_length=80)],
    year: Annotated[int, Query(ge=1980, le=2100)],
) -> ResponseModel:
    data = await vehicle_service.cote(brand=brand, model=model, year=year)
    return response_base.success(request=request, data=data)


@router.get('/favorites', summary='Mes véhicules favoris', dependencies=[DependsJwtAuth])
async def list_favorites(request: Request) -> ResponseModel:
    return response_base.success(request=request, data=await vehicle_service.favorites(user=request.user))


@router.get('/{pk}', summary="Détail d'un véhicule, avec le résumé public de son inspection")
async def get_vehicle(request: Request, pk: Annotated[int, Path()]) -> ResponseModel:
    data = await vehicle_service.get_vehicle(pk=pk, viewer=viewer(request))
    return response_base.success(request=request, data=data)


@router.put('/{pk}/favorite', summary='Ajouter ou retirer des favoris', dependencies=[DependsJwtAuth])
async def set_favorite(request: Request, pk: Annotated[int, Path()], obj: FavoriteParam) -> ResponseModel:
    data = await vehicle_service.set_favorite(pk=pk, user=request.user, obj=obj)
    return response_base.success(request=request, data=data)
