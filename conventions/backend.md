# Conventions backend (héritées d'EstoraCI)

Dossier : `<slug>backend/backend/`. FastAPI, SQLAlchemy 2 asynchrone, PostgreSQL, Redis, MinIO, Alembic, uv.
Exemples complets à lire avant d'écrire : `D:/agentsys/references/estora-backend/` et `references/foody-backend/`.

## Une ressource = cinq fichiers, toujours dans cet ordre

| Couche | Fichier | Rôle |
|---|---|---|
| Modèle | `backend/models/<nom>.py` | Table. Hérite de `Base`, clé `id: Mapped[id_key]`, `created_time` / `updated_time` fournis. Importé automatiquement. |
| Accès | `backend/crud/crud_<nom>.py` | Requêtes SQL uniquement. Classe + singleton `<nom>_dao`. Reçoit la session en argument. |
| Schémas | `backend/app/client/schema/<nom>.py` | `SchemaBase`. `Create<Nom>Param`, `Update<Nom>Param`, `Get<Nom>Detail`. |
| Service | `backend/app/client/service/<nom>_service.py` | Règles métier, droits, transactions (`async_db_session`). Lève `errors.*`. |
| Routes | `backend/app/client/api/v1/<nom>.py` | `router = APIRouter()`. Découvert automatiquement. Aucune logique : appelle le service. |

Le back-office métier suit les parents : un routeur dans `backend/app/client/api/v1/backoffice.py`, `APIRouter(prefix='/backoffice', dependencies=[DependsAdmin])`, donc servi sous `/api/v1/backoffice/...`. L'application `admin` (`/admin/api/v1`) reste réservée à la gestion technique héritée (utilisateurs, rôles, journaux).

## Règles

- Réponse : toujours `response_base.success(request=request, data=...)` → enveloppe `{code, msg, data}`.
- Erreurs : `errors.NotFoundError(msg=...)`, `ForbiddenError`, `AuthorizationError`, `RequestError`. Messages en français, lisibles par l'utilisateur final.
- Authentification : `DependsJwtAuth` ; l'utilisateur est `request.user`. Rôles : `require_roles(Role.X)` dans `common/security/permissions.py`.
- Énumérations : `StrEnum` dans `backend/common/enums.py`, bloc « Domaine ». Les valeurs sont le contrat avec le mobile et le web.
- Réglages métier : bloc « Domaine » de `backend/core/conf.py`, repris dans `.env.template`, `compose.image.yml` et `.env.prod.template`.
- Fichiers : `storage_service.store_public(folder, owner_id, content, ext)` ; URL servie par `/api/v1/media/...`.
- Limitation de débit (`RateLimiter`) sur toute route publique qui écrit.
- Données de démonstration : `backend/seed.py`, idempotent. Il doit rendre l'application utilisable dès le premier lancement.
- Argent : entiers (FCFA), jamais de flottants. Dates : `timezone.now()`.
- Un modèle nouveau ou modifié = une migration : `agentsys migrate <slug> "message"`. Ne jamais écrire une migration à la main, ne jamais modifier une migration déjà livrée.
- Nouvelle dépendance : `pyproject.toml` puis `agentsys lock <slug> --part backend`.

## Interdits

- Logique métier dans une route ou dans un DAO.
- Renvoyer un modèle SQLAlchemy brut : passer par un schéma `Get...Detail`.
- Secret avec une valeur par défaut utilisable en production.
- Toucher à `core/`, `middleware/`, `common/` (hors blocs « Domaine »), à l'authentification WhatsApp.
