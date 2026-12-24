import 'dart:typed_data';

import 'package:automaci/core/domain/upload_file.dart';
import 'package:automaci/core/error/failures.dart';
import 'package:automaci/features/collaborator/domain/entities/collaborator.dart';
import 'package:automaci/features/collaborator/domain/usecases/collaborator_usecases.dart';
import 'package:automaci/features/garage/domain/usecases/garage_usecases.dart';
import 'package:automaci/features/inspections/domain/entities/grid_rules.dart';
import 'package:automaci/features/inspections/domain/entities/inspection.dart';
import 'package:automaci/features/sales/domain/entities/sale.dart';
import 'package:automaci/features/sales/domain/usecases/sale_usecases.dart';
import 'package:automaci/features/test_drives/domain/entities/test_drive.dart';
import 'package:automaci/features/test_drives/domain/usecases/test_drive_usecases.dart';
import 'package:automaci/features/vehicles/domain/entities/market.dart';
import 'package:automaci/features/vehicles/domain/entities/vehicle.dart';
import 'package:automaci/features/vehicles/domain/entities/vehicle_document.dart';
import 'package:automaci/features/vehicles/domain/entities/vehicle_filter.dart';
import 'package:automaci/shared/mock/mock_store.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/throwing_repositories.dart';

void main() {
  group('Séquestre obligatoire au-delà de 5 000 000 FCFA', () {
    test('le seuil est strict : 5 000 000 reste libre, 5 000 001 impose le séquestre', () {
      expect(SaleRules.requiresEscrow(4999999), isFalse);
      expect(SaleRules.requiresEscrow(5000000), isFalse);
      expect(SaleRules.requiresEscrow(5000001), isTrue);
    });

    test('au-delà du seuil, seul le séquestre est proposé et admis', () {
      expect(SaleRules.allowedMethods(3900000), PaymentMethod.values);
      expect(SaleRules.allowedMethods(14500000), [PaymentMethod.sequestre]);
      expect(SaleRules.validate(14500000, PaymentMethod.virement), isNotNull);
      expect(SaleRules.validate(14500000, PaymentMethod.chequeBanque), isNotNull);
      expect(SaleRules.validate(14500000, PaymentMethod.sequestre), isNull);
      expect(SaleRules.validate(3900000, PaymentMethod.virement), isNull);
      expect(SaleRules.validate(0, PaymentMethod.sequestre), isNotNull);
    });

    test('la commission est 2,5 % du prix convenu, arrondie au franc', () {
      expect(SaleRules.commission(5800000, 2.5), 145000);
      expect(SaleRules.commission(3900001, 2.5), 97500);
    });

    test('ouvrir un dossier à 14,5 M par virement est refusé sans appel réseau', () async {
      final useCase = OpenSaleUseCase(ThrowingSaleRepository());
      final result = await useCase((
        vehicleId: 1,
        agreedPrice: 14500000,
        paymentMethod: PaymentMethod.virement,
        buyerFullName: 'Awa Koné',
        buyerIdNumber: 'CI001',
      ));
      expect(result.isLeft(), isTrue);
      expect(result.getLeft().toNullable(), isA<ValidationFailure>());
    });

    test('l\'identité de l\'acheteur est exigée', () async {
      final result = await OpenSaleUseCase(ThrowingSaleRepository())((
        vehicleId: 5,
        agreedPrice: 3900000,
        paymentMethod: PaymentMethod.virement,
        buyerFullName: ' ',
        buyerIdNumber: '',
      ));
      expect(result.getLeft().toNullable(), isA<ValidationFailure>());
    });
  });

  group('Score et frise d\'une inspection', () {
    PointEntry e(PointResult r) => PointEntry(result: r);

    test('score = arrondi de 100 × (ok + 0,5 × à surveiller) / 120', () {
      final grid = [
        ...List.filled(104, e(PointResult.ok)),
        ...List.filled(12, e(PointResult.aSurveiller)),
        ...List.filled(4, e(PointResult.defaut)),
      ];
      // (104 + 6) / 120 = 91,67 → 92.
      expect(GridRules.score(grid), 92);
      expect(GridRules.score(List.filled(120, e(PointResult.ok))), 100);
      expect(GridRules.score(List.filled(120, e(PointResult.defaut))), 0);
      expect(GridRules.score(List.filled(120, e(PointResult.nonVerifie))), 0);
      expect(GridRules.score(const []), 0);
    });

    test('la grille de démonstration compte 8 rubriques de 15 points', () {
      final template = MockStore.instance.gridTemplate;
      expect(template, hasLength(8));
      expect(template.every((s) => s.points.length == 15), isTrue);
      final codes = template.expand((s) => s.points.map((p) => p.code)).toSet();
      expect(codes, hasLength(GridRules.totalPoints));
    });

    test('une grille n\'est complète que sans aucun point « non vérifié »', () {
      final template = MockStore.instance.gridTemplate;
      final grid = {
        for (final s in template)
          for (final p in s.points) p.code: e(PointResult.ok),
      };
      expect(GridRules.isComplete(template, grid), isTrue);
      expect(GridRules.remaining(template, grid), 0);

      final first = template.first.points.first.code;
      grid[first] = e(PointResult.nonVerifie);
      expect(GridRules.isComplete(template, grid), isFalse);
      grid.remove(first);
      // Un point jamais saisi compte comme non vérifié.
      expect(GridRules.remaining(template, grid), 1);
      expect(GridRules.isComplete(template, const {}), isFalse);
      expect(GridRules.remaining(template, const {}), 120);
    });

    test('la note d\'une rubrique est calculée sur ses 15 points', () {
      final template = MockStore.instance.gridTemplate;
      final grid = {
        for (final p in template.first.points.take(12)) p.code: e(PointResult.ok),
        for (final p in template.first.points.skip(12))
          p.code: e(PointResult.aSurveiller),
      };
      final scores = GridRules.sectionScores(template, grid);
      // (12 + 1,5) / 15 = 90.
      expect(scores.first.score, 90);
      expect(scores.first.key, 'moteur');
      expect(scores.skip(1).every((s) => s.score == 0), isTrue);
    });

    test('la frise désigne la première étape non faite et son avancement', () {
      const steps = [
        TimelineStep(key: 'collecte', label: 'a', done: true),
        TimelineStep(key: 'preuves', label: 'b', done: true),
        TimelineStep(key: 'paiement', label: 'c', done: true),
        TimelineStep(key: 'garage', label: 'd'),
        TimelineStep(key: 'rapport', label: 'e'),
        TimelineStep(key: 'cession', label: 'f'),
      ];
      expect(GridRules.currentStep(steps), 3);
      expect(GridRules.progress(steps), 0.5);
      expect(GridRules.currentStep(const []), 0);
      expect(GridRules.progress(const []), 0);
      final done = [for (final s in steps) TimelineStep(key: s.key, label: s.label, done: true)];
      expect(GridRules.currentStep(done), done.length);
      expect(GridRules.progress(done), 1);
    });

    test('le libellé du score suit les paliers', () {
      expect(GridRules.scoreLabel(92), 'Excellent état');
      expect(GridRules.scoreLabel(88), 'Bon état');
      expect(GridRules.scoreLabel(60), 'État correct');
      expect(GridRules.scoreLabel(41), 'Points à traiter');
    });

    test('signer est refusé sans rapport déposé ou avec un point non vérifié', () async {
      final template = MockStore.instance.gridTemplate;
      final full = {
        for (final s in template)
          for (final p in s.points) p.code: e(PointResult.ok),
      };
      final useCase = CertifyMissionUseCase(ThrowingGarageRepository());

      const base = Inspection(id: 9, vehicleId: 4, buyerId: 2, price: 35000);
      final noReport = base.copyWith(status: InspectionStatus.enCours, grid: full);
      expect(
        (await useCase((mission: noReport, template: template))).isLeft(),
        isTrue,
      );

      final incomplete = base.copyWith(
        status: InspectionStatus.rapportDepose,
        grid: {...full}..remove(template.last.points.last.code),
      );
      final refused = await useCase((mission: incomplete, template: template));
      expect(refused.getLeft().toNullable()?.message, contains('1 point'));
    });

    test('seul un PDF est accepté comme rapport', () async {
      final useCase = UploadReportUseCase(ThrowingGarageRepository());
      final result = await useCase((
        missionId: 2,
        file: UploadFile(name: 'rapport.jpg', bytes: Uint8List(4)),
      ));
      expect(result.getLeft().toNullable(), isA<ValidationFailure>());
    });
  });

  group('Complétude de la check-list d\'un véhicule', () {
    const base = [
      VehicleDocumentKind.carteGrise,
      VehicleDocumentKind.visiteTechnique,
      VehicleDocumentKind.assurance,
      VehicleDocumentKind.vinPhoto,
      VehicleDocumentKind.cniProprietaire,
      VehicleDocumentKind.mandat,
    ];

    test('la déclaration en douane n\'est exigée que pour un véhicule importé', () {
      expect(DocumentChecklist.required(VehicleOrigin.local), base);
      expect(
        DocumentChecklist.required(VehicleOrigin.importe),
        [...base, VehicleDocumentKind.douane],
      );
      expect(DocumentChecklist.missing(VehicleOrigin.local, base), isEmpty);
      expect(
        DocumentChecklist.missing(VehicleOrigin.importe, base),
        [VehicleDocumentKind.douane],
      );
    });

    test('4 photos et toutes les pièces sont nécessaires pour soumettre', () {
      bool can(VehicleOrigin origin, int photos, List<VehicleDocumentKind> docs) =>
          DocumentChecklist.canSubmit(origin: origin, photoCount: photos, present: docs);

      expect(can(VehicleOrigin.local, 4, base), isTrue);
      expect(can(VehicleOrigin.local, 3, base), isFalse);
      expect(can(VehicleOrigin.importe, 6, base), isFalse);
      expect(can(VehicleOrigin.importe, 6, [...base, VehicleDocumentKind.douane]), isTrue);
      expect(can(VehicleOrigin.local, 4, base.sublist(1)), isFalse);
      // Une pièce en double ne compense pas une pièce manquante.
      expect(
        can(VehicleOrigin.local, 4, [...base.sublist(1), VehicleDocumentKind.mandat]),
        isFalse,
      );
    });

    test('soumettre un dossier incomplet est refusé sans appel réseau', () async {
      final useCase = SubmitVehicleUseCase(ThrowingCollaboratorRepository());
      Vehicle car(VehicleOrigin origin, int photos) => Vehicle(
            id: 8,
            ownerId: 3,
            brand: 'Toyota',
            model: 'Hilux',
            year: 2017,
            fuel: FuelType.diesel,
            transmission: Transmission.manuelle,
            mileageKm: 130000,
            price: 13000000,
            commune: 'Yopougon',
            origin: origin,
            photos: [for (var i = 0; i < photos; i++) 'p$i.jpg'],
          );
      VehicleDocuments docs(List<VehicleDocumentKind> kinds) => VehicleDocuments(
            documents: [
              for (final (i, k) in kinds.indexed) VehicleDocument(id: i, kind: k),
            ],
          );

      final fewPhotos = await useCase(
        (vehicle: car(VehicleOrigin.local, 2), documents: docs(base)),
      );
      expect(fewPhotos.getLeft().toNullable()?.message, contains('4 photos'));

      final noCustoms = await useCase(
        (vehicle: car(VehicleOrigin.importe, 4), documents: docs(base)),
      );
      expect(
        noCustoms.getLeft().toNullable()?.message,
        contains('Déclaration en douane'),
      );
    });

    test('la saisie d\'un véhicule respecte les bornes du contrat', () {
      VehicleInput input({int year = 2019, int km = 62000, int price = 14500000, String? vin}) =>
          VehicleInput(
            brand: 'Toyota',
            model: 'RAV4',
            year: year,
            fuel: FuelType.essence,
            transmission: Transmission.automatique,
            mileageKm: km,
            price: price,
            commune: 'Cocody',
            origin: VehicleOrigin.importe,
            vin: vin,
          );
      final now = DateTime(2026, 6, 1);
      expect(input().validate(now: now), isNull);
      expect(input(year: 1979).validate(now: now), isNotNull);
      expect(input(year: 2027).validate(now: now), isNull);
      expect(input(year: 2028).validate(now: now), isNotNull);
      expect(input(price: 0).validate(now: now), isNotNull);
      expect(input(km: -1).validate(now: now), isNotNull);
      expect(input(vin: 'TROPCOURT').validate(now: now), isNotNull);
      expect(input(vin: 'JTMRFREV5KD012345').validate(now: now), isNull);
    });
  });

  group('Autres règles', () {
    test('un essai ne se demande pas dans le passé', () async {
      final useCase = RequestTestDriveUseCase(ThrowingTestDriveRepository());
      final result = await useCase((
        vehicleId: 3,
        kind: TestDriveKind.essai,
        scheduledAt: DateTime.now().subtract(const Duration(hours: 1)),
        note: null,
      ));
      expect(result.getLeft().toNullable(), isA<ValidationFailure>());
    });

    test('la cote exige au moins 3 références', () {
      expect(Cote.fromPrices(const [5800000, 6900000]).hasEstimate, isFalse);
      expect(Cote.fromPrices(const [5800000, 6900000]).count, 2);
      final cote = Cote.fromPrices(const [7600000, 5800000, 6900000]);
      expect((cote.low, cote.median, cote.high), (5800000, 6900000, 7600000));
      expect(Cote.fromPrices(const [1, 2, 3, 4]).median, 3); // (2 + 3) / 2 arrondi
    });

    test('un parc automobile fournit RCCM, DFE et pièce ; un indépendant pièce et selfie', () {
      expect(KycDocumentKind.requiredFor(CollaboratorKind.parc), [
        KycDocumentKind.rccm,
        KycDocumentKind.dfe,
        KycDocumentKind.pieceIdentite,
      ]);
      expect(KycDocumentKind.requiredFor(CollaboratorKind.independant), [
        KycDocumentKind.pieceIdentite,
        KycDocumentKind.selfie,
      ]);
    });

    test('devenir collaborateur exige la charte, et la raison sociale d\'un parc', () async {
      final useCase = ApplyCollaboratorUseCase(ThrowingCollaboratorRepository());
      final noCharter = await useCase((
        kind: CollaboratorKind.independant,
        businessName: null,
        zone: null,
        whatsapp: null,
        acceptCharter: false,
      ));
      expect(noCharter.getLeft().toNullable()?.message, contains('charte'));
      final noName = await useCase((
        kind: CollaboratorKind.parc,
        businessName: ' ',
        zone: null,
        whatsapp: null,
        acceptCharter: true,
      ));
      expect(noName.getLeft().toNullable()?.message, contains('raison sociale'));
    });

    test('les filtres du catalogue produisent les paramètres du contrat', () {
      const filter = VehicleFilter(
        brand: 'Toyota',
        fuel: FuelType.essence,
        transmission: Transmission.automatique,
        priceMax: 8000000,
        commune: 'Cocody',
        inspectedOnly: true,
        sort: VehicleSort.priceAsc,
      );
      expect(filter.toQueryParameters(), {
        'brand': 'Toyota',
        'fuel': 'essence',
        'transmission': 'automatique',
        'price_max': 8000000,
        'commune': 'Cocody',
        'inspected_only': true,
        'sort': 'price_asc',
        'page': 1,
        'size': 20,
      });
      expect(filter.activeCount, 6);
    });
  });
}
