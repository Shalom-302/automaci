from fastapi import Depends, Request

from backend.common.enums import Role
from backend.common.exception.errors import AuthorizationError, TokenError
from backend.common.security.jwt import DependsJwtAuth


def role_names(user) -> set[str]:
    """Noms des rôles actifs d'un utilisateur (objet du JWT ou modèle)."""
    names = set()
    for role in getattr(user, 'roles', None) or []:
        if getattr(role, 'status', 1):
            names.add(getattr(role, 'name', role))
    return names


def has_role(user, *roles: Role | str) -> bool:
    """Vrai si l'utilisateur porte au moins un des rôles (l'admin n'est PAS implicite)."""
    wanted = {r.value if isinstance(r, Role) else r for r in roles}
    return bool(role_names(user) & wanted)


def is_admin(user) -> bool:
    return Role.ADMIN.value in role_names(user)


async def admin_verify(request: Request, _token: str = DependsJwtAuth) -> None:
    """Back-office : un utilisateur connecté qui porte le rôle ``admin``."""
    if not request.auth.scopes:
        raise TokenError
    if not is_admin(request.user):
        raise AuthorizationError(msg='Accès réservé à l’administration AutomaCI.')


def require_roles(*roles: Role, message: str = 'Vous n’avez pas accès à cet espace.'):
    """Fabrique une dépendance de route réservée à certains rôles (admin toujours admis).

    Usage ::

        DependsSeller = require_roles(Role.SELLER, message='Accès réservé aux vendeurs.')

        @router.post('', dependencies=[DependsSeller])
    """

    async def _verify(request: Request, _token: str = DependsJwtAuth) -> None:
        if not request.auth.scopes:
            raise TokenError
        if not (is_admin(request.user) or has_role(request.user, *roles)):
            raise AuthorizationError(msg=message)

    return Depends(_verify)


DependsAdmin = Depends(admin_verify)

# Dépendances par rôle du domaine : une ligne par espace réservé du cahier des charges.
DependsCollaborator = require_roles(Role.COLLABORATOR, message='Accès réservé aux collaborateurs AutomaCI.')
DependsGarage = require_roles(Role.GARAGE, message='Accès réservé aux garages agréés AutomaCI.')
