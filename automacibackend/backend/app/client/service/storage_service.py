"""Stockage des fichiers AutomaCI dans MinIO.

Deux espaces distincts :
- les fichiers PUBLICS (photos), servis par ``GET /api/v1/media/...`` ;
- les fichiers PRIVÉS (pièces justificatives, documents), dans un bucket sans
  aucune politique de lecture : ils ne sortent que par une route authentifiée
  qui vérifie les droits de l'appelant.

L'extension annoncée ne prouve rien : la signature réelle du fichier est
contrôlée avant tout stockage. Les clés sont générées par le serveur
(``<dossier>/<id>/<uuid>.<ext>``), jamais dérivées du nom envoyé.
"""
import hashlib
import io
import re
import uuid

from anyio import to_thread

from backend.common.exception import errors
from backend.core.conf import settings

_SIGNATURES = {
    'pdf': (b'%PDF-',),
    'jpg': (b'\xff\xd8\xff',),
    'png': (b'\x89PNG\r\n\x1a\n',),
    'webp': (b'RIFF',),
}
_CONTENT_TYPES = {'pdf': 'application/pdf', 'jpg': 'image/jpeg', 'png': 'image/png', 'webp': 'image/webp'}
PHOTO_TYPES = ('jpg', 'png', 'webp')
DOCUMENT_TYPES = ('pdf', 'jpg', 'png')
# Pièces privées d'AutomaCI (documents du véhicule, KYC) et rapports.
PIECE_TYPES = ('pdf', 'jpg', 'png', 'webp')
PDF_ONLY = ('pdf',)

_FOLDER_RE = re.compile(r'^[a-z][a-z0-9_]{1,39}$')


def sniff(content: bytes) -> str | None:
    """Type réel du fichier d'après ses premiers octets."""
    for ext, signatures in _SIGNATURES.items():
        if any(content.startswith(sig) for sig in signatures):
            if ext == 'webp' and content[8:12] != b'WEBP':
                continue
            return ext
    return None


def _client():
    from backend.common.cloud_storage import mstorage  # se connecte à MinIO à l'import

    return mstorage.client


def _ensure_private_bucket() -> None:
    client = _client()
    if not client.bucket_exists(settings.MINIO_PRIVATE_BUCKET_NAME):
        client.make_bucket(settings.MINIO_PRIVATE_BUCKET_NAME)  # aucune politique : privé


def _put(bucket: str, key: str, content: bytes, content_type: str) -> None:
    if bucket == settings.MINIO_PRIVATE_BUCKET_NAME:
        _ensure_private_bucket()
    _client().put_object(
        bucket_name=bucket, object_name=key, data=io.BytesIO(content),
        length=len(content), content_type=content_type,
    )


def _get(bucket: str, key: str) -> bytes:
    response = _client().get_object(bucket, key)
    try:
        return response.read()
    finally:
        response.close()
        response.release_conn()


def _remove(bucket: str, key: str) -> None:
    _client().remove_object(bucket, key)


def _key(folder: str, owner_id: int, ext: str) -> str:
    if not _FOLDER_RE.match(folder):
        raise ValueError(f'Dossier de stockage invalide : {folder!r}')
    return f'{folder}/{int(owner_id)}/{uuid.uuid4().hex}.{ext}'


async def read_upload(
    file, allowed: tuple[str, ...], label: str, max_bytes: int | None = None
) -> tuple[bytes, str]:
    """Lit un envoi borné en taille et renvoie (contenu, type réel)."""
    limit = max_bytes or settings.UPLOAD_MAX_BYTES
    content = await file.read(limit + 1)
    if len(content) > limit:
        raise errors.ForbiddenError(msg=f'Fichier trop volumineux ({max(1, limit // (1024 * 1024))} Mo maximum).')
    if not content:
        raise errors.ForbiddenError(msg='Le fichier est vide.')
    ext = sniff(content)
    if ext not in allowed:
        raise errors.ForbiddenError(msg=f'Format non accepté. Envoyez {label}.')
    return content, ext


def sha256_hex(content: bytes) -> str:
    """Empreinte d'une pièce archivée (preuve d'intégrité)."""
    return hashlib.sha256(content).hexdigest()


def ext_of(key: str) -> str:
    """Extension d'une clé générée par le serveur."""
    return key.rsplit('.', 1)[-1] if '.' in key else ''


async def store_public(folder: str, owner_id: int, content: bytes, ext: str) -> str:
    """Enregistre un fichier public et renvoie sa clé (à stocker en base)."""
    key = _key(folder, owner_id, ext)
    await to_thread.run_sync(_put, settings.MINIO_BUCKET_NAME, key, content, _CONTENT_TYPES[ext])
    return key


async def store_private(folder: str, owner_id: int, content: bytes, ext: str) -> str:
    """Enregistre un fichier privé et renvoie sa clé (jamais renvoyée au client)."""
    key = _key(folder, owner_id, ext)
    await to_thread.run_sync(_put, settings.MINIO_PRIVATE_BUCKET_NAME, key, content, _CONTENT_TYPES[ext])
    return key


async def load_public(key: str) -> bytes:
    return await to_thread.run_sync(_get, settings.MINIO_BUCKET_NAME, key)


async def load_private(key: str) -> bytes:
    return await to_thread.run_sync(_get, settings.MINIO_PRIVATE_BUCKET_NAME, key)


async def delete_public(key: str) -> None:
    try:
        await to_thread.run_sync(_remove, settings.MINIO_BUCKET_NAME, key)
    except Exception:  # noqa: BLE001 - un fichier orphelin ne doit pas bloquer la suppression
        pass


async def delete_private(key: str) -> None:
    try:
        await to_thread.run_sync(_remove, settings.MINIO_PRIVATE_BUCKET_NAME, key)
    except Exception:  # noqa: BLE001
        pass


def media_path(key: str) -> str:
    """Chemin public d'un fichier : à préfixer par l'origine côté client."""
    return f'{settings.FASTAPI_API_V1_PATH}/media/{key}'


def content_type_for(ext: str) -> str:
    return _CONTENT_TYPES.get(ext, 'application/octet-stream')
