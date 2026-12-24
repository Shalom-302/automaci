"""Modèle de la grille Automa Check : 8 rubriques de 15 points, soit 120 points.

SEUL endroit où la grille est décrite. Les clients la lisent par
``GET /api/v1/inspections/grid-template`` et ne la dupliquent pas.
Hypothèse de travail (CONTRAT.md, section 11) : à faire valider par un garage partenaire.

Ce module ne dépend de rien d'autre : il se teste seul.
"""

RESULTS = ('ok', 'a_surveiller', 'defaut', 'non_verifie')

_SECTIONS: tuple[tuple[str, str, tuple[str, ...]], ...] = (
    ('moteur', 'Moteur', (
        'Démarrage à froid',
        'Régularité du ralenti',
        'Bruits anormaux (claquements, sifflements)',
        "Fuites d'huile moteur",
        "Niveau et aspect de l'huile",
        'Niveau et aspect du liquide de refroidissement',
        'Durites et colliers',
        'Radiateur et ventilateur',
        "Courroie d'accessoires",
        'Distribution (date ou kilométrage du dernier remplacement)',
        "Fumées à l'échappement",
        "Ligne d'échappement et silencieux",
        'Supports moteur',
        "Filtre à air et circuit d'admission",
        'Turbo ou injection (montée en régime)',
    )),
    ('boite_transmission', 'Boîte et transmission', (
        'Passage des rapports à froid',
        'Passage des rapports à chaud',
        'Absence de patinage',
        "Embrayage ou convertisseur (point de patinage, à-coups)",
        "Niveau et aspect de l'huile de boîte",
        'Fuites de boîte ou de pont',
        'Bruits de boîte en roulant',
        'Commande de boîte (levier, sélecteur)',
        'Cardans et soufflets',
        'Arbre de transmission et croisillons',
        'Différentiel et pont',
        'Mode quatre roues motrices (si équipé)',
        "Vibrations à l'accélération",
        'Rétrogradage et kick-down',
        'Supports de boîte',
    )),
    ('chassis_carrosserie', 'Châssis et carrosserie', (
        'Longerons avant',
        'Longerons arrière',
        'Plancher et bas de caisse',
        'Passages de roues',
        "Traces de choc ou de redressage",
        'Alignement des ouvrants',
        'Jeux entre panneaux de carrosserie',
        'Corrosion perforante',
        'Soudures et points de structure',
        'Pare-chocs et fixations',
        'Pare-brise et vitrages',
        'Joints de portes et de coffre',
        'Charnières et serrures',
        'Soubassement (inspection sur pont)',
        'Points de levage et traverse avant',
    )),
    ('peinture', 'Peinture', (
        "Épaisseur de peinture : capot",
        "Épaisseur de peinture : aile avant gauche",
        "Épaisseur de peinture : aile avant droite",
        "Épaisseur de peinture : portes côté gauche",
        "Épaisseur de peinture : portes côté droit",
        "Épaisseur de peinture : aile arrière gauche",
        "Épaisseur de peinture : aile arrière droite",
        "Épaisseur de peinture : pavillon",
        "Épaisseur de peinture : hayon ou malle",
        'Différences de teinte entre panneaux',
        'Traces de mastic ou de ponçage',
        'Coulures et peau d’orange',
        'État du vernis',
        'Rayures profondes et impacts',
        'Éléments repeints (relevé du testeur)',
    )),
    ('trains_roulants_freinage', 'Trains roulants et freinage', (
        'Usure des pneus avant',
        'Usure des pneus arrière',
        "Âge et conformité des pneus",
        'Roue de secours et outillage',
        'Amortisseurs avant',
        'Amortisseurs arrière',
        'Rotules et biellettes de direction',
        'Triangles et silentblocs',
        'Roulements de roue',
        'Direction (jeu, assistance, bruits)',
        'Géométrie (tenue de cap)',
        'Disques et plaquettes avant',
        'Disques, plaquettes ou tambours arrière',
        'Flexibles et liquide de frein',
        'Frein de stationnement',
    )),
    ('electronique_obd', 'Électronique et diagnostic OBD', (
        'Lecture des codes défaut à la valise OBD',
        'Voyants au tableau de bord',
        'Cohérence du kilométrage (calculateurs)',
        'Batterie et circuit de charge',
        'Démarreur',
        'Feux avant',
        'Feux arrière, stop et clignotants',
        'Essuie-glaces et lave-glace',
        'Lève-vitres électriques',
        'Verrouillage centralisé et clés',
        'Climatisation (production de froid)',
        'Ventilation et chauffage',
        'Système audio et écran',
        'Capteurs et caméra de recul',
        'Airbags et prétensionneurs (voyant, calculateur)',
    )),
    ('habitacle', 'Habitacle', (
        'Sièges avant (état, réglages)',
        'Sièges arrière et banquette',
        'Ceintures de sécurité',
        'Garnitures de portes',
        'Ciel de toit',
        'Moquettes et tapis',
        "Traces d'humidité ou d'inondation",
        'Odeurs (moisi, brûlé, carburant)',
        'Volant et commandes',
        'Pédalier',
        'Tableau de bord et instrumentation',
        'Rétroviseurs intérieur et extérieurs',
        'Coffre et plage arrière',
        'Boîte à gants et rangements',
        'Éclairage intérieur',
    )),
    ('documents_identification', 'Documents et identification', (
        'Numéro de châssis frappé à froid',
        'Plaque constructeur',
        'Concordance du VIN avec la carte grise',
        'Carte grise (authenticité, titulaire)',
        'Déclaration en douane (véhicule importé)',
        'Visite technique en cours de validité',
        'Attestation d’assurance',
        'Vignette et taxes',
        "Carnet d'entretien",
        "Factures d'entretien",
        'Nombre de clés remises',
        "Plaques d'immatriculation",
        'Numéro moteur',
        'Absence d’opposition ou de gage déclaré',
        'Manuel du véhicule',
    )),
)

SECTION_KEYS: tuple[str, ...] = tuple(key for key, _label, _points in _SECTIONS)
SECTION_LABELS: dict[str, str] = {key: label for key, label, _points in _SECTIONS}
# Codes des points, rubrique par rubrique : « moteur_01 » ... « documents_identification_15 ».
SECTION_CODES: dict[str, tuple[str, ...]] = {
    key: tuple(f'{key}_{index:02d}' for index in range(1, len(points) + 1)) for key, _label, points in _SECTIONS
}
ALL_CODES: tuple[str, ...] = tuple(code for key in SECTION_KEYS for code in SECTION_CODES[key])
POINT_LABELS: dict[str, str] = {
    f'{key}_{index:02d}': label
    for key, _label, points in _SECTIONS
    for index, label in enumerate(points, start=1)
}
TOTAL_POINTS = len(ALL_CODES)


def grid_template() -> list[dict]:
    """Forme servie aux clients : ``[{key, label, points: [{code, label}]}]``."""
    return [
        {
            'key': key,
            'label': label,
            'points': [{'code': code, 'label': POINT_LABELS[code]} for code in SECTION_CODES[key]],
        }
        for key, label, _points in _SECTIONS
    ]


def _result(grid: dict, code: str) -> str:
    entry = grid.get(code) if grid else None
    result = entry.get('result') if isinstance(entry, dict) else None
    return result if result in RESULTS else 'non_verifie'


def _round_half_up(value: float) -> int:
    return int(value + 0.5)


def _score(grid: dict, codes: tuple[str, ...]) -> int:
    ok = sum(1 for code in codes if _result(grid, code) == 'ok')
    watch = sum(1 for code in codes if _result(grid, code) == 'a_surveiller')
    return _round_half_up(100 * (ok + 0.5 * watch) / len(codes))


def compute_score(grid: dict) -> int:
    """Score sur 100 : arrondi de 100 × (ok + 0,5 × à surveiller) / 120."""
    return _score(grid, ALL_CODES)


def section_scores(grid: dict) -> list[dict]:
    """Score de chaque rubrique : ``[{key, label, score}]``."""
    return [
        {'key': key, 'label': SECTION_LABELS[key], 'score': _score(grid, SECTION_CODES[key])}
        for key in SECTION_KEYS
    ]


def unknown_codes(grid: dict) -> list[str]:
    return sorted(code for code in grid if code not in POINT_LABELS)


def unverified_codes(grid: dict) -> list[str]:
    """Points absents ou laissés à « non vérifié » : ils bloquent la certification."""
    return [code for code in ALL_CODES if _result(grid, code) == 'non_verifie']


def demo_grid(watch: dict[str, str | None], defects: dict[str, str | None]) -> dict:
    """Grille complète pour le jeu de démonstration : les points cités sont « à surveiller »
    ou « défaut » (avec leur note éventuelle), tous les autres sont conformes."""
    grid: dict = {code: {'result': 'ok'} for code in ALL_CODES}
    for result, points in (('a_surveiller', watch), ('defaut', defects)):
        for code, note in points.items():
            if code not in POINT_LABELS:
                raise KeyError(f'Point inconnu de la grille : {code}')
            grid[code] = {'result': result, 'note': note} if note else {'result': result}
    return grid
