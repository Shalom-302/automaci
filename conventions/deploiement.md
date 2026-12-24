# Chaîne de livraison (héritée de FOODY, EstoraCI et KaaOps)

```
main ──push──> GitHub            (développement)
prod ──push──> GitHub Actions ──> ghcr.io/<owner>/<repo>      (API)
                                  ghcr.io/<owner>/<repo>-web  (web)
VPS : AgentSysOps tire les images, remplace sans coupure, Traefik sert https://<domaine>
```

- `agentsys ship <slug>` : commit, dépôt GitHub privé, push `main` puis `main:prod`. Le push sur `prod` construit les deux images (`.github/workflows/build.yml`).
- `agentsys deploy <slug>` : génère `.env.prod` (secrets aléatoires, jamais versionné), copie `compose.image.yml` et `.env.prod` sur le VPS, puis `agentsysops deploy`.
- Un seul domaine public, sur le service `web` (port 3000). Le web relaie `/api/v1` et `/admin/api/v1` vers l'API par le réseau interne. Le mobile de production appelle `https://<domaine>/api/v1`.
- Au démarrage, l'API applique `alembic upgrade head`. Si la migration échoue, le nouveau conteneur n'est jamais mis en service et l'ancien continue.
- Retour arrière : `agentsys ops rollback <slug>` (images seulement ; le schéma n'est pas ramené en arrière).
- Sauvegardes : `agentsys ops backup <slug>` ; quotidiennes après `agentsys ops cron`.
- Tout réglage ajouté au backend doit apparaître à trois endroits : `backend/core/conf.py`, `compose.image.yml` (service `api`), `.env.prod.template`.
- Livrables mobiles : `agentsys apk <slug>` → `livrables/apk/` (démonstration hors ligne + production).
