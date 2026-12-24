import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../../core/utils/either_x.dart';
import '../../domain/entities/test_drive.dart';
import '../providers/test_drive_providers.dart';

/// Essais demandés par l'acheteur connecté.
final myTestDrivesProvider = FutureProvider.autoDispose<List<TestDrive>>(
    (ref) async =>
        (await ref.watch(getMyTestDrivesUseCaseProvider).call(const NoParams()))
            .unwrap());

/// Essais reçus sur les véhicules du collaborateur connecté.
final receivedTestDrivesProvider = FutureProvider.autoDispose<List<TestDrive>>(
    (ref) async =>
        (await ref.watch(getReceivedTestDrivesUseCaseProvider).call(null)).unwrap());

class TestDriveActions {
  TestDriveActions(this._ref);

  final Ref _ref;

  void _refresh() {
    _ref.invalidate(myTestDrivesProvider);
    _ref.invalidate(receivedTestDrivesProvider);
  }

  Future<Either<Failure, TestDrive>> request({
    required int vehicleId,
    required TestDriveKind kind,
    required DateTime scheduledAt,
    String? note,
  }) async {
    final result = await _ref.read(requestTestDriveUseCaseProvider).call((
      vehicleId: vehicleId,
      kind: kind,
      scheduledAt: scheduledAt,
      note: note,
    ));
    if (result.isRight()) _refresh();
    return result;
  }

  Future<Either<Failure, TestDrive>> cancel(int id, {String? reason}) async {
    final result = await _ref
        .read(cancelTestDriveUseCaseProvider)
        .call((id: id, reason: reason));
    if (result.isRight()) _refresh();
    return result;
  }

  Future<Either<Failure, TestDrive>> updateStatus(
    int id,
    TestDriveStatus status,
  ) async {
    final result = await _ref
        .read(updateTestDriveStatusUseCaseProvider)
        .call((id: id, status: status));
    if (result.isRight()) _refresh();
    return result;
  }
}

final testDriveActionsProvider = Provider(TestDriveActions.new);
