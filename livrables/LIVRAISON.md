# AutomaCI — compte rendu de livraison

Engendré par AgentSys le 24/12/2026 à partir de `CAHIER_DES_CHARGES.md`. Le détail de ce qui a été
construit est dans `CONTRAT.md` (rôles, entités, routes, écrans, hypothèses).

## Ce qui est livré

| Partie | Contenu |
|---|---|
| API (`automacibackend/`) | FastAPI : catalogue, cote, favoris, alertes, essais, inspections Automa Check (grille 120 points, rapport, certification), dossier de cession avec acte PDF, espace collaborateur (KYC, véhicules, pièces archivées avec SHA-256), espace garage, back-office |
| Web (`automaciweb/`) | Vitrine référencable (accueil, catalogue, fiche véhicule avec aperçu WhatsApp, cote, comment ça marche) et back-office (KYC, véhicules, garages, inspections, ventes) |
| Mobile (`automacimobile/`) | Application Flutter : 14 écrans, trois parcours (acheteur, collaborateur, garage), mode démonstration hors ligne |
| APK (`livrables/apk/`) | `…-demo.apk` (hors ligne, données fictives) et `…-prod.apk` (branché sur https://automaci.kortex.sbs) |

Périmètre : V1 Automa Market + V2 Automa Check & Cote. V3 et V4 : un écran d'aperçu.

## Règles d'or du cahier, tenues par le serveur

1. Seul un garage agréé pose un score ou un badge. L'administration ne déclare qu'un dossier « complet » ;
   un administrateur ne peut ni se déclarer garage ni certifier. Le badge tombe si l'identité du véhicule change.
2. Aucun prix de vente ne transite par AutomaCI. Au-delà de 5 000 000 FCFA, le séquestre est obligatoire.
3. Chaque pièce privée est archivée avec son empreinte SHA-256, son auteur, sa date et sa position ;
   aucune route ne la modifie ni ne la supprime.

## Ce qui a été vérifié

- API démarrée pour de vrai (PostgreSQL, Redis, MinIO), migrations et jeu de démonstration appliqués.
- 76 contrôles de parcours joués contre cette API (`tests/parcours_api.py`) : tous passent.
- Tous les chemins appelés par le mobile et par le web existent dans l'API.
- Mobile : analyse statique sans avertissement, tests unitaires et d'écran au vert.
- Web : types et build de production.
- Relecture indépendante contre le cahier ; ses écarts bloquants et importants ont été corrigés.

## Ce qui n'a pas été vérifié

- L'application sur un vrai téléphone (sélecteur de fichiers, position GPS, ouverture de WhatsApp, enregistrement des PDF).
- Le back-office dans un navigateur, à la main.
- L'envoi réel des messages WhatsApp (codes de connexion, alertes).
- La lisibilité de l'acte de cession PDF dans un lecteur.

## Hors périmètre et hypothèses à relire

Voir `CONTRAT.md`, sections 1 et 11. Les principales : le vendeur est toujours un collaborateur ; le forfait
d'inspection (35 000 FCFA) se paie hors application et l'administration confirme ; commission de 2,5 % ;
la grille 120 points est à faire valider par un garage ; pas de notifications push ; l'acte se signe à la main ;
l'APK est signé avec une clé de test (à remplacer avant le Play Store).

## Comptes de démonstration (mode démonstration et base de développement)

| Numéro | Rôle |
|---|---|
| 07 00 00 00 01 | Administrateur |
| 07 00 00 00 02 | Awa Koné, acheteuse |
| 07 00 00 00 03 | Parc Auto Riviera, collaborateur |
| 07 00 00 00 04 | Koffi Yao, collaborateur en attente de KYC |
| 07 00 00 00 05 | Garage Expert Marcory |
| 07 00 00 00 06 | Centre Diag Cocody |

En production la base démarre vide : le premier administrateur est le numéro mis dans `ADMIN_PHONES`.

## Commandes

```
python D:\agentsys\agentsys.py check automaci --smoke     # tout revérifier
python D:\agentsys\agentsys.py migrate automaci "message" # après un changement de modèle
python D:\agentsys\agentsys.py apk automaci               # reconstruire les APK
python D:\agentsys\agentsys.py ship automaci              # pousser, construire les images
python D:\agentsys\agentsys.py deploy automaci            # mettre en ligne
python D:\agentsys\agentsys.py ops logs automaci api      # journaux de production
```
