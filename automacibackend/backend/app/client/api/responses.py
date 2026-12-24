"""Outils communs aux routes du domaine (hors du dossier v1 : pas de routeur ici)."""
from fastapi import Request, Response


def viewer(request: Request):
    """Utilisateur connecté, ou None pour un visiteur (routes publiques personnalisables)."""
    return request.user if request.auth and request.auth.scopes else None


def private_file(content: bytes, content_type: str, name: str) -> Response:
    """Fichier privé : flux binaire sans enveloppe, jamais mis en cache."""
    ext = {'application/pdf': 'pdf', 'image/jpeg': 'jpg', 'image/png': 'png', 'image/webp': 'webp'}.get(content_type)
    filename = f'{name}.{ext}' if ext else name
    return Response(
        content=content, media_type=content_type,
        headers={
            'Content-Disposition': f'inline; filename="{filename}"',
            'Cache-Control': 'no-store',
            'X-Content-Type-Options': 'nosniff',
        },
    )
