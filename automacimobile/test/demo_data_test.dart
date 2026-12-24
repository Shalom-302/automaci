import 'dart:typed_data';

import 'package:automaci/core/domain/upload_file.dart';
import 'package:automaci/core/error/exceptions.dart';
import 'package:automaci/features/auth/data/datasources/auth_remote_data_source_mock.dart';
import 'package:automaci/features/auth/domain/entities/auth_user.dart';
import 'package:automaci/features/collaborator/data/datasources/collaborator_mock_data_source.dart';
import 'package:automaci/features/collaborator/domain/entities/collaborator.dart';
import 'package:automaci/features/garage/data/datasources/garage_remote_data_source.dart';
import 'package:automaci/features/inspections/data/datasources/inspection_remote_data_source.dart';
import 'package:automaci/features/inspections/domain/entities/inspection.dart';
import 'package:automaci/features/sales/data/datasources/sale_remote_data_source.dart';
import 'package:automaci/features/sales/domain/entities/sale.dart';
import 'package:automaci/features/test_drives/data/datasources/test_drive_remote_data_source.dart';
import 'package:automaci/features/test_drives/domain/entities/test_drive.dart';
import 'package:automaci/features/vehicles/data/datasources/vehicle_mock_data_source.dart';
import 'package:automaci/features/vehicles/domain/entities/vehicle.dart';
import 'package:automaci/features/vehicles/domain/entities/vehicle_document.dart';
import 'package:automaci/features/vehicles/domain/entities/vehicle_filter.dart';
import 'package:automaci/shared/mock/mock_store.dart';
import 'package:flutter_test/flutter_test.dart';

/// Le jeu de démonstration du contrat (section 9) et les trois parcours
/// déroulés hors ligne sur les datasources simulées.
void main() {
  final store = MockStore.instance;

  AuthUser account(String phone) =>
      AuthRemoteDataSourceMock.demoAccounts.firstWhere((u) => u.phone == phone);

  void signIn(String phone) => store.currentUser = account(phone);

  final file = UploadFile(name: 'piece.jpg', bytes: Uint8List.fromList([1, 2, 3]));
  final pdf = UploadFile(name: 'rapport.pdf', bytes: Uint8List.fromList([1, 2, 3]));

  test('les 6 comptes de démonstration portent les bons rôles', () {
    final byPhone = {
      for (final u in AuthRemoteDataSourceMock.demoAccounts) u.phone: u.roles,
    };
    expect(byPhone.keys, [
      for (var i = 1; i <= 6; i++) '225070000000$i',
    ]);
    expect(byPhone['2250700000001'], contains('admin'));
    expect(byPhone['2250700000002'], ['user']);
    expect(byPhone['2250700000003'], contains('collaborator'));
    // Koffi Yao : KYC en attente, donc pas encore collaborateur.
    expect(byPhone['2250700000004'], ['user']);
    expect(byPhone['2250700000005'], contains('garage'));
    expect(byPhone['2250700000006'], contains('garage'));
    expect(account('2250700000004').fullName, 'Koffi Yao');
  });

  test('le parc compte 10 véhicules aux statuts du contrat', () {
    expect(store.vehicles.map((v) => v.id), [for (var i = 1; i <= 10; i++) i]);
    int count(VehicleStatus s) => store.vehicles.where((v) => v.status == s).length;
    expect(count(VehicleStatus.publie), 6);
    expect(count(VehicleStatus.soumis), 1);
    expect(count(VehicleStatus.brouillon), 1);
    expect(count(VehicleStatus.vendu), 2);
    expect(store.vehicles.every((v) => v.ownerId == MockStore.parcId), isTrue);

    final rav4 = store.vehicleById(1)!;
    expect(rav4.title, 'Toyota RAV4 2019');
    expect(rav4.price, 14500000);
    expect(rav4.inspectionScore, 92);
    expect(rav4.inspectedBy, 'Garage Expert Marcory');
    expect(rav4.isFeatured && rav4.vinVerified && rav4.customsVerified, isTrue);
    expect(store.vehicleById(2)!.inspectionScore, 88);
    expect(store.vehicleById(3)!.isInspected, isFalse);
    // Photos absentes dans le jeu de démonstration : vignette neutre.
    expect(store.vehicles.every((v) => v.photos.isEmpty), isTrue);
  });

  test('le catalogue public ne montre que les publiés, le Top Parc en tête', () async {
    store.currentUser = null;
    final source = VehicleMockDataSource();
    final list = await source.getVehicles(const VehicleFilter());
    expect(list.items.map((v) => v.id), [1, 2, 3, 4, 5, 6]);

    final inspected = await source.getVehicles(const VehicleFilter(inspectedOnly: true));
    expect(inspected.items.map((v) => v.id), [1, 2]);

    final cheap = await source.getVehicles(
      const VehicleFilter(priceMax: 8000000, sort: VehicleSort.priceAsc),
    );
    expect(cheap.items.map((v) => v.id), [5, 3]);

    // Un brouillon n'est pas visible du public, un vendu l'est par lien direct.
    await expectLater(source.getVehicle(8), throwsA(isA<ServerException>()));
    expect((await source.getVehicle(9)).status, VehicleStatus.vendu);
  });

  test('la cote Corolla 2016 s\'appuie sur 3 références', () async {
    final source = VehicleMockDataSource();
    final cote = await source.getCote(brand: 'toyota', model: 'corolla', year: 2016);
    expect(cote.count, 3);
    expect((cote.low, cote.median, cote.high), (5800000, 6900000, 7600000));
    final none = await source.getCote(brand: 'Suzuki', model: 'Swift', year: 2017);
    expect(none.hasEstimate, isFalse);
  });

  test('parcours acheteuse : démarches d\'Awa, favori, alerte, essai, inspection, vente', () async {
    signIn('2250700000002');
    final vehicles = VehicleMockDataSource();
    final testDrives = TestDriveMockDataSource();
    final inspections = InspectionMockDataSource();
    final sales = SaleMockDataSource();

    // État initial du contrat.
    final myDrives = await testDrives.getMine();
    expect(myDrives.single.vehicleId, 3);
    expect(myDrives.single.status, TestDriveStatus.confirme);
    final mine = await inspections.getMine();
    expect(
      {for (final i in mine) i.vehicleId: i.status},
      {1: InspectionStatus.certifiee, 4: InspectionStatus.enCours},
    );
    expect((await sales.getMine()).single.vehicleId, 5);
    final alert = (await vehicles.getAlerts()).single;
    expect((alert.brand, alert.model, alert.inspectedOnly), ('Toyota', 'RAV4', true));

    // Inspection en cours : frise à mi-chemin, grille masquée à l'acheteuse.
    final running = await inspections.getInspection(2);
    expect(running.garageName, 'Centre Diag Cocody');
    expect(running.grid, isEmpty);
    expect(
      {for (final s in running.timeline) s.key: s.done},
      {
        'collecte': true,
        'preuves': true,
        'paiement': true,
        'garage': true,
        'rapport': false,
        'cession': false,
      },
    );
    // Inspection certifiée : score, grille complète, rapport ouvrable.
    final certified = await inspections.getInspection(1);
    expect(certified.score, 92);
    expect(certified.grid, hasLength(120));
    final report = await inspections.downloadReport(1);
    expect(String.fromCharCodes(report.bytes.take(5)), '%PDF-');

    // Favori puis nouvelle alerte.
    expect(await vehicles.setFavorite(2, favorite: true), isTrue);
    expect((await vehicles.getFavorites()).map((v) => v.id), [2]);
    expect((await vehicles.getVehicle(2)).isFavorite, isTrue);

    // Une seule demande d'essai active par véhicule.
    final when = DateTime.now().add(const Duration(days: 3));
    await expectLater(
      testDrives.request(vehicleId: 3, kind: TestDriveKind.essai, scheduledAt: when),
      throwsA(isA<ServerException>()),
    );
    final drive = await testDrives.request(
      vehicleId: 6,
      kind: TestDriveKind.videoWhatsapp,
      scheduledAt: when,
    );
    expect(drive.status, TestDriveStatus.demande);
    expect((await testDrives.cancel(drive.id)).status, TestDriveStatus.annule);

    // Commande d'inspection, puis annulation tant qu'elle n'est pas payée.
    final ordered = await inspections.order(6);
    expect(ordered.status, InspectionStatus.commandee);
    expect(ordered.price, 35000);
    expect((await inspections.cancel(ordered.id)).status, InspectionStatus.annulee);

    // Vente : séquestre imposé au-delà de 5 M, une seule vente ouverte par véhicule.
    await expectLater(
      sales.open(
        vehicleId: 6,
        agreedPrice: 9500000,
        paymentMethod: PaymentMethod.virement,
        buyerFullName: 'Awa Koné',
        buyerIdNumber: 'CI001',
      ),
      throwsA(isA<ServerException>()),
    );
    await expectLater(
      sales.open(
        vehicleId: 5,
        agreedPrice: 3900000,
        paymentMethod: PaymentMethod.virement,
        buyerFullName: 'Awa Koné',
        buyerIdNumber: 'CI001',
      ),
      throwsA(isA<ServerException>()),
    );
    final sale = await sales.open(
      vehicleId: 6,
      agreedPrice: 9500000,
      paymentMethod: PaymentMethod.sequestre,
      buyerFullName: 'Awa Koné',
      buyerIdNumber: 'CI001',
    );
    expect(sale.commissionAmount, 237500);
    expect((await sales.cancel(sale.id)).status, SaleStatus.annulee);
  });

  test('parcours collaborateur : tableau de bord, essai, dossier, soumission, vente', () async {
    signIn('2250700000003');
    final collaborator = CollaboratorMockDataSource();
    final testDrives = TestDriveMockDataSource();
    final sales = SaleMockDataSource();

    final dashboard = await collaborator.getDashboard();
    expect(dashboard.totalVehicles, 10);
    expect(dashboard.count(VehicleStatus.publie), 6);
    expect(dashboard.salesOpen, 1);
    expect(dashboard.commissionValidee, 145000);
    expect((await collaborator.getProfile())!.kycStatus, KycStatus.approuve);

    // Essai d'Awa sur la Corolla : confirmé, puis marqué effectué.
    final received = await testDrives.getReceived();
    expect(received.any((t) => t.vehicleId == 3 && t.buyerName == 'Awa Koné'), isTrue);
    final done = await testDrives.updateStatus(1, TestDriveStatus.effectue);
    expect(done.status, TestDriveStatus.effectue);

    // Le Hilux (brouillon, local) : dossier incomplet → soumission refusée.
    final before = await collaborator.getDocuments(8);
    expect(before.missing, isNot(contains(VehicleDocumentKind.douane)));
    expect(before.missing, hasLength(4));
    await expectLater(collaborator.submit(8), throwsA(isA<ServerException>()));

    for (final kind in before.missing) {
      await collaborator.uploadDocument(8, kind, file);
    }
    for (var i = 0; i < 4; i++) {
      await collaborator.addPhoto(8, file);
    }
    expect((await collaborator.getDocuments(8)).missing, isEmpty);
    final submitted = await collaborator.submit(8);
    expect(submitted.status, VehicleStatus.soumis);
    // Une fois soumis, le véhicule n'est plus modifiable.
    await expectLater(collaborator.addPhoto(8, file), throwsA(isA<ServerException>()));

    // Création d'un véhicule importé : la douane devient obligatoire.
    final created = await collaborator.createVehicle(
      const VehicleInput(
        brand: 'Nissan',
        model: 'Qashqai',
        year: 2019,
        fuel: FuelType.essence,
        transmission: Transmission.automatique,
        mileageKm: 70000,
        price: 9800000,
        commune: 'Cocody',
        origin: VehicleOrigin.importe,
      ),
    );
    expect(created.status, VehicleStatus.brouillon);
    expect(
      (await collaborator.getDocuments(created.id)).missing,
      contains(VehicleDocumentKind.douane),
    );

    // Conclusion de la vente d'Awa : acte archivé, véhicule vendu.
    final concluded = await sales.conclude(
      1,
      sellerFullName: 'Parc Auto Riviera',
      sellerIdNumber: 'CI-ABJ-2019-B-12345',
    );
    expect(concluded.status, SaleStatus.conclue);
    expect(concluded.deedSha256, hasLength(64));
    expect(store.vehicleById(5)!.status, VehicleStatus.vendu);
    final deed = await sales.downloadDeed(1);
    expect(deed.contentType, 'application/pdf');
  });

  test('un compte sans rôle collaborateur n\'accède pas à l\'espace collaborateur', () async {
    signIn('2250700000004');
    final collaborator = CollaboratorMockDataSource();
    await expectLater(collaborator.getDashboard(), throwsA(isA<ServerException>()));
    final profile = await collaborator.getProfile();
    expect(profile!.kycStatus, KycStatus.enAttente);
    expect(profile.isComplete, isTrue);
  });

  test('parcours garage : grille, rapport, signature, report du score sur la fiche', () async {
    signIn('2250700000006');
    final garage = GarageMockDataSource();
    expect((await garage.getMe()).name, 'Centre Diag Cocody');
    final mission = (await garage.getMissions()).single;
    expect(mission.vehicleId, 4);
    expect(mission.status, InspectionStatus.enCours);
    expect(mission.documents, isNotEmpty);
    // Garage Expert Marcory ne voit pas cette mission.
    await expectLater(
      () async {
        signIn('2250700000005');
        try {
          await GarageMockDataSource().saveGrid(2, const GridSubmission(grid: {}));
        } finally {
          signIn('2250700000006');
        }
      }(),
      throwsA(isA<ServerException>()),
    );

    // Signature refusée tant que la grille est incomplète ou le rapport absent.
    await expectLater(garage.certify(2), throwsA(isA<ServerException>()));

    final full = {
      for (final s in store.gridTemplate)
        for (final p in s.points) p.code: const PointEntry(result: PointResult.ok),
    };
    final codes = full.keys.toList();
    for (final code in codes.take(20)) {
      full[code] = const PointEntry(result: PointResult.aSurveiller);
    }
    await garage.saveGrid(
      2,
      GridSubmission(
        grid: full,
        obdCodes: const ['P0171'],
        realMileageKm: 75400,
        vinVerified: true,
        customsVerified: true,
        summary: 'Bon état.',
      ),
    );
    await expectLater(garage.certify(2), throwsA(isA<ServerException>()));
    final withReport = await garage.uploadReport(2, pdf);
    expect(withReport.status, InspectionStatus.rapportDepose);
    final certified = await garage.certify(2);
    expect(certified.status, InspectionStatus.certifiee);
    // (100 + 10) / 120 = 91,67 → 92.
    expect(certified.score, 92);

    final sportage = store.vehicleById(4)!;
    expect(sportage.inspectionScore, 92);
    expect(sportage.inspectedBy, 'Centre Diag Cocody');
    expect(sportage.vinVerified, isTrue);
    // Après certification, plus rien n'est modifiable.
    await expectLater(
      garage.saveGrid(2, GridSubmission(grid: full)),
      throwsA(isA<ServerException>()),
    );
  });

  test('sans session, une action réservée répond comme un 401', () async {
    store.currentUser = null;
    await expectLater(
      VehicleMockDataSource().setFavorite(1, favorite: true),
      throwsA(isA<UnauthorizedException>()),
    );
    await expectLater(
      InspectionMockDataSource().order(1),
      throwsA(isA<UnauthorizedException>()),
    );
  });
}
