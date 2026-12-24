# Contrat d'AutomaCI

Source de vérité partagée par le backend, le mobile et le web. Écrit AVANT le code,
à partir de `CAHIER_DES_CHARGES.md`. Qui s'en écarte le corrige ici d'abord.

Parenté directe : le cahier dit « architecture calquée sur le modèle EstoraCI ». La correspondance
avec `D:/agentsys/references/estora-*` est donc presque terme à terme :
bien → véhicule, justificatif → pièce du véhicule, visite → essai, dossier/commission → vente/commission.
En plus : garages partenaires, inspections Automa Check, cote.

## 1. Produit

- Promesse : acheter, vendre et faire inspecter un véhicule en confiance en Côte d'Ivoire.
- Périmètre de cette version : **V1 Automa Market + V2 Automa Check & Cote** (section 04 du cahier).
- Règles d'or (à faire respecter par le serveur, pas seulement par l'interface) :
  1. AutomaCI ne certifie jamais l'état mécanique : l'administration ne peut que déclarer un dossier
     « complet » (lisibilité, complétude). Le score, le badge et le rapport ne viennent que d'un garage agréé.
  2. Non-custodial : aucun prix de vente ne transite par AutomaCI. Une vente enregistre seulement le mode
     de paiement déclaré. Au-delà de 5 000 000 FCFA, le mode `sequestre` est obligatoire.
  3. Preuves immuables : toute pièce privée (document, rapport) est stockée dans le bucket privé avec
     son SHA-256, l'auteur, la position GPS et l'horodatage UTC. Aucune route ne modifie ni ne supprime
     une pièce archivée ; une correction est une nouvelle pièce.
- Hors périmètre de cette version (dit explicitement) :
  - V3 Rent & VTC et V4 Care & Fin : un seul écran mobile d'aperçu, statique.
  - Paiement en ligne du forfait d'inspection (Wave, CinetPay, PayDunya) : l'acheteur commande, paie
    hors application, l'administration confirme le paiement.
  - Notifications push Firebase, décodage VIN par API externe, signature électronique qualifiée,
    Object Lock natif du bucket (réglage d'infrastructure ; l'immuabilité est tenue par l'application).
  - Base locale SQLite avec synchronisation : remplacée par un brouillon local unique du formulaire
    d'ajout de véhicule (voir écran M9).
  - Vidéo moteur tournant : champ `video_url` (lien), pas de téléversement vidéo.

## 2. Rôles

Un utilisateur porte un ou plusieurs rôles (table `role` héritée). Ajouter à `Role` dans `common/enums.py`.

| Rôle (valeur d'API) | Libellé | Peut faire |
|---|---|---|
| `user` | Acheteur | chercher, favoris, alertes, demander un essai, commander une inspection, ouvrir un dossier de cession |
| `collaborator` | Collaborateur | tout `user` + soumettre et suivre ses véhicules, ses essais, ses commissions. Attribué par l'administration quand le KYC est approuvé |
| `garage` | Garage agréé | tout `user` + voir ses missions, saisir la grille, déposer le rapport. Attribué par l'administration à la création du garage |
| `admin` | Administrateur | back-office |

Dépendances à créer dans `permissions.py` : `DependsCollaborator`, `DependsGarage`.

## 3. Énumérations

Valeurs d'API en minuscules sans accent ; libellés français côté mobile et web.

| Nom | Valeurs d'API → libellés |
|---|---|
| `FuelType` | `essence` Essence, `diesel` Diesel, `hybride` Hybride, `electrique` Électrique |
| `Transmission` | `automatique` Automatique, `manuelle` Manuelle |
| `VehicleOrigin` | `local` Vendu en Côte d'Ivoire, `importe` Importé |
| `VehicleStatus` | `brouillon` Brouillon, `soumis` En contrôle, `complet` Dossier complet, `publie` Publié, `rejete` À corriger, `vendu` Vendu |
| `VehicleDocumentKind` | `carte_grise` Carte grise, `douane` Déclaration en douane, `visite_technique` Visite technique, `assurance` Assurance, `vin_photo` Photo du numéro de châssis, `cni_proprietaire` Pièce du propriétaire, `mandat` Mandat de vente |
| `CollaboratorKind` | `independant` Démarcheur indépendant, `parc` Parc automobile |
| `KycStatus` | `en_attente` En attente, `approuve` Approuvé, `rejete` Rejeté |
| `KycDocumentKind` | `piece_identite` CNI ou passeport, `selfie` Selfie, `rccm` RCCM, `dfe` DFE |
| `TestDriveKind` | `essai` Essai routier, `video_whatsapp` Visite vidéo WhatsApp |
| `TestDriveStatus` | `demande` Demandé, `confirme` Confirmé, `effectue` Effectué, `annule` Annulé |
| `InspectionStatus` | `commandee` Commandée, `payee` Paiement confirmé, `assignee` Garage désigné, `en_cours` Au garage, `rapport_depose` Rapport déposé, `certifiee` Certifiée, `annulee` Annulée |
| `PointResult` | `ok` Conforme, `a_surveiller` À surveiller, `defaut` Défaut, `non_verifie` Non vérifié |
| `SaleStatus` | `ouverte` Ouverte, `conclue` Conclue, `annulee` Annulée |
| `PaymentMethod` | `virement` Virement bancaire, `cheque_banque` Chèque de banque certifié, `sequestre` Compte séquestre |
| `CommissionStatus` | `estimee` Estimée, `validee` Validée, `payee` Payée |

Communes proposées (liste côté clients, champ libre côté serveur) : Cocody, Marcory, Yopougon, Koumassi,
Plateau, Treichville, Abobo, Adjamé, Port-Bouët, Bingerville, Bouaké, Yamoussoukro, San-Pédro.
Marques proposées : Toyota, Hyundai, Kia, Mercedes, Peugeot, Suzuki, Nissan, Honda, Renault, Ford, BMW, Volkswagen, Mitsubishi, Mazda.

## 4. Entités

Montants : entiers FCFA. Toutes les tables ont `id`, `created_time`, `updated_time`.

**CollaboratorProfile** (`collaborator_profile`) — un par utilisateur.
`user_id` (unique), `kind` CollaboratorKind, `business_name` (obligatoire si `parc`), `zone`, `whatsapp`,
`kyc_status` (défaut `en_attente`), `kyc_note` (motif de rejet), `charter_accepted_at` (obligatoire à la demande),
`reviewed_by_id`, `reviewed_at`.

**KycDocument** (`kyc_document`) — pièce privée. `profile_id`, `kind` KycDocumentKind, `storage_key`, `sha256`, `uploaded_at`.
Demande complète si : `independant` → `piece_identite` + `selfie` ; `parc` → `rccm` + `dfe` + `piece_identite`.

**Garage** (`garage`) — partenaire agréé. `user_id` (unique, compte qui se connecte), `name`, `commune`, `address`,
`phone`, `latitude`, `longitude`, `is_active` (défaut vrai), `approved_at`.

**Vehicle** (`vehicle`).
`owner_id` (collaborateur), `brand`, `model`, `year` (1980..année courante+1), `fuel`, `transmission`,
`mileage_km` (≥0), `price` (>0), `commune`, `quartier?`, `origin`, `color?`, `description?`, `vin?` (17 caractères,
majuscules, unique s'il est renseigné), `photos` (liste de clés publiques, 4 minimum pour soumettre, 12 max),
`video_url?`, `latitude?`, `longitude?`, `status` (défaut `brouillon`), `review_note?`, `reviewed_by_id?`,
`reviewed_at?`, `published_at?`, `is_featured` (« Top Parc », posé par l'admin), puis les champs dénormalisés
de la dernière inspection certifiée : `inspection_score?` (0..100), `inspected_by?` (nom du garage),
`inspected_at?`, `vin_verified` (bool), `customs_verified` (bool).
`is_inspected` (calculé) = `inspection_score` non nul.

Transitions de `status` :
- collaborateur : `brouillon`/`rejete` → `soumis` (exige 4 photos + toutes les pièces obligatoires :
  `carte_grise`, `visite_technique`, `assurance`, `vin_photo`, `cni_proprietaire`, `mandat`, plus `douane` si `origin=importe`) ;
- admin : `soumis` → `complet` → `publie`, ou `soumis`/`complet` → `rejete` (note obligatoire) ; `publie` → `rejete` (retrait) ;
- système : `publie` → `vendu` quand une vente est conclue.
Un véhicule n'est modifiable par son propriétaire qu'en `brouillon` ou `rejete`. Seuls les `publie` (et `vendu`,
en lecture par lien direct) sont visibles du public.

**VehicleDocument** (`vehicle_document`) — pièce privée, immuable.
`vehicle_id`, `kind`, `storage_key`, `sha256`, `uploaded_by_id`, `latitude?`, `longitude?`, `uploaded_at` (UTC), `original_name?`.
Lisible par : propriétaire, admin, garage affecté à une inspection de ce véhicule. Jamais par le public.
Formats acceptés : jpg, png, webp, pdf ; 10 Mo max.

**Favorite** (`vehicle_favorite`) : `user_id`, `vehicle_id`, unique ensemble.

**SearchAlert** (`search_alert`) — alerte d'arrivage. `user_id`, `brand?`, `model?`, `max_price?`, `commune?`,
`inspected_only` (bool), `is_active`. À la publication d'un véhicule qui correspond, envoi d'un message WhatsApp
(passerelle héritée, au mieux : un échec d'envoi ne bloque pas la publication). 5 alertes max par utilisateur.

**TestDrive** (`test_drive`). `vehicle_id`, `buyer_id`, `kind`, `scheduled_at` (futur), `note?`, `status` (défaut `demande`),
`cancel_reason?`. Un acheteur ne peut avoir qu'une demande active (`demande`/`confirme`) par véhicule.
Le collaborateur propriétaire confirme, marque effectué ou annule ; l'acheteur peut annuler tant que ce n'est pas effectué.
Ne peut porter que sur un véhicule `publie`. Sert de preuve d'antériorité pour la commission.

**Inspection** (`inspection`) — Automa Check.
`vehicle_id`, `buyer_id`, `garage_id?`, `price` (forfait, réglage `INSPECTION_PRICE`), `status`, `payment_reference?`,
`paid_at?`, `assigned_at?`, `started_at?`, `report_at?`, `certified_at?`,
`grid` (JSON, voir ci-dessous), `score?` (0..100), `obd_codes` (liste de chaînes), `real_mileage_km?`,
`vin_verified` (bool), `customs_verified` (bool), `summary?` (avis du garage),
`report_key?` (PDF privé), `report_sha256?`.

Déroulé :
1. acheteur commande (`commandee`) sur un véhicule `publie` ; une seule inspection active par acheteur et par véhicule ;
2. admin confirme le paiement (`payee`, `payment_reference` obligatoire) ;
3. affectation : automatique au garage actif le plus proche du véhicule (distance sur latitude/longitude, sinon même
   commune, sinon premier actif), modifiable par l'admin (`assignee`) ;
4. garage démarre (`en_cours`), saisit la grille (enregistrable plusieurs fois), puis dépose le rapport PDF (`rapport_depose`) ;
5. garage signe (`certifiee`) : exige une grille où aucun point n'est `non_verifie`, score calculé,
   rapport déposé. Reporte score, garage, date, `vin_verified`, `customs_verified` sur le véhicule.
Après `certifiee`, plus rien n'est modifiable. `annulee` possible par l'acheteur avant `payee`, par l'admin avant `en_cours`.

Grille (120 points) : `GET /inspections/grid-template` renvoie 8 rubriques de 15 points
(`moteur`, `boite_transmission`, `chassis_carrosserie`, `peinture`, `trains_roulants_freinage`, `electronique_obd`,
`habitacle`, `documents_identification`), sous la forme `[{key, label, points: [{code, label}]}]`. La grille enregistrée est
`{code: {result: PointResult, note?: str}}`. Score = arrondi de 100 × (ok + 0,5 × a_surveiller) / 120.
Le modèle de grille vit dans un seul fichier côté backend ; les clients ne le dupliquent pas.

**Sale** (`sale`) — dossier de cession.
`vehicle_id`, `buyer_id`, `collaborator_id` (propriétaire du véhicule), `agreed_price` (>0), `payment_method`,
`status` (défaut `ouverte`), `buyer_full_name`, `buyer_id_number`, `seller_full_name?`, `seller_id_number?`,
`concluded_at?`, `deed_key?` (acte de cession PDF privé), `deed_sha256?`,
`commission_rate` (réglage `COMMISSION_RATE_PERCENT`, figé à l'ouverture), `commission_amount`, `commission_status` (défaut `estimee`).
Règles : `agreed_price` > 5 000 000 → `payment_method` doit être `sequestre`. Ouverte par l'acheteur sur un véhicule `publie` ;
une seule vente `ouverte` par véhicule. Le collaborateur complète l'identité du vendeur puis conclut : génération de l'acte
de cession PDF (identités, véhicule, VIN, prix, mode de paiement, mention non-custodial), archivage privé avec SHA-256,
véhicule → `vendu`. L'admin valide puis marque payée la commission.

**Cote** (pas de table) : estimation à partir des ventes conclues et des véhicules publiés de même marque et modèle,
année ± 2 : `{count, low, median, high}` en FCFA ; `count < 3` → `{count, low: null, median: null, high: null}`.

## 5. API client (`/api/v1`)

Enveloppe `{code, msg, data}`. Listes paginées : `{items, total, page, size}` avec `?page=1&size=20`.
« Détail véhicule » = tous les champs de Vehicle + `owner {id, full_name, business_name, whatsapp, kyc_status}` +
`is_favorite` (si connecté) + `is_inspected`. Les photos sont des clés à passer par `/media/...`.

| Méthode | Chemin | Accès | Corps / paramètres | Réponse (`data`) | Règles |
|---|---|---|---|---|---|
| GET | `/vehicles` | public | `brand, model, year_min, year_max, fuel, transmission, mileage_max, price_min, price_max, commune, inspected_only, q, sort (recent\|price_asc\|price_desc), page, size` | page de véhicules | uniquement `publie` ; les `is_featured` d'abord à tri égal |
| GET | `/vehicles/brands` | public | | `[{brand, count}]` | véhicules publiés |
| GET | `/vehicles/cote` | public | `brand, model, year` | cote | |
| GET | `/vehicles/favorites` | connecté | | liste de véhicules | |
| GET | `/vehicles/{id}` | public | | détail véhicule + `inspection` résumé public (si certifiée : score, garage, date, vin_verified, customs_verified, report_sha256, `sections: [{key, label, score}]`) sinon `null` | 404 si ni `publie` ni `vendu`, sauf propriétaire/admin |
| PUT | `/vehicles/{id}/favorite` | connecté | `{favorite: bool}` | `{is_favorite}` | |
| GET | `/alerts` | connecté | | liste d'alertes | |
| POST | `/alerts` | connecté | champs SearchAlert | alerte | 5 max |
| DELETE | `/alerts/{id}` | connecté | | null | propriétaire |
| POST | `/test-drives` | connecté | `{vehicle_id, kind, scheduled_at, note?}` | essai | règles TestDrive |
| GET | `/test-drives/mine` | connecté | | essais de l'acheteur (avec véhicule résumé) | |
| PUT | `/test-drives/{id}/cancel` | connecté | `{reason?}` | essai | acheteur ou collaborateur propriétaire ; 404 pour tout autre compte |
| GET | `/inspections/grid-template` | public | | rubriques et points | |
| POST | `/inspections` | connecté | `{vehicle_id}` | inspection | règles Inspection |
| GET | `/inspections/mine` | connecté | | inspections de l'acheteur | |
| GET | `/inspections/{id}` | acheteur, garage affecté, propriétaire du véhicule, admin | | inspection complète + `timeline` + véhicule résumé | la grille détaillée n'est visible qu'à partir de `certifiee` pour l'acheteur |
| PUT | `/inspections/{id}/cancel` | acheteur | | inspection | avant `payee` |
| GET | `/inspections/{id}/report` | garage affecté et admin dès `rapport_depose` ; acheteur et propriétaire du véhicule à partir de `certifiee` | | fichier PDF | flux binaire, pas d'enveloppe ; 404 avant |
| POST | `/sales` | connecté | `{vehicle_id, agreed_price, payment_method, buyer_full_name, buyer_id_number}` | vente | règles Sale |
| GET | `/sales/mine` | connecté | | ventes de l'acheteur | |
| GET | `/sales/{id}` | acheteur, collaborateur, admin | | vente + véhicule résumé | |
| PUT | `/sales/{id}/cancel` | acheteur ou collaborateur | | vente | tant que `ouverte` |
| GET | `/sales/{id}/deed` | acheteur, collaborateur, admin | | fichier PDF | une fois `conclue` |
| GET | `/collaborator/profile` | connecté | | profil + `documents: [{kind, uploaded_at, sha256}]`, ou `null` | |
| POST | `/collaborator/apply` | connecté | `{kind, business_name?, zone?, whatsapp?, accept_charter: true}` | profil | crée ou remet `en_attente` après rejet |
| POST | `/collaborator/kyc-documents` | connecté, profil existant | multipart `kind`, `file` | pièce | privé, SHA-256 |
| GET | `/collaborator/dashboard` | collaborateur | | `{vehicles_by_status, test_drives_pending, sales_open, commissions: {estimee, validee, payee}}` | |
| GET | `/collaborator/vehicles` | collaborateur | `status?` | ses véhicules, tous statuts | |
| POST | `/collaborator/vehicles` | collaborateur | champs Vehicle | véhicule `brouillon` | |
| PUT | `/collaborator/vehicles/{id}` | propriétaire | champs Vehicle | véhicule | `brouillon`/`rejete` seulement |
| POST | `/collaborator/vehicles/{id}/photos` | propriétaire | multipart `file` | véhicule | public, 12 max |
| DELETE | `/collaborator/vehicles/{id}/photos` | propriétaire | `?key=` | véhicule | `brouillon`/`rejete` |
| GET | `/collaborator/vehicles/{id}/documents` | propriétaire | | `{documents: [{id, kind, sha256, uploaded_at, latitude, longitude}], missing: [kind]}` | |
| POST | `/collaborator/vehicles/{id}/documents` | propriétaire | multipart `kind`, `file`, `latitude?`, `longitude?` | pièce | privé, immuable |
| POST | `/collaborator/vehicles/{id}/submit` | propriétaire | | véhicule `soumis` | complétude |
| GET | `/collaborator/test-drives` | collaborateur | `status?` | essais sur ses véhicules (avec acheteur `{full_name, phone}`) | |
| PUT | `/collaborator/test-drives/{id}/status` | propriétaire | `{status: confirme\|effectue}` | essai | |
| GET | `/collaborator/sales` | collaborateur | | ses ventes | |
| PUT | `/collaborator/sales/{id}/conclude` | collaborateur de la vente | `{seller_full_name, seller_id_number}` | vente `conclue` | génère l'acte |
| GET | `/garage/me` | garage | | garage | |
| GET | `/garage/missions` | garage | `status?` | inspections affectées (avec véhicule résumé et pièces `{id, kind}`) | |
| GET | `/garage/missions/{id}/documents/{doc_id}` | garage affecté | | fichier | pièce du véhicule ; seulement en `assignee`, `en_cours`, `rapport_depose` (403 sinon) |
| PUT | `/garage/missions/{id}/start` | garage affecté | | inspection `en_cours` | depuis `assignee` |
| PUT | `/garage/missions/{id}/grid` | garage affecté | `{grid, obd_codes, real_mileage_km, vin_verified, customs_verified, summary}` | inspection | `en_cours` ou `rapport_depose` |
| POST | `/garage/missions/{id}/report` | garage affecté | multipart `file` (pdf) | inspection `rapport_depose` | privé, SHA-256 |
| PUT | `/garage/missions/{id}/certify` | garage affecté | | inspection `certifiee` | règles de certification |

`timeline` d'une inspection (écran « suivi en direct ») : liste ordonnée
`[{key, label, done, at}]` pour `collecte` (pièces du véhicule archivées), `preuves` (dossier complet),
`paiement`, `garage` (au garage), `rapport` (rapport certifié), `cession` (acte de cession, si une vente conclue existe).

Déjà fournies par le génome : `/auth/whatsapp/request-otp`, `/auth/whatsapp/verify-otp`, `/auth/refresh`, `/auth/me`, `/auth/logout`, `/media/...`.
`/auth/me` renvoie déjà `roles` : ne pas le changer.

### 5 bis. Formes de réponse (précisées par le backend, qui fait foi)

Schémas : `automacibackend/backend/app/client/schema/`. Dates en ISO 8601 avec fuseau. Aucune réponse ne contient `updated_time`.

- **Photos** : `photos` est une liste de clés (`vehicle/12/<32 hex>.jpg`). URL d'affichage : `<origine>/api/v1/media/<clé>`.
  `DELETE /collaborator/vehicles/{id}/photos?key=<clé>` attend cette même clé.
- **Véhicule** (listes, détail, espace collaborateur, back-office) : `id, owner_id, brand, model, year, fuel, transmission,
  mileage_km, price, commune, quartier, origin, color, description, vin, video_url, latitude, longitude, photos, status,
  review_note` (null sauf pour le propriétaire et l'admin)`, reviewed_at, published_at, is_featured, inspection_score,
  inspected_by, inspected_at, vin_verified, customs_verified, is_inspected, is_favorite, created_time,
  owner {id, full_name, business_name, whatsapp, kyc_status}, inspection, documents, missing`.
  `inspection` n'est rempli que par `GET /vehicles/{id}` ; `documents` et `missing` que par le back-office (null ailleurs).
  `origin` est obligatoire à la création.
- **`inspection` public** (dans `GET /vehicles/{id}`) : `{id, score, garage` (nom du garage)`, date` (date de certification)`,
  vin_verified, customs_verified, report_sha256, sections: [{key, label, score}]}`. Le score d'une rubrique suit la même
  formule que le score global, sur ses 15 points.
- **Véhicule résumé** (`vehicle` dans les essais, inspections, ventes) : `{id, brand, model, year, vin, price, commune, fuel,
  transmission, mileage_km, status, photo` (première clé ou null)`, is_inspected, inspection_score}`.
- **Pièce du véhicule** : `{id, kind, sha256, uploaded_at, latitude, longitude, original_name}`.
- **Essai** : `{id, vehicle_id, vehicle, buyer_id, kind, scheduled_at, note, status, cancel_reason, created_time, buyer}` ;
  `buyer {full_name, phone}` n'est rempli que pour le collaborateur propriétaire (null dans `/test-drives/mine`).
- **Inspection** : `{id, vehicle_id, vehicle, buyer_id, buyer, garage {id, name, commune, address, phone} | null, price, status,
  payment_reference, paid_at, assigned_at, started_at, report_at, certified_at, grid, score, sections, obd_codes,
  real_mileage_km, vin_verified, customs_verified, summary, has_report, report_sha256, created_time, timeline, documents}`.
  `timeline` n'est rempli que par `GET /inspections/{id}`. `documents: [{id, kind}]` n'est rempli que pour le garage affecté
  (missions et détail). `score` et `sections` sont null avant `certifiee`. Tant que l'inspection n'est pas certifiée, l'acheteur
  et le propriétaire du véhicule reçoivent `grid: null`, `obd_codes: []`, `summary: null` ; le garage et l'admin voient le travail en cours.
  `buyer {full_name, phone}` : garage et admin seulement. `payment_reference` : acheteur et admin seulement.
- **Vente** : `{id, vehicle_id, vehicle, buyer_id, collaborator_id, agreed_price, payment_method, status, buyer_full_name,
  buyer_id_number, seller_full_name, seller_id_number, concluded_at, has_deed, deed_sha256, commission_rate` (pourcentage)`,
  commission_amount, commission_status, created_time, buyer {full_name, phone}, collaborator {id, full_name, business_name, whatsapp}}`.
  Les clés de stockage (`deed_key`, `report_key`, `storage_key`) ne sortent jamais : on ouvre le fichier par sa route.
- **Profil collaborateur** : `{id, user_id, kind, business_name, zone, whatsapp, kyc_status, kyc_note, charter_accepted_at,
  reviewed_at, created_time, documents: [{id, kind, sha256, uploaded_at}], missing_documents: [kind], user}` ;
  `user {id, full_name, phone}` n'est rempli qu'au back-office.
- **Garage** : `{id, user_id, name, commune, address, phone, latitude, longitude, is_active, approved_at, created_time}`.
- **Alerte** : `{id, brand, model, max_price, commune, inspected_only, is_active, created_time}`.
- **Fichiers privés** (rapport, acte, pièces) : flux binaire `inline`, `Cache-Control: no-store` ; 404 avec enveloppe si le fichier manque.

Règles précisées à l'écriture du backend :

- **VIN** : il est public dès le détail du véhicule (`GET /vehicles/{id}`) ; le véhicule résumé le reprend donc partout, ce qui
  donne au garage le numéro à contrôler sur le châssis.
- **Badge d'inspection périmé** : si le propriétaire modifie `vin`, `brand`, `model`, `year`, `mileage_km` ou `origin` d'un véhicule
  inspecté, le serveur remet à zéro `inspection_score`, `inspected_by`, `inspected_at`, `vin_verified`, `customs_verified` ;
  `is_inspected` redevient faux et `inspection` vaut null dans `GET /vehicles/{id}`. L'inspection reste en base (preuve) et
  visible de ses acteurs par `/inspections/{id}`. Une nouvelle inspection certifiée repose le badge.
- **L'administration ne se substitue à personne.** Elle lit ce que le contrat lui ouvre, mais ne peut ni créer ou modifier un
  véhicule, ni y ajouter photos ou pièces, ni le soumettre, ni confirmer ou annuler un essai, ni conclure ou annuler une vente,
  ni démarrer, saisir, déposer ou signer une inspection (403 ou 404). Un compte administrateur ne peut pas être rattaché à un
  garage (`POST /backoffice/garages` → 403).
- **Rapport d'inspection** : `has_report` et `report_sha256` suivent le droit de lecture de l'appelant (acheteur et propriétaire :
  seulement à partir de `certifiee`).
- **Pièces du véhicule pour le garage** : `documents` est une liste vide hors des statuts `assignee`, `en_cours`, `rapport_depose`.
- **Erreurs de validation (422)** : `msg` est en français, de la forme « Données invalides : <champ> : <raison>. » ou, pour une
  règle du projet, « Données invalides : <phrase> ». En dev, `data.errors` garde le détail technique.

- `GET /vehicles` : tri `recent` (défaut) = véhicules mis en avant d'abord, puis date de publication décroissante ;
  `price_asc` / `price_desc` = prix, puis mis en avant à prix égal. `brand` et `commune` : égalité sans casse ; `model` : contient.
  `size` : 20 par défaut, 100 au plus.
- `GET /vehicles/favorites` et les listes `mine` / espace collaborateur / missions ne sont pas paginées (200 lignes au plus).
- `PUT /vehicles/{id}/favorite` : ajouter exige un véhicule `publie` ou `vendu` ; retirer marche toujours.
- Cote : points = prix affichés des véhicules `publie` + prix convenus des ventes `conclue`, même marque et même modèle
  (sans casse), année ± 2 ; `low` = minimum, `high` = maximum, `median` = médiane.
- `POST /collaborator/apply` : `accept_charter` doit valoir `true` ; `business_name` obligatoire si `parc`. Profil déjà
  `approuve` : seuls `zone` et `whatsapp` sont mis à jour, le KYC n'est pas rejoué.
- Photos et pièces d'un véhicule ne s'ajoutent qu'en `brouillon` ou `rejete`. Photos : jpg, png, webp. Pièces et KYC : pdf, jpg,
  png, webp, 10 Mo. Rapport d'inspection : pdf seulement.
- `POST /collaborator/vehicles/{id}/submit` en échec de complétude : 403, `data.missing` liste les pièces manquantes.
- Essai : le collaborateur confirme une demande `demande`, puis marque `effectue` une demande `confirme` (pas de saut).
  `PUT /test-drives/{id}/cancel` : corps facultatif ; l'administration ne peut pas annuler. Un collaborateur ne demande ni essai ni vente sur son propre véhicule.
- Inspection : le score n'est calculé qu'à la certification. `PUT /garage/missions/{id}/grid` accepte une grille partielle et
  fusionne avec les points déjà enregistrés ; un code inconnu → 400. Certification refusée (403, `data.unverified`) tant qu'un
  point manque ou vaut `non_verifie`. Un nouveau dépôt de rapport remplace la référence ; l'ancien fichier reste archivé.
  `PUT /backoffice/inspections/{id}/assign` : seulement en `payee` ou `assignee`, garage actif.
- Alertes d'arrivage : envoyées à la publication, et de nouveau à la certification d'une inspection pour les seules alertes
  `inspected_only` (un véhicule n'est presque jamais inspecté le jour de sa publication). Jamais au propriétaire du véhicule.
- Vente : le seuil du séquestre est revérifié à la conclusion. L'acte est un PDF texte généré sans bibliothèque externe.
- Back-office : `GET /backoffice/kyc` et `/backoffice/vehicles` filtrent toujours sur un statut (défaut `en_attente` / `soumis`) ;
  `/backoffice/inspections` et `/backoffice/sales` renvoient tout si `status` est absent.
  `PUT /backoffice/garages/{id}` : `phone` est le numéro de contact, le compte de connexion ne change pas.

## 6. Back-office (`/api/v1/backoffice`, administrateur seulement)

| Méthode | Chemin | Corps | Réponse | Règles |
|---|---|---|---|---|
| GET | `/backoffice/dashboard` | | `{vehicles_by_status, kyc_pending, inspections_by_status, sales_open, sales_concluded, commissions_due}` | `*_by_status` : tous les statuts, à zéro s'il n'y a rien ; `commissions_due` = commissions des ventes conclues pas encore `payee` (FCFA) |
| GET | `/backoffice/kyc` | `status?` (défaut `en_attente`) | profils + `user {id, full_name, phone}` + `documents [{id, kind, sha256, uploaded_at}]` | |
| GET | `/backoffice/kyc/{id}/documents/{doc_id}` | | fichier | |
| PUT | `/backoffice/kyc/{id}` | `{decision: approuve\|rejete, note?}` | profil | approuver exige la demande complète et donne le rôle `collaborator` ; rejeter exige une note et retire le rôle |
| GET | `/backoffice/vehicles` | `status?` (défaut `soumis`), `page, size` | page de véhicules + `documents`, `missing` | |
| GET | `/backoffice/vehicles/{id}/documents/{doc_id}` | | fichier | |
| PUT | `/backoffice/vehicles/{id}/review` | `{decision: complet\|publie\|rejete, note?}` | véhicule | transitions de la section 4 ; aucune appréciation mécanique |
| PUT | `/backoffice/vehicles/{id}/featured` | `{is_featured}` | véhicule | |
| GET | `/backoffice/garages` | | garages | |
| POST | `/backoffice/garages` | `{phone, name, commune, address?, latitude?, longitude?}` | garage | crée le compte s'il n'existe pas, donne le rôle `garage` |
| PUT | `/backoffice/garages/{id}` | champs Garage, `is_active` | garage | |
| GET | `/backoffice/inspections` | `status?`, `page, size` | page d'inspections | |
| PUT | `/backoffice/inspections/{id}/payment` | `{payment_reference}` | inspection `payee` puis `assignee` si un garage est trouvé | |
| PUT | `/backoffice/inspections/{id}/assign` | `{garage_id}` | inspection | avant `en_cours` |
| PUT | `/backoffice/inspections/{id}/cancel` | | inspection | avant `en_cours` |
| GET | `/backoffice/sales` | `status?`, `page, size` | page de ventes | |
| PUT | `/backoffice/sales/{id}/commission` | `{status: validee\|payee}` | vente | vente `conclue` ; `payee` après `validee` |

## 7. Écrans mobiles

Identité : bleu nuit `#121C2D`, cuivre `#C86419`, vert émeraude `#106E5F` (régler `AppColors` ; le vert sert au badge « inspecté »).

| # | Écran | Route | Rôle | Données | Actions |
|---|---|---|---|---|---|
| M1 | Explorer | `/home` (onglet) | tous | `/vehicles`, `/vehicles/brands` | filtres (marque, budget, commune, carburant, boîte, inspectés seulement), tri, favori, accès estimateur de cote, bouton « Créer une alerte » avec les filtres courants |
| M2 | Fiche véhicule | `/vehicles/:id` | tous | `/vehicles/{id}` | galerie, badge « Inspecté par … le … », score /100, statut VIN/douane, empreinte du rapport, « Commander une inspection Automa Check », « Essai ou visite vidéo », « Dossier de cession », WhatsApp du collaborateur |
| M3 | Demande d'essai | feuille depuis M2 | connecté | | type, date/heure, note → `POST /test-drives` |
| M4 | Suivi d'inspection | `/inspections/:id` | acteurs | `/inspections/{id}` | frise type suivi de colis à partir de `timeline`, score et rubriques une fois certifiée, ouverture du rapport |
| M5 | Mes démarches | `/activity` (onglet) | connecté | `/test-drives/mine`, `/inspections/mine`, `/sales/mine` | trois sections ; annuler |
| M6 | Dossier de cession | `/sales/new?vehicle=` et `/sales/:id` | connecté | `/sales/{id}` | prix convenu, mode de paiement (séquestre imposé > 5 M, expliqué), identité ; rappel « AutomaCI ne reçoit jamais le prix » ; ouverture de l'acte |
| M7 | Cote | `/cote` | tous | `/vehicles/cote` | marque, modèle, année → fourchette FCFA |
| M8 | Espace collaborateur | `/collaborator` (onglet si rôle) | collaborateur | `/collaborator/dashboard`, `/collaborator/vehicles`, `/collaborator/test-drives`, `/collaborator/sales` | chiffres, véhicules par statut, essais à confirmer, ventes à conclure, commissions |
| M9 | Ajout / édition véhicule | `/collaborator/vehicles/new`, `/collaborator/vehicles/:id` | collaborateur | | formulaire guidé en étapes : caractéristiques → photos (4 angles, tableau de bord, moteur, pneus) → check-list des pièces avec état fait/manquant → soumettre. Brouillon local du formulaire conservé hors connexion (stockage local) et repris à la réouverture ; envoi quand le réseau revient |
| M10 | Devenir collaborateur | `/collaborator/apply` | connecté | `/collaborator/profile` | type, charte anti-contournement à accepter, pièces KYC, état de la demande |
| M11 | Espace garage | `/garage` (onglet si rôle) | garage | `/garage/missions` | missions par statut |
| M12 | Mission garage | `/garage/missions/:id` | garage | `/inspections/{id}`, `/inspections/grid-template` | pièces du véhicule, démarrer, grille par rubrique (120 points, résultat + note), codes OBD, kilométrage réel, VIN/douane, avis, dépôt du PDF, signer |
| M13 | Alertes et favoris | `/alerts` | connecté | `/alerts`, `/vehicles/favorites` | liste, suppression |
| M14 | Écosystème | `/ecosystem` | tous | statique | aperçu V3 Location et V4 Entretien, « bientôt » |
| — | Profil | onglet (hérité) | connecté | | liens vers M10, M13, M14, M7 |

Onglets : Explorer, Mes démarches, [Collaborateur si rôle], [Garage si rôle], Profil.
Explorer et la fiche véhicule sont consultables sans compte ; toute action demande la connexion.

## 8. Pages web

Vitrine SEO + back-office. Les actions d'achat se font dans l'application : la vitrine y renvoie.
Identité : mêmes trois couleurs dans les jetons de `globals.css`.

| Page | Chemin | Accès | Données | Actions |
|---|---|---|---|---|
| Accueil | `/` | public | `/vehicles?size=8`, `/vehicles/brands` | promesse, 3 garanties (inspection par garage agréé, preuves archivées, paiement direct sans intermédiaire), derniers véhicules, marques, appel à télécharger l'application |
| Catalogue | `/vehicules` | public | `/vehicles` | filtres dans l'URL, pagination, rendu serveur |
| Fiche véhicule | `/vehicules/[id]` | public | `/vehicles/{id}` | rendu serveur, métadonnées OpenGraph (titre, prix, photo) pour le partage WhatsApp, badge et score, boutons « Ouvrir dans l'application » et WhatsApp |
| Cote | `/cote` | public | `/vehicles/cote` | estimateur |
| Comment ça marche | `/comment-ca-marche` | public | statique | les 5 étapes du flux de vérification, rôle de chaque acteur, règle non-custodial |
| Connexion | `/auth` (hérité) | public | | |
| Tableau de bord | `/admin` | admin | `/backoffice/dashboard` | compteurs cliquables |
| KYC | `/admin/kyc` | admin | `/backoffice/kyc` | voir les pièces, approuver, rejeter avec motif |
| Véhicules | `/admin/vehicules` | admin | `/backoffice/vehicles` | onglets par statut, pièces et pièces manquantes, complet / publier / rejeter avec note, mise en avant |
| Garages | `/admin/garages` | admin | `/backoffice/garages` | créer, modifier, activer |
| Inspections | `/admin/inspections` | admin | `/backoffice/inspections` | confirmer le paiement, affecter, annuler |
| Ventes | `/admin/ventes` | admin | `/backoffice/sales` | valider / payer la commission |

Les fichiers privés s'ouvrent par le relais même-origine (session par cookie), dans un nouvel onglet.

## 9. Jeu de démonstration

Comptes (`backend/seed.py`, repris dans `mock_store.dart`) :
`2250700000001` administrateur ; `2250700000002` Awa Koné, acheteuse ;
`2250700000003` Parc Auto Riviera (collaborateur `parc`, KYC approuvé) ; `2250700000004` Koffi Yao (collaborateur `independant`, KYC en attente) ;
`2250700000005` Garage Expert Marcory (garage, Marcory) ; `2250700000006` Centre Diag Cocody (garage, Cocody).

Véhicules (propriétaire : Parc Auto Riviera), prix en FCFA :
1. Toyota RAV4 2019, essence, automatique, 62 000 km, 14 500 000, Cocody, importé — `publie`, inspecté 92/100 par Garage Expert Marcory, VIN et douane vérifiés, mis en avant
2. Hyundai Tucson 2020, diesel, automatique, 48 000 km, 16 800 000, Marcory, importé — `publie`, inspecté 88/100
3. Toyota Corolla 2016, essence, automatique, 98 000 km, 6 900 000, Yopougon, local — `publie`
4. Kia Sportage 2018, diesel, automatique, 75 000 km, 11 200 000, Cocody, importé — `publie`
5. Suzuki Swift 2017, essence, manuelle, 84 000 km, 3 900 000, Koumassi, local — `publie`
6. Mercedes C200 2015, essence, automatique, 110 000 km, 9 500 000, Marcory, importé — `publie`
7. Peugeot 3008 2018, diesel, automatique, 69 000 km, 10 400 000, Cocody, importé — `soumis`
8. Toyota Hilux 2017, diesel, manuelle, 130 000 km, 13 000 000, Yopougon, local — `brouillon`
9. Toyota Corolla 2015, essence, automatique, 120 000 km, 5 800 000, Yopougon, local — `vendu` (vente conclue à 5 600 000 par séquestre, acheteur Koffi Yao, commission `validee`)
10. Toyota Corolla 2017, essence, automatique, 90 000 km, 7 600 000, Cocody, local — `vendu` (vente conclue à 7 400 000 par séquestre, acheteur Koffi Yao, commission `payee`)

Cote Corolla 2016 attendue : `{count: 3, low: 5600000, median: 6900000, high: 7400000}`.

Démarches d'Awa : un essai `confirme` sur le véhicule 3 ; une inspection `en_cours` sur le véhicule 4 (Centre Diag Cocody) ;
l'inspection `certifiee` du véhicule 1 lui appartient ; une vente `ouverte` sur le véhicule 5 (3 800 000, virement) ; une alerte « Toyota RAV4, inspectés seulement » ;
favoris : véhicules 1 et 2.
Autres données du jeu : l'inspection certifiée du véhicule 2 (88/100, Garage Expert Marcory, code OBD `P0420`) appartient à Koffi Yao ;
grilles complètes : véhicule 1 = 104 conformes, 12 à surveiller, 4 défauts ; véhicule 2 = 98, 15, 7 ; l'inspection en cours du véhicule 4 a deux rubriques saisies.
Koffi Yao a déposé ses deux pièces KYC (demande complète, à approuver). Chaque véhicule a ses pièces archivées, sauf le brouillon (2 pièces sur 6).
Les véhicules 1, 2, 4, 6, 7 sont importés ; tous ont un VIN sauf le 8.
Photos : le jeu de démonstration peut laisser `photos` vide ; les clients affichent alors une vignette neutre (icône voiture), jamais une image cassée.

## 10. Réglages métier

| Variable | Défaut | Sens |
|---|---|---|
| `INSPECTION_PRICE` | `35000` | forfait Automa Check en FCFA (cahier : 20 000 à 50 000) |
| `COMMISSION_RATE_PERCENT` | `2.5` | commission du collaborateur sur une vente conclue |
| `ESCROW_THRESHOLD` | `5000000` | au-delà, séquestre obligatoire |
| `DOCUMENT_MAX_BYTES` | `10485760` | taille maximale d'une pièce |

## 11. Hypothèses

Décidé pour avancer, à relire :
1. Le vendeur est toujours un collaborateur (démarcheur ou parc) : un particulier ne publie pas directement (cahier 2.1 et 4.2).
2. Le forfait d'inspection est payé hors application et confirmé par l'administration (pas d'agrégateur dans cette version).
3. Taux de commission unique à 2,5 % du prix convenu ; le cahier dit « commission encadrée » sans chiffre.
4. La grille 120 points est un modèle de 8 rubriques × 15 points rédigé par nous ; un garage partenaire devra le valider.
5. Les alertes d'arrivage partent par WhatsApp (passerelle existante) faute de push.
6. L'acte de cession est un PDF généré par le serveur, sans signature électronique : il se signe à la main.
7. « Mode hors-ligne » réduit à un brouillon local du formulaire d'ajout.
8. Le domaine de mise en ligne est `automaci.kortex.sbs` ; `automaci.ci` n'est pas encore réservé.
9. Les rôles `collaborator` et `garage` ne se cumulent pas dans l'interface (onglet du premier trouvé), même si le serveur le permet.
