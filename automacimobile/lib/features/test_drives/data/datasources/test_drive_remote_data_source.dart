import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/network/error_mapper.dart';
import '../../../../shared/mock/mock_store.dart';
import '../../../vehicles/domain/entities/vehicle.dart';
import '../../domain/entities/test_drive.dart';
import '../models/test_drive_model.dart';

abstract interface class TestDriveRemoteDataSource {
  Future<TestDrive> request({
    required int vehicleId,
    required TestDriveKind kind,
    required DateTime scheduledAt,
    String? note,
  });
  Future<List<TestDrive>> getMine();
  Future<TestDrive> cancel(int id, {String? reason});
  Future<List<TestDrive>> getReceived({TestDriveStatus? status});
  Future<TestDrive> updateStatus(int id, TestDriveStatus status);
}

class TestDriveRemoteDataSourceImpl implements TestDriveRemoteDataSource {
  TestDriveRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  TestDrive _one(Response<dynamic> response) =>
      TestDriveModel.fromJson((response.data as Map).cast<String, dynamic>());

  @override
  Future<TestDrive> request({
    required int vehicleId,
    required TestDriveKind kind,
    required DateTime scheduledAt,
    String? note,
  }) =>
      _guard(() async => _one(
            await _dio.post(
              ApiEndpoints.testDrives,
              data: {
                'vehicle_id': vehicleId,
                'kind': kind.apiValue,
                // UTC explicite (`…Z`) : aucune ambiguïté de fuseau.
                'scheduled_at': scheduledAt.toUtc().toIso8601String(),
                if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
              },
            ),
          ));

  @override
  Future<List<TestDrive>> getMine() => _guard(() async =>
      TestDriveModel.listFromJson((await _dio.get(ApiEndpoints.myTestDrives)).data));

  @override
  Future<TestDrive> cancel(int id, {String? reason}) => _guard(() async => _one(
        await _dio.put(
          ApiEndpoints.testDriveCancel(id),
          data: {
            if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
          },
        ),
      ));

  @override
  Future<List<TestDrive>> getReceived({TestDriveStatus? status}) =>
      _guard(() async => TestDriveModel.listFromJson(
            (await _dio.get(
              ApiEndpoints.collaboratorTestDrives,
              queryParameters: {if (status != null) 'status': status.apiValue},
            ))
                .data,
          ));

  @override
  Future<TestDrive> updateStatus(int id, TestDriveStatus status) =>
      _guard(() async => _one(
            await _dio.put(
              ApiEndpoints.collaboratorTestDriveStatus(id),
              data: {'status': status.apiValue},
            ),
          ));
}

/// Implémentation SIMULÉE : lit et alimente le [MockStore].
class TestDriveMockDataSource implements TestDriveRemoteDataSource {
  final MockStore _store = MockStore.instance;

  Future<void> _wait([int ms = 300]) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  bool _owns(TestDrive t, int userId) =>
      _store.vehicleById(t.vehicleId)?.ownerId == userId;

  TestDrive _replace(TestDrive updated) {
    final index = _store.testDrives.indexWhere((t) => t.id == updated.id);
    _store.testDrives[index] = updated;
    return updated;
  }

  TestDrive _find(int id) => _store.testDrives.firstWhere(
        (t) => t.id == id,
        orElse: () => throw const ServerException(
          message: 'Essai introuvable.',
          statusCode: 404,
        ),
      );

  @override
  Future<TestDrive> request({
    required int vehicleId,
    required TestDriveKind kind,
    required DateTime scheduledAt,
    String? note,
  }) async {
    await _wait(450);
    final userId = _store.userId;
    final vehicle = _store.vehicleById(vehicleId);
    if (vehicle == null || vehicle.status != VehicleStatus.publie) {
      throw const ServerException(
        message: 'Ce véhicule n\'est plus disponible.',
        statusCode: 400,
      );
    }
    if (vehicle.ownerId == userId) {
      throw const ServerException(
        message: 'Vous ne pouvez pas demander un essai sur votre propre véhicule.',
        statusCode: 403,
      );
    }
    if (_store.testDrives.any(
      (t) => t.vehicleId == vehicleId && t.buyerId == userId && t.status.isActive,
    )) {
      throw const ServerException(
        message: 'Vous avez déjà une demande en cours sur ce véhicule.',
        statusCode: 400,
      );
    }
    final created = TestDrive(
      id: _store.nextId(),
      vehicleId: vehicleId,
      buyerId: userId,
      kind: kind,
      scheduledAt: scheduledAt,
      vehicle: VehicleBrief.of(vehicle),
      note: note,
      buyerName: _store.currentUser?.displayName,
      buyerPhone: _store.currentUser?.phone,
    );
    _store.testDrives.add(created);
    return created;
  }

  @override
  Future<List<TestDrive>> getMine() async {
    await _wait();
    final userId = _store.userId;
    return _store.testDrives.where((t) => t.buyerId == userId).toList()
      ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
  }

  @override
  Future<TestDrive> cancel(int id, {String? reason}) async {
    await _wait();
    final userId = _store.userId;
    final old = _find(id);
    if (old.buyerId != userId && !_owns(old, userId)) {
      throw const ServerException(message: 'Action non autorisée.', statusCode: 403);
    }
    if (!old.canCancel) {
      throw const ServerException(
        message: 'Cet essai ne peut plus être annulé.',
        statusCode: 400,
      );
    }
    return _replace(
      old.copyWith(status: TestDriveStatus.annule, cancelReason: reason),
    );
  }

  @override
  Future<List<TestDrive>> getReceived({TestDriveStatus? status}) async {
    await _wait();
    final userId = _store.userId;
    return _store.testDrives
        .where((t) => _owns(t, userId) && (status == null || t.status == status))
        .toList()
      ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
  }

  @override
  Future<TestDrive> updateStatus(int id, TestDriveStatus status) async {
    await _wait();
    final old = _find(id);
    if (!_owns(old, _store.userId)) {
      throw const ServerException(message: 'Action non autorisée.', statusCode: 403);
    }
    // Pas de saut : on confirme une demande, puis on marque effectué un
    // essai confirmé.
    final expected = status == TestDriveStatus.confirme
        ? TestDriveStatus.demande
        : TestDriveStatus.confirme;
    if (old.status != expected) {
      throw ServerException(
        message: 'Action impossible : l\'essai est « ${old.status.label.toLowerCase()} ».',
        statusCode: 400,
      );
    }
    return _replace(old.copyWith(status: status));
  }
}
