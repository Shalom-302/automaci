import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/data/datasources/file_transfer.dart';
import '../../../../core/domain/upload_file.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/network/error_mapper.dart';
import '../../../../shared/mock/mock_store.dart';
import '../../../vehicles/domain/entities/vehicle.dart';
import '../../domain/entities/grid_rules.dart';
import '../../domain/entities/inspection.dart';
import '../models/inspection_model.dart';

abstract interface class InspectionRemoteDataSource {
  Future<List<GridSection>> getGridTemplate();
  Future<Inspection> order(int vehicleId);
  Future<List<Inspection>> getMine();
  Future<Inspection> getInspection(int id);
  Future<Inspection> cancel(int id);
  Future<PrivateFile> downloadReport(int id);
}

class InspectionRemoteDataSourceImpl implements InspectionRemoteDataSource {
  InspectionRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  Inspection _one(Response<dynamic> response) =>
      InspectionModel.fromJson((response.data as Map).cast<String, dynamic>());

  @override
  Future<List<GridSection>> getGridTemplate() => _guard(() async =>
      InspectionModel.templateFromJson(
        (await _dio.get(ApiEndpoints.inspectionGridTemplate)).data,
      ));

  @override
  Future<Inspection> order(int vehicleId) => _guard(() async => _one(
        await _dio.post(ApiEndpoints.inspections, data: {'vehicle_id': vehicleId}),
      ));

  @override
  Future<List<Inspection>> getMine() => _guard(() async =>
      InspectionModel.listFromJson((await _dio.get(ApiEndpoints.myInspections)).data));

  @override
  Future<Inspection> getInspection(int id) =>
      _guard(() async => _one(await _dio.get(ApiEndpoints.inspection(id))));

  @override
  Future<Inspection> cancel(int id) =>
      _guard(() async => _one(await _dio.put(ApiEndpoints.inspectionCancel(id))));

  @override
  Future<PrivateFile> downloadReport(int id) => _guard(
        () => downloadPrivateFile(
          _dio,
          ApiEndpoints.inspectionReport(id),
          fileName: 'rapport-automa-check-$id.pdf',
        ),
      );
}

/// Implémentation SIMULÉE : lit et alimente le [MockStore].
class InspectionMockDataSource implements InspectionRemoteDataSource {
  final MockStore _store = MockStore.instance;

  Future<void> _wait([int ms = 300]) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  Inspection _find(int id) => _store.inspections.firstWhere(
        (i) => i.id == id,
        orElse: () => throw const ServerException(
          message: 'Inspection introuvable.',
          statusCode: 404,
        ),
      );

  /// Acteurs admis : acheteur, garage affecté, propriétaire du véhicule, admin.
  void _checkAccess(Inspection i) {
    final user = _store.currentUser;
    final userId = _store.userId;
    final allowed = i.buyerId == userId ||
        (user?.isAdmin ?? false) ||
        _store.vehicleById(i.vehicleId)?.ownerId == userId ||
        (i.garageId != null && _store.garageUsers[i.garageId] == userId);
    if (!allowed) {
      throw const ServerException(
        message: 'Cette inspection ne vous concerne pas.',
        statusCode: 403,
      );
    }
  }

  /// Vue renvoyée à l'appelant : frise à jour, et grille détaillée masquée à
  /// l'acheteur tant que l'inspection n'est pas certifiée.
  Inspection _view(Inspection i) {
    final userId = _store.currentUser?.id;
    final isGarage = i.garageId != null && _store.garageUsers[i.garageId] == userId;
    final hideGrid = !i.isCertified && !isGarage && !(_store.currentUser?.isAdmin ?? false);
    return Inspection(
      id: i.id,
      vehicleId: i.vehicleId,
      buyerId: i.buyerId,
      price: i.price,
      status: i.status,
      vehicle: i.vehicle,
      garageId: i.garageId,
      garageName: i.garageName,
      paymentReference: i.paymentReference,
      paidAt: i.paidAt,
      assignedAt: i.assignedAt,
      startedAt: i.startedAt,
      reportAt: i.reportAt,
      certifiedAt: i.certifiedAt,
      grid: hideGrid ? const {} : i.grid,
      score: i.score,
      sections: i.isCertified
          ? GridRules.sectionScores(_store.gridTemplate, i.grid)
          : const [],
      obdCodes: hideGrid ? const [] : i.obdCodes,
      realMileageKm: i.realMileageKm,
      vinVerified: i.vinVerified,
      customsVerified: i.customsVerified,
      summary: hideGrid ? null : i.summary,
      reportSha256: i.reportSha256,
      hasReport: i.hasReport,
      timeline: _store.timelineOf(i),
      documents: [
        for (final d in _store.vehicleDocuments[i.vehicleId] ?? const [])
          MissionDocument(id: d.id, kind: d.kind),
      ],
      createdAt: i.createdAt,
    );
  }

  @override
  Future<List<GridSection>> getGridTemplate() async {
    await _wait(150);
    return _store.gridTemplate;
  }

  @override
  Future<Inspection> order(int vehicleId) async {
    await _wait(500);
    final userId = _store.userId;
    final vehicle = _store.vehicleById(vehicleId);
    if (vehicle == null || vehicle.status != VehicleStatus.publie) {
      throw const ServerException(
        message: 'Ce véhicule n\'est plus disponible.',
        statusCode: 400,
      );
    }
    if (_store.inspections.any(
      (i) => i.vehicleId == vehicleId && i.buyerId == userId && i.status.isActive,
    )) {
      throw const ServerException(
        message: 'Vous avez déjà une inspection en cours sur ce véhicule.',
        statusCode: 400,
      );
    }
    final created = Inspection(
      id: _store.nextId(),
      vehicleId: vehicleId,
      buyerId: userId,
      price: MockStore.inspectionPrice,
      vehicle: VehicleBrief.of(vehicle),
      createdAt: DateTime.now(),
    );
    _store.inspections.add(created);
    return _view(created);
  }

  @override
  Future<List<Inspection>> getMine() async {
    await _wait();
    final userId = _store.userId;
    return [
      for (final i in _store.inspections.reversed)
        if (i.buyerId == userId) _view(i),
    ];
  }

  @override
  Future<Inspection> getInspection(int id) async {
    await _wait();
    final inspection = _find(id);
    _checkAccess(inspection);
    return _view(inspection);
  }

  @override
  Future<Inspection> cancel(int id) async {
    await _wait();
    final old = _find(id);
    if (old.buyerId != _store.userId) {
      throw const ServerException(message: 'Action non autorisée.', statusCode: 403);
    }
    if (!old.canCancelByBuyer) {
      throw const ServerException(
        message: 'Le paiement est confirmé : cette inspection ne peut plus '
            'être annulée ici.',
        statusCode: 400,
      );
    }
    final updated = Inspection(
      id: old.id,
      vehicleId: old.vehicleId,
      buyerId: old.buyerId,
      price: old.price,
      status: InspectionStatus.annulee,
      vehicle: old.vehicle,
      createdAt: old.createdAt,
    );
    _store.inspections[_store.inspections.indexOf(old)] = updated;
    return _view(updated);
  }

  @override
  Future<PrivateFile> downloadReport(int id) async {
    await _wait(500);
    final inspection = _find(id);
    _checkAccess(inspection);
    if (!inspection.reportAvailable) {
      throw const ServerException(
        message: 'Le rapport n\'est pas encore déposé.',
        statusCode: 404,
      );
    }
    // Même règle que le serveur : l'acheteur attend la certification.
    if (inspection.buyerId == _store.currentUser?.id &&
        !inspection.reportReadableByBuyer) {
      throw const ServerException(
        message: 'Le rapport sera consultable une fois l\'inspection certifiée.',
        statusCode: 403,
      );
    }
    return demoPdf(
      'rapport-automa-check-$id.pdf',
      'Rapport Automa Check - ${inspection.vehicleTitle}',
    );
  }
}
