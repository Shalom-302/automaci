"""Données de démonstration (développement uniquement).

Appelé par ``python -m backend.cli seed-demo`` et par l'entrypoint en dev quand
la base est vide. IDEMPOTENT : relancer ne duplique rien (les comptes sont
retrouvés par numéro, les profils et garages par compte, et le reste du jeu
n'est créé que si le parc de démonstration n'a encore aucun véhicule).

Jeu décrit dans CONTRAT.md, section 9 : six comptes, dix véhicules, deux
inspections certifiées (92 et 88) avec leur grille complète, une inspection en
cours, un essai confirmé, trois ventes, une alerte.

Les pièces privées (documents, rapports, actes) sont de vrais petits PDF déposés
dans le bucket privé. Si le stockage est injoignable, les lignes sont créées quand
même avec l'empreinte du contenu : seule l'ouverture du fichier répondra 404.
"""
import uuid
from datetime import UTC, datetime, timedelta

from backend.app.client.service import inspection_grid, pdf_service, storage_service
from backend.app.client.service.sale_service import build_deed, commission_for
from backend.app.client.service.vehicle_service import required_documents
from pathlib import Path

from backend.common.enums import Role as RoleEnum
from backend.core.conf import settings
from backend.crud.crud_collaborator import profile_dao
from backend.crud.crud_garage import garage_dao
from backend.crud.crud_role import role_dao
from backend.crud.crud_user import user_dao
from backend.crud.crud_vehicle import vehicle_dao
from backend.database.db_postgres import async_db_session
from backend.models import Role, User
from backend.models.collaborator import CollaboratorProfile, KycDocument
from backend.models.garage import Garage
from backend.models.inspection import Inspection
from backend.models.sale import Sale
from backend.models.test_drive import TestDrive
from backend.models.vehicle import SearchAlert, Vehicle, VehicleDocument, VehicleFavorite
from backend.utils.timezone import timezone

# Indicatif + numéro : les comptes de démonstration se connectent avec ces
# numéros, le code est écrit dans le journal de l'API en dev.
DEMO_ADMIN_PHONE = '2250700000001'
DEMO_USER_PHONE = '2250700000002'
DEMO_PARC_PHONE = '2250700000003'
DEMO_INDEPENDANT_PHONE = '2250700000004'
DEMO_GARAGE_MARCORY_PHONE = '2250700000005'
DEMO_GARAGE_COCODY_PHONE = '2250700000006'

_COORDS = {
    'Cocody': (5.3545, -3.9836),
    'Marcory': (5.3021, -3.9911),
    'Yopougon': (5.3364, -4.0890),
    'Koumassi': (5.2975, -3.9480),
}

# (marque, modèle, année, carburant, boîte, km, prix, commune, origine, statut, VIN, couleur)
_VEHICLES = [
    ('Toyota', 'RAV4', 2019, 'essence', 'automatique', 62000, 14500000, 'Cocody', 'importe', 'publie',
     'JTMRFREV5KD012345', 'Blanc nacré'),
    ('Hyundai', 'Tucson', 2020, 'diesel', 'automatique', 48000, 16800000, 'Marcory', 'importe', 'publie',
     'KMHJ3813BLU123456', 'Gris anthracite'),
    ('Toyota', 'Corolla', 2016, 'essence', 'automatique', 98000, 6900000, 'Yopougon', 'local', 'publie',
     'JTDBR32E160123456', 'Gris argent'),
    ('Kia', 'Sportage', 2018, 'diesel', 'automatique', 75000, 11200000, 'Cocody', 'importe', 'publie',
     'KNAPM81ABJ7123456', 'Noir'),
    ('Suzuki', 'Swift', 2017, 'essence', 'manuelle', 84000, 3900000, 'Koumassi', 'local', 'publie',
     'JSAAZC83S00123456', 'Rouge'),
    ('Mercedes', 'C200', 2015, 'essence', 'automatique', 110000, 9500000, 'Marcory', 'importe', 'publie',
     'WDD2050421F123456', 'Noir'),
    ('Peugeot', '3008', 2018, 'diesel', 'automatique', 69000, 10400000, 'Cocody', 'importe', 'soumis',
     'VF3MCBHZWJS123456', 'Bleu'),
    ('Toyota', 'Hilux', 2017, 'diesel', 'manuelle', 130000, 13000000, 'Yopougon', 'local', 'brouillon',
     None, 'Blanc'),
    ('Toyota', 'Corolla', 2015, 'essence', 'automatique', 120000, 5800000, 'Yopougon', 'local', 'vendu',
     'JTDBR32E150654321', 'Blanc'),
    ('Toyota', 'Corolla', 2017, 'essence', 'automatique', 90000, 7600000, 'Cocody', 'local', 'vendu',
     'JTDBR32E170987654', 'Gris'),
    # --- Suite du catalogue : tous publiés (les dix premiers portent les scénarios ci-dessous) ---
    ('Toyota', 'Land Cruiser Prado', 2018, 'diesel', 'automatique', 88000, 27500000, 'Cocody', 'importe', 'publie',
     'JTEBH3FJ10K123456', 'Blanc nacré'),
    ('Toyota', 'Yaris', 2018, 'essence', 'automatique', 71000, 5400000, 'Koumassi', 'importe', 'publie',
     'VNKKG3D320A123456', 'Rouge'),
    ('Honda', 'CR-V', 2017, 'essence', 'automatique', 93000, 11800000, 'Marcory', 'importe', 'publie',
     '2HKRW1H55HH123456', 'Gris argent'),
    ('Nissan', 'X-Trail', 2018, 'essence', 'automatique', 79000, 10900000, 'Cocody', 'importe', 'publie',
     'JN1TBNT32Z0123456', 'Noir'),
    ('Mitsubishi', 'L200', 2019, 'diesel', 'manuelle', 96000, 14200000, 'Yopougon', 'local', 'publie',
     'MMCJJKL10KH123456', 'Blanc'),
    ('Renault', 'Duster', 2019, 'essence', 'manuelle', 58000, 7200000, 'Koumassi', 'local', 'publie',
     'VF1HJD20X63123456', 'Orange'),
    ('Hyundai', 'Elantra', 2018, 'essence', 'automatique', 82000, 6800000, 'Yopougon', 'importe', 'publie',
     'KMHD84LF5JU123456', 'Bleu'),
    ('Kia', 'Picanto', 2019, 'essence', 'manuelle', 46000, 3600000, 'Koumassi', 'local', 'publie',
     'KNAB2511AKT123456', 'Jaune'),
    ('BMW', 'X3', 2018, 'diesel', 'automatique', 74000, 21500000, 'Cocody', 'importe', 'publie',
     'WBATX35090N123456', 'Gris anthracite'),
    ('Volkswagen', 'Tiguan', 2018, 'essence', 'automatique', 67000, 13400000, 'Marcory', 'importe', 'publie',
     'WVGZZZ5NZJW123456', 'Blanc'),
    ('Ford', 'Ranger', 2018, 'diesel', 'automatique', 104000, 15600000, 'Yopougon', 'importe', 'publie',
     '6FPPXXMJ2PJ123456', 'Bleu'),
    ('Lexus', 'RX 350', 2017, 'essence', 'automatique', 86000, 24800000, 'Cocody', 'importe', 'publie',
     '2T2BZMCA1HC123456', 'Noir'),
    ('Mazda', 'CX-5', 2019, 'essence', 'automatique', 54000, 13900000, 'Marcory', 'importe', 'publie',
     'JM3KFBCM1K0123456', 'Rouge'),
    ('Toyota', 'Camry', 2018, 'essence', 'automatique', 77000, 12600000, 'Cocody', 'importe', 'publie',
     '4T1B11HK5JU123456', 'Gris argent'),
]

# Photos de démonstration : backend/seed_photos/<clé>-1.jpg, -2.jpg (crédits dans CREDITS.json).
_PHOTO_DIR = Path(__file__).resolve().parent / 'seed_photos'
_PHOTO_KEYS = {
    ('Toyota', 'RAV4'): 'toyota-rav4', ('Hyundai', 'Tucson'): 'hyundai-tucson', ('Toyota', 'Corolla'): 'toyota-corolla',
    ('Kia', 'Sportage'): 'kia-sportage', ('Suzuki', 'Swift'): 'suzuki-swift', ('Mercedes', 'C200'): 'mercedes-c200',
    ('Peugeot', '3008'): 'peugeot-3008', ('Toyota', 'Hilux'): 'toyota-hilux',
    ('Toyota', 'Land Cruiser Prado'): 'toyota-prado', ('Toyota', 'Yaris'): 'toyota-yaris', ('Honda', 'CR-V'): 'honda-crv',
    ('Nissan', 'X-Trail'): 'nissan-xtrail', ('Mitsubishi', 'L200'): 'mitsubishi-l200',
    ('Renault', 'Duster'): 'renault-duster', ('Hyundai', 'Elantra'): 'hyundai-elantra', ('Kia', 'Picanto'): 'kia-picanto',
    ('BMW', 'X3'): 'bmw-x3', ('Volkswagen', 'Tiguan'): 'volkswagen-tiguan', ('Ford', 'Ranger'): 'ford-ranger',
    ('Lexus', 'RX 350'): 'lexus-rx', ('Mazda', 'CX-5'): 'mazda-cx5', ('Toyota', 'Camry'): 'toyota-camry',
}
_QUARTIERS = {
    'Cocody': ['Riviera Palmeraie', 'II Plateaux', 'Angré', 'Riviera 3'],
    'Marcory': ['Zone 4', 'Biétry', 'Résidentiel'],
    'Yopougon': ['Niangon', 'Maroc', 'Toits Rouges'],
    'Koumassi': ['Remblais', 'Soweto'],
}
_PITCHES = [
    'Première main, carnet d’entretien à jour, climatisation froide.',
    'Dédouané, jamais accidenté, pneus récents.',
    'Entretien suivi chez le concessionnaire, intérieur très propre.',
    'Faible consommation, idéal pour la ville, prêt à rouler.',
    'Caméra de recul, écran tactile, sellerie en excellent état.',
]


async def _photos(vehicle_id: int, brand: str, model: str, index: int) -> list[str]:
    """Dépose les photos de démonstration du modèle dans le stockage public."""
    global _storage_ok
    key = _PHOTO_KEYS.get((brand, model))
    if not key or not _storage_ok:
        return []
    files = sorted(_PHOTO_DIR.glob(f'{key}-*.jpg'))
    # Les véhicules d'un même modèle n'ouvrent pas sur la même photo.
    files = files[index % len(files):] + files[:index % len(files)] if files else []
    keys = []
    for path in files:
        try:
            keys.append(await storage_service.store_public('vehicle', vehicle_id, path.read_bytes(), 'jpg'))
        except Exception as exc:  # noqa: BLE001  stockage absent : la démonstration reste utilisable
            _storage_ok = False
            print(f'[warn] Public storage unavailable, demo photos not uploaded: {exc}')
            break
    return keys

_DOCUMENT_LABELS = {
    'carte_grise': 'Carte grise',
    'douane': 'Déclaration en douane',
    'visite_technique': 'Visite technique',
    'assurance': "Attestation d'assurance",
    'vin_photo': 'Photo du numéro de châssis',
    'cni_proprietaire': 'Pièce du propriétaire',
    'mandat': 'Mandat de vente',
    'piece_identite': "Pièce d'identité",
    'selfie': 'Selfie',
    'rccm': 'RCCM',
    'dfe': 'DFE',
}

_storage_ok = True


async def _store(folder: str, owner_id: int, content: bytes) -> str:
    """Dépose un PDF dans le bucket privé ; sans stockage, renvoie une clé de même forme."""
    global _storage_ok
    if _storage_ok:
        try:
            return await storage_service.store_private(folder, owner_id, content, 'pdf')
        except Exception as exc:  # noqa: BLE001 - le jeu de démonstration ne dépend pas de MinIO
            _storage_ok = False
            print(f'[warn] Private storage unavailable, demo files not uploaded: {exc}')
    return f'{folder}/{int(owner_id)}/{uuid.uuid4().hex}.pdf'


def _demo_pdf(title: str, lines: list[str]) -> bytes:
    return pdf_service.build_pdf(
        title, [*lines, '', 'Document fictif généré pour la démonstration.'],
        footer=f'{settings.BRAND_NAME} - démonstration',
    )


async def _role(db, name: str) -> Role:
    role = await role_dao.get_by_name(db, name)
    if role is None:
        role = Role(name=name)
        db.add(role)
        await db.flush()
    return role


async def _account(db, phone: str, full_name: str, *roles: Role) -> User:
    user = await user_dao.get_by_phone(db, phone)
    if user is None:
        user = User(phone=phone, full_name=full_name)
        for role in roles:
            user.roles.append(role)
        db.add(user)
        await db.flush()
    else:
        held = {r.name for r in user.roles}
        for role in roles:
            if role.name not in held:
                user.roles.append(role)
        await db.flush()
    return user


async def _profile(db, user: User, admin: User, *, kind: str, business_name: str | None, zone: str,
                   approved: bool, kinds: tuple[str, ...]) -> CollaboratorProfile:
    profile = await profile_dao.get_by_user(db, user.id)
    if profile is not None:
        return profile
    now = timezone.now()
    profile = CollaboratorProfile(
        user_id=user.id, kind=kind, business_name=business_name, zone=zone, whatsapp=user.phone,
        kyc_status='approuve' if approved else 'en_attente',
        charter_accepted_at=now - timedelta(days=40 if approved else 2),
        reviewed_by_id=admin.id if approved else None,
        reviewed_at=now - timedelta(days=38) if approved else None,
    )
    db.add(profile)
    await db.flush()
    for doc_kind in kinds:
        content = _demo_pdf(_DOCUMENT_LABELS[doc_kind], [f'Titulaire : {business_name or user.full_name}'])
        db.add(KycDocument(
            profile_id=profile.id, kind=doc_kind, storage_key=await _store('kyc', profile.id, content),
            sha256=storage_service.sha256_hex(content),
            uploaded_at=datetime.now(UTC) - timedelta(days=39 if approved else 1),
        ))
    await db.flush()
    return profile


async def _garage(db, user: User, *, name: str, commune: str, address: str) -> Garage:
    garage = await garage_dao.get_by_user(db, user.id)
    if garage is None:
        latitude, longitude = _COORDS[commune]
        garage = Garage(
            user_id=user.id, name=name, commune=commune, phone=user.phone, address=address,
            latitude=latitude + 0.004, longitude=longitude - 0.003, is_active=True,
            approved_at=timezone.now() - timedelta(days=45),
        )
        db.add(garage)
        await db.flush()
    return garage


def _report_pdf(vehicle: Vehicle, garage: Garage, grid: dict, score: int, summary: str) -> bytes:
    lines = [
        f'Véhicule : {vehicle.brand} {vehicle.model} {vehicle.year}',
        f'Numéro de châssis (VIN) : {vehicle.vin or "non renseigné"}',
        f'Garage agréé : {garage.name}, {garage.commune}',
        f'Score global : {score}/100 (grille de {inspection_grid.TOTAL_POINTS} points)',
        '',
        '# Score par rubrique',
        *[f'{s["label"]} : {s["score"]}/100' for s in inspection_grid.section_scores(grid)],
        '',
        '# Points à surveiller et défauts',
        *[
            f'{inspection_grid.POINT_LABELS[code]} : '
            f'{"défaut" if entry["result"] == "defaut" else "à surveiller"}'
            + (f' ({entry["note"]})' if entry.get('note') else '')
            for code, entry in grid.items() if entry['result'] != 'ok'
        ],
        '',
        '# Avis du garage',
        summary,
    ]
    return _demo_pdf('RAPPORT AUTOMA CHECK', lines)


async def _certified_inspection(db, *, vehicle: Vehicle, buyer: User, garage: Garage,
                                watch: dict[str, str | None], defects: dict[str, str | None], obd_codes: list[str], summary: str, days_ago: int,
                                reference: str) -> Inspection:
    now = timezone.now()
    grid = inspection_grid.demo_grid(watch, defects)
    score = inspection_grid.compute_score(grid)
    certified_at = now - timedelta(days=days_ago)
    report = _report_pdf(vehicle, garage, grid, score, summary)
    inspection = Inspection(
        vehicle_id=vehicle.id, buyer_id=buyer.id, price=settings.INSPECTION_PRICE, garage_id=garage.id,
        status='certifiee', payment_reference=reference,
        paid_at=certified_at - timedelta(days=3), assigned_at=certified_at - timedelta(days=3),
        started_at=certified_at - timedelta(days=1), report_at=certified_at - timedelta(hours=2),
        certified_at=certified_at, grid=grid, score=score, obd_codes=obd_codes,
        real_mileage_km=vehicle.mileage_km, vin_verified=True, customs_verified=True, summary=summary,
        report_sha256=storage_service.sha256_hex(report),
    )
    db.add(inspection)
    await db.flush()
    inspection.report_key = await _store('inspection_report', inspection.id, report)
    # Report sur le véhicule, comme le fait la certification par le garage.
    vehicle.inspection_score = score
    vehicle.inspected_by = garage.name
    vehicle.inspected_at = certified_at
    vehicle.vin_verified = True
    vehicle.customs_verified = True
    await db.flush()
    return inspection


async def _concluded_sale(db, *, vehicle: Vehicle, buyer: User, seller: User, agreed_price: int,
                          commission_status: str, days_ago: int) -> Sale:
    concluded_at = timezone.now() - timedelta(days=days_ago)
    rate = float(settings.COMMISSION_RATE_PERCENT)
    sale = Sale(
        vehicle_id=vehicle.id, buyer_id=buyer.id, collaborator_id=seller.id, agreed_price=agreed_price,
        payment_method='sequestre', buyer_full_name=buyer.full_name or 'Acheteur',
        buyer_id_number='CI0045678912', commission_rate=rate,
        commission_amount=commission_for(agreed_price, rate), status='conclue',
        seller_full_name='Parc Auto Riviera SARL', seller_id_number='CI-ABJ-2019-B-12345',
        concluded_at=concluded_at, commission_status=commission_status,
    )
    db.add(sale)
    await db.flush()
    deed = build_deed(
        sale_id=sale.id, vehicle=vehicle, agreed_price=agreed_price, payment_method=sale.payment_method,
        buyer_full_name=sale.buyer_full_name, buyer_id_number=sale.buyer_id_number,
        seller_full_name=sale.seller_full_name, seller_id_number=sale.seller_id_number,
        concluded_at=timezone.f_utc(concluded_at),
    )
    sale.deed_key = await _store('deed', sale.id, deed)
    sale.deed_sha256 = storage_service.sha256_hex(deed)
    await db.flush()
    return sale


async def _seed_domain(db, *, admin: User, awa: User, parc: User, koffi: User,
                       garage_marcory: Garage, garage_cocody: Garage) -> None:
    now = timezone.now()

    # --- Véhicules du parc, avec leurs pièces archivées ---
    vehicles: list[Vehicle] = []
    for index, (brand, model, year, fuel, gearbox, km, price, commune, origin, status, vin, color) in enumerate(
        _VEHICLES, start=1
    ):
        latitude, longitude = _COORDS[commune]
        reviewed = status in ('publie', 'vendu')
        published_at = now - timedelta(days=max(1, 30 - index), hours=index * 3) if reviewed else None
        vehicle = Vehicle(
            owner_id=parc.id, brand=brand, model=model, year=year, fuel=fuel, transmission=gearbox,
            mileage_km=km, price=price, commune=commune, origin=origin, color=color, vin=vin,
            description=(
                f'{brand} {model} {year}, {color.lower()}. {_PITCHES[index % len(_PITCHES)]} '
                'Visible sur rendez-vous au parc, essai possible.'
            ),
            quartier=_QUARTIERS[commune][index % len(_QUARTIERS[commune])],
            latitude=latitude, longitude=longitude, status=status,
            review_note='Dossier complet et lisible.' if reviewed else None,
            reviewed_by_id=admin.id if reviewed else None, reviewed_at=published_at,
            published_at=published_at, is_featured=index in (1, 2, 11, 19, 22),
        )
        db.add(vehicle)
        await db.flush()
        vehicle.photos = await _photos(vehicle.id, brand, model, index)
        # Le brouillon n'a que deux pièces : la check-list montre ce qui manque.
        kinds = required_documents(vehicle) if status != 'brouillon' else ['carte_grise', 'cni_proprietaire']
        for kind in kinds:
            content = _demo_pdf(_DOCUMENT_LABELS[kind], [
                f'Véhicule : {brand} {model} {year}', f'Numéro de châssis (VIN) : {vin or "non renseigné"}',
            ])
            db.add(VehicleDocument(
                vehicle_id=vehicle.id, kind=kind, storage_key=await _store('vehicle_doc', vehicle.id, content),
                sha256=storage_service.sha256_hex(content),
                uploaded_at=datetime.now(UTC) - timedelta(days=34 - index),
                uploaded_by_id=parc.id, latitude=latitude, longitude=longitude,
                original_name=f'{kind}.pdf',
            ))
        await db.flush()
        vehicles.append(vehicle)
    rav4, tucson, corolla_2016, sportage, swift, _c200, _p3008, _hilux, corolla_2015, corolla_2017 = vehicles[:10]

    # --- Inspections Automa Check ---
    # 104 conformes + 12 à surveiller + 4 défauts = 110 points sur 120, soit 92/100.
    await _certified_inspection(
        db, vehicle=rav4, buyer=awa, garage=garage_marcory, days_ago=9,
        reference='WAVE-DEMO-0001', obd_codes=[],
        watch={
            'trains_roulants_freinage_01': 'Pneus avant à 4 mm : à remplacer dans 10 000 km.',
            'trains_roulants_freinage_12': 'Plaquettes avant à 40 %.',
            'moteur_09': 'Légères craquelures, à remplacer à la prochaine révision.',
            'moteur_14': 'Filtre à air encrassé.',
            'peinture_13': 'Vernis terni sur le capot.',
            'peinture_14': 'Rayures superficielles sur le pare-chocs arrière.',
            'chassis_carrosserie_10': 'Fixation du pare-chocs avant droit à resserrer.',
            'chassis_carrosserie_12': 'Joint de coffre légèrement sec.',
            'electronique_obd_04': 'Batterie à 70 % de capacité.',
            'electronique_obd_11': 'Climatisation à recharger avant la saison chaude.',
            'habitacle_06': 'Tapis conducteur usé.',
            'documents_identification_10': "Factures d'entretien incomplètes avant 2022.",
        },
        defects={
            'electronique_obd_08': 'Balais d’essuie-glace à remplacer.',
            'habitacle_15': 'Plafonnier arrière hors service.',
            'trains_roulants_freinage_04': 'Cric absent.',
            'documents_identification_15': 'Manuel du véhicule absent.',
        },
        summary=(
            'Véhicule sain et conforme à son kilométrage. Aucun code défaut. '
            'Prévoir les pneus avant et une recharge de climatisation ; les défauts relevés sont mineurs.'
        ),
    )
    # 98 conformes + 15 à surveiller + 7 défauts = 105,5 points sur 120, soit 88/100.
    await _certified_inspection(
        db, vehicle=tucson, buyer=koffi, garage=garage_marcory, days_ago=6,
        reference='WAVE-DEMO-0002', obd_codes=['P0420'],
        watch={
            'moteur_09': None,
            'moteur_12': "Corrosion de surface sur le silencieux.",
            'moteur_14': 'Filtre à air encrassé.',
            'boite_transmission_09': 'Soufflet de cardan avant gauche craquelé.',
            'chassis_carrosserie_10': None,
            'chassis_carrosserie_12': None,
            'peinture_02': 'Épaisseur supérieure : aile probablement repeinte.',
            'peinture_15': 'Aile avant gauche repeinte, travail propre.',
            'trains_roulants_freinage_01': 'Pneus avant à 3,5 mm.',
            'trains_roulants_freinage_02': 'Pneus arrière à 4 mm.',
            'trains_roulants_freinage_05': 'Léger suintement sur un amortisseur avant.',
            'electronique_obd_04': None,
            'electronique_obd_11': None,
            'habitacle_01': 'Usure du bourrelet du siège conducteur.',
            'documents_identification_10': None,
        },
        defects={
            'electronique_obd_01': 'Code P0420 mémorisé (rendement du catalyseur), non permanent.',
            'electronique_obd_08': 'Balais d’essuie-glace à remplacer.',
            'trains_roulants_freinage_13': 'Plaquettes arrière en fin de vie.',
            'trains_roulants_freinage_04': 'Roue de secours dégonflée.',
            'habitacle_15': None,
            'peinture_14': 'Rayure profonde sur la porte arrière droite.',
            'documents_identification_09': "Carnet d'entretien absent.",
        },
        summary=(
            'Bon état général. Un code défaut mémorisé sur la dépollution, à surveiller. '
            'Plaquettes arrière et balais d’essuie-glace à remplacer.'
        ),
    )
    # Inspection en cours : au garage, deux rubriques déjà saisies.
    partial = {}
    for code in (*inspection_grid.SECTION_CODES['moteur'], *inspection_grid.SECTION_CODES['boite_transmission']):
        partial[code] = {'result': 'ok'}
    partial['moteur_09'] = {'result': 'a_surveiller', 'note': "Courroie d'accessoires craquelée."}
    partial['boite_transmission_06'] = {'result': 'a_surveiller'}
    db.add(Inspection(
        vehicle_id=sportage.id, buyer_id=awa.id, price=settings.INSPECTION_PRICE, garage_id=garage_cocody.id,
        status='en_cours', payment_reference='WAVE-DEMO-0004',
        paid_at=now - timedelta(days=2), assigned_at=now - timedelta(days=2),
        started_at=now - timedelta(hours=5), grid=partial, real_mileage_km=75200,
    ))

    # --- Démarches d'Awa ---
    db.add(TestDrive(
        vehicle_id=corolla_2016.id, buyer_id=awa.id, kind='essai',
        scheduled_at=(now + timedelta(days=2)).replace(hour=10, minute=0, second=0, microsecond=0),
        note='Disponible en matinée.', status='confirme',
    ))
    rate = float(settings.COMMISSION_RATE_PERCENT)
    db.add(Sale(
        vehicle_id=swift.id, buyer_id=awa.id, collaborator_id=parc.id, agreed_price=3800000,
        payment_method='virement', buyer_full_name='Awa Koné', buyer_id_number='CI0012345678',
        commission_rate=rate, commission_amount=commission_for(3800000, rate),
    ))
    db.add(SearchAlert(user_id=awa.id, brand='Toyota', model='RAV4', inspected_only=True))
    db.add(VehicleFavorite(user_id=awa.id, vehicle_id=rav4.id))
    db.add(VehicleFavorite(user_id=awa.id, vehicle_id=tucson.id))

    # --- Ventes conclues (elles alimentent aussi la cote de la Corolla) ---
    await _concluded_sale(
        db, vehicle=corolla_2015, buyer=koffi, seller=parc, agreed_price=5600000,
        commission_status='validee', days_ago=12,
    )
    await _concluded_sale(
        db, vehicle=corolla_2017, buyer=koffi, seller=parc, agreed_price=7400000,
        commission_status='payee', days_ago=20,
    )
    await db.flush()


async def seed_demo(if_empty: bool = False, showcase: bool = False) -> int:
    """`showcase` : vitrine chargée en production. Le compte « admin » fictif n'y reçoit pas le
    rôle administrateur : ce numéro n'appartient à personne de l'équipe."""
    async with async_db_session() as db:
        if if_empty and await user_dao.get_by_phone(db, DEMO_ADMIN_PHONE) is not None:
            print('[skip] Demo data already exists.')
            return 0

        roles = {r.value: await _role(db, r.value) for r in RoleEnum}
        user_role = roles[RoleEnum.USER.value]
        admin = await _account(
            db, DEMO_ADMIN_PHONE, 'Équipe AutomaCI', *([user_role] if showcase else [roles[RoleEnum.ADMIN.value]]))
        awa = await _account(db, DEMO_USER_PHONE, 'Awa Koné', user_role)
        parc = await _account(
            db, DEMO_PARC_PHONE, 'Parc Auto Riviera', user_role, roles[RoleEnum.COLLABORATOR.value])
        # KYC en attente : pas encore le rôle collaborateur.
        koffi = await _account(db, DEMO_INDEPENDANT_PHONE, 'Koffi Yao', user_role)
        marcory_user = await _account(
            db, DEMO_GARAGE_MARCORY_PHONE, 'Garage Expert Marcory', user_role, roles[RoleEnum.GARAGE.value])
        cocody_user = await _account(
            db, DEMO_GARAGE_COCODY_PHONE, 'Centre Diag Cocody', user_role, roles[RoleEnum.GARAGE.value])

        if showcase:
            # Ces numéros sont fictifs : personne ne doit pouvoir ouvrir ces comptes en production.
            for account in (admin, awa, parc, koffi, marcory_user, cocody_user):
                account.status = False

        # --- Données du domaine ---
        await _profile(
            db, parc, admin, kind='parc', business_name='Parc Auto Riviera', zone='Cocody Riviera',
            approved=True, kinds=('rccm', 'dfe', 'piece_identite'),
        )
        await _profile(
            db, koffi, admin, kind='independant', business_name=None, zone='Yopougon',
            approved=False, kinds=('piece_identite', 'selfie'),
        )
        garage_marcory = await _garage(
            db, marcory_user, name='Garage Expert Marcory', commune='Marcory',
            address='Boulevard du Gabon, Marcory Zone 4')
        garage_cocody = await _garage(
            db, cocody_user, name='Centre Diag Cocody', commune='Cocody',
            address='Rue des Jardins, Cocody II Plateaux')

        if await vehicle_dao.count_by_status(db, owner_id=parc.id):
            print('[skip] Demo vehicles already exist.')
        else:
            await _seed_domain(
                db, admin=admin, awa=awa, parc=parc, koffi=koffi,
                garage_marcory=garage_marcory, garage_cocody=garage_cocody,
            )

        await db.commit()

    print('[ok] Demo data created. Demo numbers: 0700000001 (admin), 0700000002 (Awa, acheteuse),')
    print('     0700000003 (Parc Auto Riviera, collaborateur), 0700000004 (Koffi Yao, KYC en attente),')
    print('     0700000005 (Garage Expert Marcory), 0700000006 (Centre Diag Cocody).')
    print('     The login code is written to the API log in dev.')
    return 0
