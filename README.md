# AutomaCI

Achetez, vendez et faites inspecter votre véhicule en confiance.

Engendré par **AgentSys** à partir de `CAHIER_DES_CHARGES.md`, sur le socle
commun à EstoraCI et FOODY.

| Dossier | Rôle | Pile |
|---|---|---|
| `automacibackend/` | API | FastAPI, SQLAlchemy async, PostgreSQL, Redis, MinIO |
| `automaciweb/` | Site et back-office | Next.js 15, Tailwind 4, React Query, Zustand |
| `automacimobile/` | Application | Flutter, Clean Architecture, Riverpod, Dio |

`CONTRAT.md` décrit ce que les trois parties partagent : entités, rôles,
routes, écrans. C'est le premier fichier à lire avant de modifier quoi que ce soit.

## Lancer en local

```bash
# 1. API + PostgreSQL + Redis + MinIO (http://localhost:8703)
cd automacibackend && ./docker-run.sh up

# 2. Site web (http://localhost:3000), relais /api/v1 vers l'API
cd automaciweb && cp .env.example .env.local && yarn install && yarn dev

# 3. Application mobile, données simulées (aucun backend requis)
cd automacimobile && flutter pub get && flutter run
#    … ou branchée sur l'API locale (émulateur Android)
flutter run --dart-define=USE_MOCK=false
```

Connexion : numéro WhatsApp + code. En développement le code est écrit dans le
journal de l'API (`./docker-run.sh api-logs`). Comptes de démonstration :
`07 00 00 00 01` (admin), `07 00 00 00 02` (utilisateur), et les suivants selon
`automacibackend/backend/seed.py`.

## Mettre en production

| Branche | Rôle |
|---|---|
| `main` | Développement. Aucun déploiement. |
| `prod` | Production. Chaque push déclenche `.github/workflows/build.yml`, qui publie `ghcr.io/shalom-302/automaci:latest` et `…-web:latest`. |

1. `git push origin main:prod` : GitHub Actions construit et pousse les deux images.
2. Dans Dokploy : service Compose avec `compose.image.yml`, variables de
   `.env.prod.template`, domaine `automaci.kortex.sbs` vers le service `web`, port 3000.
3. Déployer. `agentsys deploy automaci` fait les étapes 2 et 3 par l'API Dokploy.

L'APK de production se construit avec :

```bash
cd automacimobile
flutter build apk --release --dart-define=USE_MOCK=false --dart-define=API_BASE_URL=https://automaci.kortex.sbs/api/v1
```
