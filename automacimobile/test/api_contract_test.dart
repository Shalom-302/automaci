import 'package:automaci/core/constants/api_endpoints.dart';
import 'package:automaci/features/collaborator/data/models/collaborator_model.dart';
import 'package:automaci/features/collaborator/domain/entities/collaborator.dart';
import 'package:automaci/features/inspections/data/models/inspection_model.dart';
import 'package:automaci/features/inspections/domain/entities/inspection.dart';
import 'package:automaci/features/sales/data/models/sale_model.dart';
import 'package:automaci/features/sales/domain/entities/sale.dart';
import 'package:automaci/features/test_drives/data/models/test_drive_model.dart';
import 'package:automaci/features/test_drives/domain/entities/test_drive.dart';
import 'package:automaci/features/vehicles/data/models/vehicle_model.dart';
import 'package:automaci/features/vehicles/domain/entities/vehicle.dart';
import 'package:automaci/features/vehicles/domain/entities/vehicle_document.dart';
import 'package:flutter_test/flutter_test.dart';

/// Les modèles lisent les noms de champs et les valeurs du CONTRAT.md.
void main() {
  test('les valeurs d\'énumération sont celles du contrat', () {
    expect(FuelType.values.map((e) => e.apiValue),
        ['essence', 'diesel', 'hybride', 'electrique']);
    expect(Transmission.values.map((e) => e.apiValue), ['automatique', 'manuelle']);
    expect(VehicleOrigin.values.map((e) => e.apiValue), ['local', 'importe']);
    expect(VehicleStatus.values.map((e) => e.apiValue),
        ['brouillon', 'soumis', 'complet', 'publie', 'rejete', 'vendu']);
    expect(VehicleDocumentKind.values.map((e) => e.apiValue), [
      'carte_grise', 'douane', 'visite_technique', 'assurance', 'vin_photo',
      'cni_proprietaire', 'mandat',
    ]);
    expect(CollaboratorKind.values.map((e) => e.apiValue), ['independant', 'parc']);
    expect(KycStatus.values.map((e) => e.apiValue),
        ['en_attente', 'approuve', 'rejete']);
    expect(KycDocumentKind.values.map((e) => e.apiValue),
        ['piece_identite', 'selfie', 'rccm', 'dfe']);
    expect(TestDriveKind.values.map((e) => e.apiValue), ['essai', 'video_whatsapp']);
    expect(TestDriveStatus.values.map((e) => e.apiValue),
        ['demande', 'confirme', 'effectue', 'annule']);
    expect(InspectionStatus.values.map((e) => e.apiValue), [
      'commandee', 'payee', 'assignee', 'en_cours', 'rapport_depose',
      'certifiee', 'annulee',
    ]);
    expect(PointResult.values.map((e) => e.apiValue),
        ['ok', 'a_surveiller', 'defaut', 'non_verifie']);
    expect(SaleStatus.values.map((e) => e.apiValue), ['ouverte', 'conclue', 'annulee']);
    expect(PaymentMethod.values.map((e) => e.apiValue),
        ['virement', 'cheque_banque', 'sequestre']);
    expect(CommissionStatus.values.map((e) => e.apiValue),
        ['estimee', 'validee', 'payee']);
  });

  test('les chemins paramétrés suivent le contrat', () {
    expect(ApiEndpoints.vehicle(7), '/vehicles/7');
    expect(ApiEndpoints.vehicleFavorite(7), '/vehicles/7/favorite');
    expect(ApiEndpoints.testDriveCancel(3), '/test-drives/3/cancel');
    expect(ApiEndpoints.inspectionReport(2), '/inspections/2/report');
    expect(ApiEndpoints.saleDeed(4), '/sales/4/deed');
    expect(ApiEndpoints.collaboratorVehicleDocuments(8),
        '/collaborator/vehicles/8/documents');
    expect(ApiEndpoints.collaboratorTestDriveStatus(1),
        '/collaborator/test-drives/1/status');
    expect(ApiEndpoints.collaboratorSaleConclude(1), '/collaborator/sales/1/conclude');
    expect(ApiEndpoints.garageMissionDocument(2, 9), '/garage/missions/2/documents/9');
    expect(ApiEndpoints.garageMissionCertify(2), '/garage/missions/2/certify');
  });

  test('le détail d\'un véhicule est lu avec son annonceur et son inspection', () {
    final v = VehicleModel.fromJson({
      'id': 1,
      'owner_id': 3,
      'brand': 'Toyota',
      'model': 'RAV4',
      'year': 2019,
      'fuel': 'essence',
      'transmission': 'automatique',
      'mileage_km': 62000,
      'price': 14500000,
      'commune': 'Cocody',
      'quartier': null,
      'origin': 'importe',
      'vin': 'JTMRFREV5KD012345',
      'photos': ['vehicles/1/a.jpg', 'vehicles/1/b.jpg'],
      'status': 'publie',
      'is_featured': true,
      'inspection_score': 92,
      'inspected_by': 'Garage Expert Marcory',
      'inspected_at': '2026-12-18 09:30:00',
      'vin_verified': true,
      'customs_verified': true,
      'is_inspected': true,
      'is_favorite': true,
      'owner': {
        'id': 3,
        'full_name': 'Parc Auto Riviera',
        'business_name': 'Parc Auto Riviera',
        'whatsapp': '2250700000003',
        'kyc_status': 'approuve',
      },
      'inspection': {
        'score': 92,
        'garage': 'Garage Expert Marcory',
        'date': '2026-12-18T09:30:00Z',
        'vin_verified': true,
        'customs_verified': true,
        'report_sha256': 'ab12',
        'sections': [
          {'key': 'moteur', 'label': 'Moteur', 'score': 97},
        ],
      },
    });
    expect(v.title, 'Toyota RAV4 2019');
    expect(v.isImported && v.isFeatured && v.isFavorite && v.isInspected, isTrue);
    expect(v.photos, hasLength(2));
    expect(v.owner?.isKycApproved, isTrue);
    expect(v.inspection?.sections.single.score, 97);
    expect(v.inspection?.reportSha256, 'ab12');
    expect(v.inspectedAt, isNotNull);
  });

  test('un véhicule sans photo ni inspection reste lisible', () {
    final v = VehicleModel.fromJson({
      'id': 3,
      'owner_id': 3,
      'brand': 'Toyota',
      'model': 'Corolla',
      'year': 2016,
      'fuel': 'essence',
      'transmission': 'automatique',
      'mileage_km': 98000,
      'price': 6900000,
      'commune': 'Yopougon',
      'origin': 'local',
      'photos': <String>[],
      'status': 'publie',
      'inspection_score': null,
      'inspection': null,
    });
    expect(v.firstPhoto, isNull);
    expect(v.isInspected, isFalse);
    expect(v.inspection, isNull);
    // Liste paginée `{items, total, page, size}` ou liste nue.
    expect(VehicleModel.listFromJson({'items': [], 'total': 0, 'page': 1, 'size': 20}),
        isEmpty);
  });

  test('une inspection est lue avec sa frise, sa grille et son véhicule résumé', () {
    final i = InspectionModel.fromJson({
      'id': 2,
      'vehicle_id': 4,
      'buyer_id': 2,
      'garage_id': 2,
      'price': 35000,
      'status': 'en_cours',
      'payment_reference': 'WAVE-1',
      'paid_at': '2026-12-20 10:00:00',
      'started_at': '2026-12-22 08:00:00',
      'grid': {
        'moteur_01': {'result': 'ok'},
        'moteur_02': {'result': 'a_surveiller', 'note': 'Suintement'},
      },
      'score': null,
      'obd_codes': ['P0420'],
      'real_mileage_km': 75400,
      'vin_verified': true,
      'customs_verified': false,
      'report_sha256': null,
      'vehicle': {
        'id': 4,
        'brand': 'Kia',
        'model': 'Sportage',
        'year': 2018,
        'commune': 'Cocody',
        'price': 11200000,
        'photos': <String>[],
      },
      'timeline': [
        {'key': 'collecte', 'label': 'Pièces archivées', 'done': true, 'at': '2026-12-19 10:00:00'},
        {'key': 'garage', 'label': 'Au garage', 'done': true, 'at': null},
        {'key': 'rapport', 'label': 'Rapport certifié', 'done': false, 'at': null},
      ],
      'documents': [
        {'id': 12, 'kind': 'carte_grise'},
        {'id': 13, 'kind': 'inconnu'},
      ],
    });
    expect(i.status, InspectionStatus.enCours);
    expect(i.vehicleTitle, 'Kia Sportage 2018');
    expect(i.grid['moteur_02']?.result, PointResult.aSurveiller);
    expect(i.grid['moteur_02']?.note, 'Suintement');
    expect(i.timeline.map((s) => s.key), ['collecte', 'garage', 'rapport']);
    expect(i.timeline.first.at, isNotNull);
    expect(i.documents.single.kind, VehicleDocumentKind.carteGrise);
    expect(i.reportAvailable, isFalse);
    expect(i.gridEditable, isTrue);
  });

  test('la saisie du garage part au format `{code: {result, note?}}`', () {
    final json = InspectionModel.submissionToJson(
      const GridSubmission(
        grid: {
          'moteur_01': PointEntry(result: PointResult.ok),
          'moteur_02': PointEntry(result: PointResult.defaut, note: ' Fuite '),
        },
        obdCodes: ['P0171'],
        realMileageKm: 75400,
        vinVerified: true,
        summary: 'RAS',
      ),
    );
    expect(json, {
      'grid': {
        'moteur_01': {'result': 'ok'},
        'moteur_02': {'result': 'defaut', 'note': 'Fuite'},
      },
      'obd_codes': ['P0171'],
      'real_mileage_km': 75400,
      'vin_verified': true,
      'customs_verified': false,
      'summary': 'RAS',
    });
  });

  test('le modèle de grille est lu tel que le serveur le fournit', () {
    final template = InspectionModel.templateFromJson([
      {
        'key': 'moteur',
        'label': 'Moteur',
        'points': [
          {'code': 'moteur_01', 'label': 'Niveau d\'huile'},
        ],
      },
    ]);
    expect(template.single.points.single.code, 'moteur_01');
  });

  test('une vente et un essai sont lus avec leurs champs du contrat', () {
    final s = SaleModel.fromJson({
      'id': 2,
      'vehicle_id': 9,
      'buyer_id': 90,
      'collaborator_id': 3,
      'agreed_price': 5800000,
      'payment_method': 'sequestre',
      'status': 'conclue',
      'buyer_full_name': 'Client',
      'buyer_id_number': 'CI1',
      'seller_full_name': 'Parc Auto Riviera',
      'seller_id_number': 'RC1',
      'concluded_at': '2026-12-01T10:00:00Z',
      'deed_sha256': 'ff00',
      'commission_rate': 2.5,
      'commission_amount': 145000,
      'commission_status': 'validee',
    });
    expect(s.paymentMethod, PaymentMethod.sequestre);
    expect(s.deedAvailable, isTrue);
    expect(s.commissionStatus, CommissionStatus.validee);
    expect(s.commissionAmount, 145000);

    final t = TestDriveModel.fromJson({
      'id': 1,
      'vehicle_id': 3,
      'buyer_id': 2,
      'kind': 'video_whatsapp',
      'scheduled_at': '2026-12-26T10:00:00Z',
      'status': 'confirme',
      'buyer': {'full_name': 'Awa Koné', 'phone': '2250700000002'},
    });
    expect(t.kind, TestDriveKind.videoWhatsapp);
    expect(t.canCancel, isTrue);
    expect(t.buyerName, 'Awa Koné');
  });

  test('profil, tableau de bord et check-list du collaborateur', () {
    expect(CollaboratorModel.profileFromJson(null), isNull);
    final p = CollaboratorModel.profileFromJson({
      'id': 1,
      'kind': 'parc',
      'business_name': 'Parc Auto Riviera',
      'kyc_status': 'en_attente',
      'documents': [
        {'kind': 'rccm', 'uploaded_at': '2026-11-01 10:00:00', 'sha256': 'aa'},
        {'kind': 'dfe', 'uploaded_at': '2026-11-01 10:00:00', 'sha256': 'bb'},
      ],
    })!;
    expect(p.missingDocuments, [KycDocumentKind.pieceIdentite]);

    final d = CollaboratorModel.dashboardFromJson({
      'vehicles_by_status': {'publie': 6, 'brouillon': 1},
      'test_drives_pending': 2,
      'sales_open': 1,
      'commissions': {'estimee': 97500, 'validee': 145000, 'payee': 0},
    });
    expect(d.count(VehicleStatus.publie), 6);
    expect(d.totalVehicles, 7);
    expect(d.commissionValidee, 145000);

    final docs = VehicleModel.documentsFromJson({
      'documents': [
        {'id': 1, 'kind': 'carte_grise', 'sha256': 'aa', 'uploaded_at': null,
          'latitude': 5.34, 'longitude': -3.97},
      ],
      'missing': ['douane', 'mandat'],
    });
    expect(docs.has(VehicleDocumentKind.carteGrise), isTrue);
    expect(docs.missing, [VehicleDocumentKind.douane, VehicleDocumentKind.mandat]);
  });

  test('le formulaire véhicule part avec les champs du contrat, VIN en majuscules', () {
    final json = CollaboratorModel.inputToJson(
      const VehicleInput(
        brand: ' Toyota ',
        model: 'RAV4',
        year: 2019,
        fuel: FuelType.essence,
        transmission: Transmission.automatique,
        mileageKm: 62000,
        price: 14500000,
        commune: 'Cocody',
        origin: VehicleOrigin.importe,
        vin: 'jtmrfrev5kd012345',
        color: ' ',
      ),
    );
    expect(json['brand'], 'Toyota');
    expect(json['mileage_km'], 62000);
    expect(json['origin'], 'importe');
    expect(json['vin'], 'JTMRFREV5KD012345');
    expect(json['color'], isNull);
    expect(json.keys, containsAll(['video_url', 'quartier', 'description']));
  });

  test('le brouillon local survit à un aller-retour, un contenu abîmé est ignoré', () {
    final draft = VehicleDraft(
      fields: const {'brand': 'Toyota', 'model': 'Hilux', 'price': '13000000'},
      savedAt: DateTime.utc(2026, 12, 24, 9),
      pendingSync: true,
    );
    final restored = CollaboratorModel.draftFromJson(CollaboratorModel.draftToJson(draft))!;
    expect(restored.fields, draft.fields);
    expect(restored.pendingSync, isTrue);
    expect(restored.savedAt.toUtc(), draft.savedAt);
    expect(CollaboratorModel.draftFromJson('{pas du json'), isNull);
    expect(CollaboratorModel.draftFromJson(null), isNull);
  });
}
