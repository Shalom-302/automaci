# AutomaCI : règles de travail

Projet engendré par AgentSys. Il hérite des conventions d'EstoraCI (backend,
mobile) et de FOODY (web, chaîne GHCR + Dokploy). Les suivre à la lettre :
un fichier qui s'en écarte casse la découverte automatique ou le déploiement.

## À lire d'abord

1. `CAHIER_DES_CHARGES.md` : ce que le produit doit faire.
2. `CONTRAT.md` : entités, rôles, routes et écrans partagés par les trois parties.
   Toute évolution commence par ce fichier, puis backend, puis web et mobile.
3. `conventions/` : une fiche par couche (backend, mobile, web, déploiement).

## Règles qui ne se négocient pas

- **Le backend est la source de vérité.** Web et mobile reflètent ses schémas
  (`automacibackend/backend/app/client/schema/`) ; aucune règle métier n'existe
  seulement côté client.
- **Enveloppe.** Toute réponse JSON est `{code, msg, data}` via `response_base`.
  `msg` est une phrase en français affichable telle quelle.
- **Montants** en entiers (FCFA), **identifiants** entiers, **dates** en UTC.
- **Connexion** par numéro WhatsApp + code. Pas de mot de passe côté client.
- **Rôles** : `user` par défaut, `admin` pour le back-office, plus ceux du
  contrat. Le serveur vérifie les rôles ; les clients ne font que masquer.
- **Migrations** : jamais de schéma modifié à la main en production. Après un
  changement de modèle : `agentsys migrate automaci "message"`.
- **Textes d'interface en français**, code et identifiants en anglais.
- Rien n'est « terminé » tant que `agentsys check automaci` ne passe pas.

## Commandes

```bash
python D:/agentsys/agentsys.py check automaci            # vérifie les trois parties
python D:/agentsys/agentsys.py migrate automaci "msg"    # migration Alembic
python D:/agentsys/agentsys.py apk automaci              # APK démo + prod
python D:/agentsys/agentsys.py ship automaci             # git + GitHub + branche prod
python D:/agentsys/agentsys.py deploy automaci           # Dokploy
```
