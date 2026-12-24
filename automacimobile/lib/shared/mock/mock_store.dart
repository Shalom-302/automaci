import '../../core/error/exceptions.dart';
import '../../features/auth/domain/entities/auth_user.dart';
import '../../features/collaborator/domain/entities/collaborator.dart';
import '../../features/garage/domain/entities/garage.dart';
import '../../features/inspections/domain/entities/grid_rules.dart';
import '../../features/inspections/domain/entities/inspection.dart';
import '../../features/sales/domain/entities/sale.dart';
import '../../features/test_drives/domain/entities/test_drive.dart';
import '../../features/vehicles/domain/entities/market.dart';
import '../../features/vehicles/domain/entities/vehicle.dart';
import '../../features/vehicles/domain/entities/vehicle_document.dart';

/// « Base de données » en mémoire partagée par toutes les *datasources*
/// simulées (`AppEnvironment.useMockData == true`).
///
/// Un seul magasin pour toute l'app : ce qu'un écran crée se retrouve dans
/// les autres. Les données sont perdues au redémarrage. Les identifiants
/// sont des ENTIERS, comme ceux du backend.
///
/// Contenu : le jeu de démonstration du contrat (section 9), identique à
/// celui de `backend/seed.py`.
class MockStore {
  MockStore._() {
    _seed();
  }

  static final MockStore instance = MockStore._();

  // --- Comptes de démonstration (mêmes numéros que le seed du backend) ---
  static const int adminId = 1;
  static const int awaId = 2;
  static const int parcId = 3;
  static const int koffiId = 4;
  static const int garageMarcoryUserId = 5;
  static const int garageCocodyUserId = 6;

  /// Acheteur tiers des ventes déjà conclues (hors comptes de démonstration).
  static const int otherBuyerId = 90;

  /// Forfait Automa Check et taux de commission (réglages du contrat).
  static const int inspectionPrice = 35000;
  static const double commissionRate = 2.5;

  /// Utilisateur connecté en mode simulé (`null` = personne, ou application
  /// redémarrée : la session vient alors du stockage de l'appareil).
  AuthUser? currentUser;

  /// Identifiant de l'utilisateur connecté, ou 401 comme le ferait l'API.
  int get userId {
    final user = currentUser;
    if (user == null) {
      throw const UnauthorizedException(
        message: 'Connectez-vous pour continuer.',
      );
    }
    return user.id;
  }

  final Map<int, String> userNames = {
    adminId: 'Équipe AutomaCI',
    awaId: 'Awa Koné',
    parcId: 'Parc Auto Riviera',
    koffiId: 'Koffi Yao',
    garageMarcoryUserId: 'Garage Expert Marcory',
    garageCocodyUserId: 'Centre Diag Cocody',
    otherBuyerId: 'Client AutomaCI',
  };

  final Map<int, String> userPhones = {
    awaId: '2250700000002',
    parcId: '2250700000003',
    koffiId: '2250700000004',
    otherBuyerId: '2250700000090',
  };

  final List<Vehicle> vehicles = [];
  final Map<int, Set<int>> favorites = {};
  final Map<int, List<SearchAlert>> alerts = {};
  final List<TestDrive> testDrives = [];
  final List<Inspection> inspections = [];
  final List<Sale> sales = [];
  final Map<int, CollaboratorProfile> profiles = {};
  final Map<int, List<VehicleDocument>> vehicleDocuments = {};
  final List<Garage> garages = [];

  /// Compte (utilisateur) de chaque garage : `garage.id → user.id`.
  final Map<int, int> garageUsers = {};

  /// Modèle de grille de démonstration : 8 rubriques de 15 points. Le vrai
  /// modèle (libellés métier) vit côté serveur, on ne le duplique pas ici.
  late final List<GridSection> gridTemplate = [
    for (final (key, label) in const [
      ('moteur', 'Moteur'),
      ('boite_transmission', 'Boîte et transmission'),
      ('chassis_carrosserie', 'Châssis et carrosserie'),
      ('peinture', 'Peinture'),
      ('trains_roulants_freinage', 'Trains roulants et freinage'),
      ('electronique_obd', 'Électronique et OBD'),
      ('habitacle', 'Habitacle'),
      ('documents_identification', 'Documents et identification'),
    ])
      GridSection(
        key: key,
        label: label,
        points: [
          for (var i = 1; i <= 15; i++)
            GridPoint(
              code: '${key}_${i.toString().padLeft(2, '0')}',
              label: '$label · point $i',
            ),
        ],
      ),
  ];

  int _sequence = 100;

  /// Prochain identifiant libre pour un objet créé en mode simulé.
  int nextId() => _sequence++;

  /// Empreinte factice (64 caractères hexadécimaux) pour une pièce simulée.
  String fakeSha256(int seed) {
    final buffer = StringBuffer();
    var value = seed * 2654435761 + 97;
    while (buffer.length < 64) {
      value = (value * 1103515245 + 12345) & 0x7fffffff;
      buffer.write(value.toRadixString(16).padLeft(8, '0'));
    }
    return buffer.toString().substring(0, 64);
  }

  Vehicle? vehicleById(int id) {
    for (final v in vehicles) {
      if (v.id == id) return v;
    }
    return null;
  }

  void replaceVehicle(Vehicle vehicle) {
    final index = vehicles.indexWhere((v) => v.id == vehicle.id);
    if (index >= 0) vehicles[index] = vehicle;
  }

  Garage? garageOfUser(int userId) {
    for (final g in garages) {
      if (garageUsers[g.id] == userId) return g;
    }
    return null;
  }

  /// Frise « suivi en direct » d'une inspection, reconstruite depuis son état.
  List<TimelineStep> timelineOf(Inspection i) {
    final concluded = sales
        .where((s) => s.vehicleId == i.vehicleId && s.status == SaleStatus.conclue)
        .firstOrNull;
    return [
      TimelineStep(
        key: 'collecte',
        label: 'Pièces du véhicule archivées',
        done: true,
        at: i.createdAt,
      ),
      TimelineStep(
        key: 'preuves',
        label: 'Dossier déclaré complet',
        done: true,
        at: i.createdAt,
      ),
      TimelineStep(
        key: 'paiement',
        label: 'Paiement du forfait confirmé',
        done: i.paidAt != null,
        at: i.paidAt,
      ),
      TimelineStep(
        key: 'garage',
        label: 'Véhicule au garage',
        done: i.startedAt != null,
        at: i.startedAt,
      ),
      TimelineStep(
        key: 'rapport',
        label: 'Rapport certifié',
        done: i.certifiedAt != null,
        at: i.certifiedAt,
      ),
      TimelineStep(
        key: 'cession',
        label: 'Acte de cession',
        done: concluded != null,
        at: concluded?.concludedAt,
      ),
    ];
  }

  // -------------------------------------------------------------------------
  // Jeu de démonstration (contrat, section 9)
  // -------------------------------------------------------------------------

  /// Grille complète : [watch] points « à surveiller », [faults] défauts,
  /// le reste conforme.
  Map<String, PointEntry> _fullGrid({required int watch, required int faults}) {
    final codes = [
      for (final s in gridTemplate) ...s.points.map((p) => p.code),
    ];
    return {
      for (var i = 0; i < codes.length; i++)
        codes[i]: PointEntry(
          result: i < faults
              ? PointResult.defaut
              : i < faults + watch
                  ? PointResult.aSurveiller
                  : PointResult.ok,
        ),
    };
  }

  void _seed() {
    final now = DateTime.now();
    const owner = VehicleOwner(
      id: parcId,
      fullName: 'Parc Auto Riviera',
      businessName: 'Parc Auto Riviera',
      whatsapp: '2250700000003',
      kycStatus: 'approuve',
    );

    Vehicle car(
      int id,
      String brand,
      String model,
      int year,
      FuelType fuel,
      Transmission transmission,
      int km,
      int price,
      String commune,
      VehicleOrigin origin,
      VehicleStatus status, {
      bool featured = false,
      String? vin,
    }) =>
        Vehicle(
          id: id,
          ownerId: parcId,
          brand: brand,
          model: model,
          year: year,
          fuel: fuel,
          transmission: transmission,
          mileageKm: km,
          price: price,
          commune: commune,
          origin: origin,
          status: status,
          isFeatured: featured,
          vin: vin,
          description:
              'Véhicule suivi par Parc Auto Riviera. Dossier de pièces archivé '
              'chez AutomaCI, essai possible sur rendez-vous.',
          publishedAt: status == VehicleStatus.publie ||
                  status == VehicleStatus.vendu
              ? now.subtract(Duration(days: 3 + id))
              : null,
          owner: owner,
        );

    const e = FuelType.essence;
    const d = FuelType.diesel;
    const auto = Transmission.automatique;
    const man = Transmission.manuelle;
    const imp = VehicleOrigin.importe;
    const loc = VehicleOrigin.local;
    const pub = VehicleStatus.publie;

    final grid92 = _fullGrid(watch: 12, faults: 4);
    final grid88 = _fullGrid(watch: 11, faults: 9);
    final certified1 = now.subtract(const Duration(days: 6));
    final certified2 = now.subtract(const Duration(days: 12));

    InspectionSummary summary(Map<String, PointEntry> grid, DateTime at, int seed) =>
        InspectionSummary(
          score: GridRules.score(grid.values),
          garage: 'Garage Expert Marcory',
          date: at,
          vinVerified: true,
          customsVerified: true,
          reportSha256: fakeSha256(seed),
          sections: GridRules.sectionScores(gridTemplate, grid),
        );

    vehicles.addAll([
      car(1, 'Toyota', 'RAV4', 2019, e, auto, 62000, 14500000, 'Cocody', imp, pub,
              featured: true, vin: 'JTMRFREV5KD012345')
          .copyWith(
        inspectionScore: GridRules.score(grid92.values),
        inspectedBy: 'Garage Expert Marcory',
        inspectedAt: certified1,
        vinVerified: true,
        customsVerified: true,
        inspection: summary(grid92, certified1, 501),
      ),
      car(2, 'Hyundai', 'Tucson', 2020, d, auto, 48000, 16800000, 'Marcory', imp, pub,
              vin: 'KMHJ3814GLU123456')
          .copyWith(
        inspectionScore: GridRules.score(grid88.values),
        inspectedBy: 'Garage Expert Marcory',
        inspectedAt: certified2,
        vinVerified: true,
        customsVerified: true,
        inspection: summary(grid88, certified2, 503),
      ),
      car(3, 'Toyota', 'Corolla', 2016, e, auto, 98000, 6900000, 'Yopougon', loc, pub),
      car(4, 'Kia', 'Sportage', 2018, d, auto, 75000, 11200000, 'Cocody', imp, pub),
      car(5, 'Suzuki', 'Swift', 2017, e, man, 84000, 3900000, 'Koumassi', loc, pub),
      car(6, 'Mercedes', 'C200', 2015, e, auto, 110000, 9500000, 'Marcory', imp, pub),
      car(7, 'Peugeot', '3008', 2018, d, auto, 69000, 10400000, 'Cocody', imp,
          VehicleStatus.soumis),
      car(8, 'Toyota', 'Hilux', 2017, d, man, 130000, 13000000, 'Yopougon', loc,
          VehicleStatus.brouillon),
      car(9, 'Toyota', 'Corolla', 2015, e, auto, 120000, 5800000, 'Yopougon', loc,
          VehicleStatus.vendu),
      car(10, 'Toyota', 'Corolla', 2017, e, auto, 90000, 7600000, 'Cocody', loc,
          VehicleStatus.vendu),
    ]);

    // Pièces archivées : dossier complet partout, sauf le brouillon (n° 8).
    var docId = 1;
    for (final v in vehicles) {
      final kinds = v.id == 8
          ? const [VehicleDocumentKind.carteGrise, VehicleDocumentKind.assurance]
          : DocumentChecklist.required(v.origin);
      vehicleDocuments[v.id] = [
        for (final kind in kinds)
          VehicleDocument(
            id: docId,
            kind: kind,
            sha256: fakeSha256(docId++),
            uploadedAt: now.subtract(Duration(days: 20 + v.id)),
            latitude: 5.3484,
            longitude: -3.9785,
          ),
      ];
    }

    garages.addAll(const [
      Garage(
        id: 1,
        name: 'Garage Expert Marcory',
        commune: 'Marcory',
        address: 'Boulevard VGE, Marcory Zone 4',
        phone: '2250700000005',
      ),
      Garage(
        id: 2,
        name: 'Centre Diag Cocody',
        commune: 'Cocody',
        address: 'Rue des Jardins, Cocody II Plateaux',
        phone: '2250700000006',
      ),
    ]);
    garageUsers[1] = garageMarcoryUserId;
    garageUsers[2] = garageCocodyUserId;

    profiles[parcId] = CollaboratorProfile(
      id: 1,
      kind: CollaboratorKind.parc,
      businessName: 'Parc Auto Riviera',
      zone: 'Cocody',
      whatsapp: '2250700000003',
      kycStatus: KycStatus.approuve,
      charterAcceptedAt: now.subtract(const Duration(days: 60)),
      documents: [
        for (final (i, kind) in const [
          KycDocumentKind.rccm,
          KycDocumentKind.dfe,
          KycDocumentKind.pieceIdentite,
        ].indexed)
          KycDocument(
            kind: kind,
            sha256: fakeSha256(700 + i),
            uploadedAt: now.subtract(const Duration(days: 60)),
          ),
      ],
    );
    profiles[koffiId] = CollaboratorProfile(
      id: 2,
      kind: CollaboratorKind.independant,
      zone: 'Yopougon',
      whatsapp: '2250700000004',
      charterAcceptedAt: now.subtract(const Duration(days: 2)),
      documents: [
        for (final (i, kind) in const [
          KycDocumentKind.pieceIdentite,
          KycDocumentKind.selfie,
        ].indexed)
          KycDocument(
            kind: kind,
            sha256: fakeSha256(710 + i),
            uploadedAt: now.subtract(const Duration(days: 2)),
          ),
      ],
    );

    // --- Démarches d'Awa ---
    testDrives.add(
      TestDrive(
        id: 1,
        vehicleId: 3,
        buyerId: awaId,
        kind: TestDriveKind.essai,
        scheduledAt: DateTime(now.year, now.month, now.day, 10)
            .add(const Duration(days: 2)),
        status: TestDriveStatus.confirme,
        vehicle: VehicleBrief.of(vehicles[2]),
        note: 'Je viens avec un proche.',
        buyerName: 'Awa Koné',
        buyerPhone: '2250700000002',
      ),
    );

    final template = gridTemplate;
    inspections.addAll([
      Inspection(
        id: 1,
        vehicleId: 1,
        buyerId: awaId,
        price: inspectionPrice,
        status: InspectionStatus.certifiee,
        vehicle: VehicleBrief.of(vehicles[0]),
        garageId: 1,
        garageName: 'Garage Expert Marcory',
        paymentReference: 'WAVE-AC-0001',
        createdAt: certified1.subtract(const Duration(days: 4)),
        paidAt: certified1.subtract(const Duration(days: 3)),
        assignedAt: certified1.subtract(const Duration(days: 3)),
        startedAt: certified1.subtract(const Duration(days: 1)),
        reportAt: certified1,
        certifiedAt: certified1,
        grid: grid92,
        score: GridRules.score(grid92.values),
        obdCodes: const ['P0420'],
        realMileageKm: 62300,
        vinVerified: true,
        customsVerified: true,
        summary: 'Véhicule sain et bien entretenu. Catalyseur à surveiller, '
            'plaquettes avant à prévoir sous 10 000 km.',
        reportSha256: fakeSha256(501),
        hasReport: true,
      ),
      Inspection(
        id: 2,
        vehicleId: 4,
        buyerId: awaId,
        price: inspectionPrice,
        status: InspectionStatus.enCours,
        vehicle: VehicleBrief.of(vehicles[3]),
        garageId: 2,
        garageName: 'Centre Diag Cocody',
        paymentReference: 'WAVE-AC-0002',
        createdAt: now.subtract(const Duration(days: 2)),
        paidAt: now.subtract(const Duration(days: 1, hours: 20)),
        assignedAt: now.subtract(const Duration(days: 1, hours: 20)),
        startedAt: now.subtract(const Duration(hours: 3)),
        grid: {
          for (final p in template.first.points)
            p.code: const PointEntry(result: PointResult.ok),
        },
      ),
      Inspection(
        id: 3,
        vehicleId: 2,
        buyerId: otherBuyerId,
        price: inspectionPrice,
        status: InspectionStatus.certifiee,
        vehicle: VehicleBrief.of(vehicles[1]),
        garageId: 1,
        garageName: 'Garage Expert Marcory',
        paymentReference: 'WAVE-AC-0003',
        createdAt: certified2.subtract(const Duration(days: 4)),
        paidAt: certified2.subtract(const Duration(days: 3)),
        assignedAt: certified2.subtract(const Duration(days: 3)),
        startedAt: certified2.subtract(const Duration(days: 1)),
        reportAt: certified2,
        certifiedAt: certified2,
        grid: grid88,
        score: GridRules.score(grid88.values),
        realMileageKm: 48200,
        vinVerified: true,
        customsVerified: true,
        summary: 'Bon état général. Quelques retouches de peinture, pneus '
            'arrière à remplacer.',
        reportSha256: fakeSha256(503),
        hasReport: true,
      ),
    ]);

    Sale sale(int id, int vehicleIndex, int buyerId, String buyerName,
        PaymentMethod method, SaleStatus status, CommissionStatus commission,
        {DateTime? concludedAt}) {
      final v = vehicles[vehicleIndex];
      return Sale(
        id: id,
        vehicleId: v.id,
        buyerId: buyerId,
        collaboratorId: parcId,
        agreedPrice: v.price,
        paymentMethod: method,
        buyerFullName: buyerName,
        buyerIdNumber: 'CI00${id}4521987',
        status: status,
        vehicle: VehicleBrief.of(v),
        sellerFullName: concludedAt == null ? null : 'Parc Auto Riviera',
        sellerIdNumber: concludedAt == null ? null : 'CI-ABJ-2019-B-12345',
        concludedAt: concludedAt,
        deedSha256: concludedAt == null ? null : fakeSha256(800 + id),
        commissionRate: commissionRate,
        commissionAmount: SaleRules.commission(v.price, commissionRate),
        commissionStatus: commission,
        createdAt: (concludedAt ?? now).subtract(const Duration(days: 3)),
      );
    }

    sales.addAll([
      sale(1, 4, awaId, 'Awa Koné', PaymentMethod.virement, SaleStatus.ouverte,
          CommissionStatus.estimee),
      sale(2, 8, otherBuyerId, 'Client AutomaCI', PaymentMethod.sequestre,
          SaleStatus.conclue, CommissionStatus.validee,
          concludedAt: now.subtract(const Duration(days: 15))),
      sale(3, 9, otherBuyerId, 'Client AutomaCI', PaymentMethod.sequestre,
          SaleStatus.conclue, CommissionStatus.estimee,
          concludedAt: now.subtract(const Duration(days: 8))),
    ]);

    alerts[awaId] = [
      const SearchAlert(id: 1, brand: 'Toyota', model: 'RAV4', inspectedOnly: true),
    ];
  }
}
