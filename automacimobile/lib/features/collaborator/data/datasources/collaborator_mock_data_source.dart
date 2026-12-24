import '../../../../core/constants/app_constants.dart';
import '../../../../core/domain/upload_file.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../shared/mock/mock_store.dart';
import '../../../sales/domain/entities/sale.dart';
import '../../../test_drives/domain/entities/test_drive.dart';
import '../../../vehicles/domain/entities/vehicle.dart';
import '../../../vehicles/domain/entities/vehicle_document.dart';
import '../../domain/entities/collaborator.dart';
import 'collaborator_remote_data_source.dart';

/// Implémentation SIMULÉE : lit et alimente le [MockStore].
class CollaboratorMockDataSource implements CollaboratorRemoteDataSource {
  final MockStore _store = MockStore.instance;

  Future<void> _wait([int ms = 300]) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  /// Identifiant du collaborateur connecté, ou 403 comme le ferait l'API.
  int get _collaboratorId {
    final userId = _store.userId;
    if (!(_store.currentUser?.roles.contains('collaborator') ?? false)) {
      throw const ServerException(
        message: 'Espace réservé aux collaborateurs approuvés.',
        statusCode: 403,
      );
    }
    return userId;
  }

  Vehicle _owned(int id, {bool editable = false}) {
    final userId = _collaboratorId;
    final vehicle = _store.vehicleById(id);
    if (vehicle == null || vehicle.ownerId != userId) {
      throw const ServerException(message: 'Véhicule introuvable.', statusCode: 404);
    }
    if (editable && !vehicle.status.isEditable) {
      throw const ServerException(
        message: 'Ce véhicule n\'est modifiable qu\'en brouillon ou à corriger.',
        statusCode: 400,
      );
    }
    return vehicle;
  }

  void _checkVin(String? vin, {int? exceptId}) {
    final value = vin?.trim().toUpperCase() ?? '';
    if (value.isEmpty) return;
    if (_store.vehicles.any((v) => v.id != exceptId && v.vin == value)) {
      throw const ServerException(
        message: 'Ce numéro de châssis est déjà enregistré.',
        statusCode: 400,
      );
    }
  }

  String? _clean(String? v) => (v == null || v.trim().isEmpty) ? null : v.trim();

  @override
  Future<CollaboratorProfile?> getProfile() async {
    await _wait();
    return _store.profiles[_store.userId];
  }

  @override
  Future<CollaboratorProfile> apply({
    required CollaboratorKind kind,
    String? businessName,
    String? zone,
    String? whatsapp,
  }) async {
    await _wait(500);
    final userId = _store.userId;
    final old = _store.profiles[userId];
    final profile = CollaboratorProfile(
      id: old?.id ?? _store.nextId(),
      kind: kind,
      businessName: _clean(businessName),
      zone: _clean(zone),
      whatsapp: _clean(whatsapp) ?? _store.currentUser?.phone,
      kycStatus: old?.kycStatus == KycStatus.approuve
          ? KycStatus.approuve
          : KycStatus.enAttente,
      charterAcceptedAt: DateTime.now(),
      documents: old?.documents ?? const [],
    );
    _store.profiles[userId] = profile;
    return profile;
  }

  @override
  Future<void> uploadKycDocument(KycDocumentKind kind, UploadFile file) async {
    await _wait(600);
    final userId = _store.userId;
    final profile = _store.profiles[userId];
    if (profile == null) {
      throw const ServerException(
        message: 'Déposez d\'abord votre demande.',
        statusCode: 400,
      );
    }
    _store.profiles[userId] = profile.copyWith(
      documents: [
        ...profile.documents.where((d) => d.kind != kind),
        KycDocument(
          kind: kind,
          uploadedAt: DateTime.now(),
          sha256: _store.fakeSha256(_store.nextId()),
        ),
      ],
    );
  }

  @override
  Future<CollaboratorDashboard> getDashboard() async {
    await _wait();
    final userId = _collaboratorId;
    final mine = _store.vehicles.where((v) => v.ownerId == userId).toList();
    final ids = mine.map((v) => v.id).toSet();
    final sales = _store.sales.where((s) => s.collaboratorId == userId).toList();
    int commission(CommissionStatus status) => sales
        .where((s) => s.status != SaleStatus.annulee && s.commissionStatus == status)
        .fold(0, (sum, s) => sum + s.commissionAmount);
    return CollaboratorDashboard(
      vehiclesByStatus: {
        for (final status in VehicleStatus.values)
          status: mine.where((v) => v.status == status).length,
      },
      testDrivesPending: _store.testDrives
          .where((t) =>
              ids.contains(t.vehicleId) && t.status == TestDriveStatus.demande)
          .length,
      salesOpen: sales.where((s) => s.isOpen).length,
      commissionEstimee: commission(CommissionStatus.estimee),
      commissionValidee: commission(CommissionStatus.validee),
      commissionPayee: commission(CommissionStatus.payee),
    );
  }

  @override
  Future<List<Vehicle>> getVehicles({VehicleStatus? status}) async {
    await _wait();
    final userId = _collaboratorId;
    return [
      for (final v in _store.vehicles)
        if (v.ownerId == userId && (status == null || v.status == status)) v,
    ];
  }

  @override
  Future<Vehicle> createVehicle(VehicleInput input) async {
    await _wait(500);
    final userId = _collaboratorId;
    _checkVin(input.vin);
    final profile = _store.profiles[userId];
    final vehicle = Vehicle(
      id: _store.nextId(),
      ownerId: userId,
      brand: input.brand.trim(),
      model: input.model.trim(),
      year: input.year,
      fuel: input.fuel,
      transmission: input.transmission,
      mileageKm: input.mileageKm,
      price: input.price,
      commune: input.commune.trim(),
      quartier: _clean(input.quartier),
      origin: input.origin,
      color: _clean(input.color),
      description: _clean(input.description),
      vin: _clean(input.vin)?.toUpperCase(),
      videoUrl: _clean(input.videoUrl),
      latitude: input.latitude,
      longitude: input.longitude,
      owner: VehicleOwner(
        id: userId,
        fullName: _store.currentUser?.displayName ?? '',
        businessName: profile?.businessName,
        whatsapp: profile?.whatsapp,
        kycStatus: 'approuve',
      ),
    );
    _store.vehicles.add(vehicle);
    _store.vehicleDocuments[vehicle.id] = [];
    return vehicle;
  }

  @override
  Future<Vehicle> updateVehicle(int id, VehicleInput input) async {
    await _wait(500);
    final old = _owned(id, editable: true);
    _checkVin(input.vin, exceptId: id);
    final updated = Vehicle(
      id: old.id,
      ownerId: old.ownerId,
      brand: input.brand.trim(),
      model: input.model.trim(),
      year: input.year,
      fuel: input.fuel,
      transmission: input.transmission,
      mileageKm: input.mileageKm,
      price: input.price,
      commune: input.commune.trim(),
      quartier: _clean(input.quartier),
      origin: input.origin,
      color: _clean(input.color),
      description: _clean(input.description),
      vin: _clean(input.vin)?.toUpperCase(),
      videoUrl: _clean(input.videoUrl),
      latitude: input.latitude ?? old.latitude,
      longitude: input.longitude ?? old.longitude,
      photos: old.photos,
      status: old.status,
      reviewNote: old.reviewNote,
      owner: old.owner,
    );
    _store.replaceVehicle(updated);
    return updated;
  }

  @override
  Future<Vehicle> addPhoto(int id, UploadFile file) async {
    await _wait(600);
    final old = _owned(id, editable: true);
    if (old.photos.length >= AppConstants.maxVehiclePhotos) {
      throw const ServerException(
        message: '12 photos au maximum par véhicule.',
        statusCode: 400,
      );
    }
    final updated = old.copyWith(
      photos: [...old.photos, 'demo/vehicles/$id/${_store.nextId()}.${file.extension}'],
    );
    _store.replaceVehicle(updated);
    return updated;
  }

  @override
  Future<Vehicle> removePhoto(int id, String key) async {
    await _wait();
    final old = _owned(id, editable: true);
    final updated = old.copyWith(photos: old.photos.where((p) => p != key).toList());
    _store.replaceVehicle(updated);
    return updated;
  }

  @override
  Future<VehicleDocuments> getDocuments(int id) async {
    await _wait();
    final vehicle = _owned(id);
    final documents = _store.vehicleDocuments[id] ?? const <VehicleDocument>[];
    return VehicleDocuments(
      documents: [...documents],
      missing: DocumentChecklist.missing(vehicle.origin, documents.map((d) => d.kind)),
    );
  }

  @override
  Future<void> uploadDocument(
    int id,
    VehicleDocumentKind kind,
    UploadFile file, {
    double? latitude,
    double? longitude,
  }) async {
    await _wait(700);
    _owned(id, editable: true);
    final docId = _store.nextId();
    // Immuable : on AJOUTE une pièce, l'ancienne reste archivée.
    _store.vehicleDocuments.putIfAbsent(id, () => []).add(
          VehicleDocument(
            id: docId,
            kind: kind,
            sha256: _store.fakeSha256(docId),
            uploadedAt: DateTime.now().toUtc(),
            latitude: latitude,
            longitude: longitude,
          ),
        );
  }

  @override
  Future<Vehicle> submit(int id) async {
    await _wait(500);
    final old = _owned(id, editable: true);
    final present =
        (_store.vehicleDocuments[id] ?? const <VehicleDocument>[]).map((d) => d.kind);
    if (!DocumentChecklist.canSubmit(
      origin: old.origin,
      photoCount: old.photos.length,
      present: present,
    )) {
      throw const ServerException(
        message: 'Dossier incomplet : 4 photos et toutes les pièces obligatoires '
            'sont requises.',
        statusCode: 400,
      );
    }
    final updated = old.copyWith(status: VehicleStatus.soumis);
    _store.replaceVehicle(updated);
    return updated;
  }
}
