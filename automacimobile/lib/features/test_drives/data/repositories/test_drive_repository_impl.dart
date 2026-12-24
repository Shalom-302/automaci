import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/network/error_mapper.dart';
import '../../domain/entities/test_drive.dart';
import '../../domain/repositories/test_drive_repository.dart';
import '../datasources/test_drive_remote_data_source.dart';

class TestDriveRepositoryImpl implements TestDriveRepository {
  TestDriveRepositoryImpl(this._remote);

  final TestDriveRemoteDataSource _remote;

  @override
  Future<Either<Failure, TestDrive>> request({
    required int vehicleId,
    required TestDriveKind kind,
    required DateTime scheduledAt,
    String? note,
  }) =>
      guardRepository(
        () => _remote.request(
          vehicleId: vehicleId,
          kind: kind,
          scheduledAt: scheduledAt,
          note: note,
        ),
        unauthorizedMessage: 'Connectez-vous pour demander un essai.',
      );

  @override
  Future<Either<Failure, List<TestDrive>>> getMine() =>
      guardRepository(_remote.getMine);

  @override
  Future<Either<Failure, TestDrive>> cancel(int id, {String? reason}) =>
      guardRepository(() => _remote.cancel(id, reason: reason));

  @override
  Future<Either<Failure, List<TestDrive>>> getReceived({TestDriveStatus? status}) =>
      guardRepository(() => _remote.getReceived(status: status));

  @override
  Future<Either<Failure, TestDrive>> updateStatus(int id, TestDriveStatus status) =>
      guardRepository(() => _remote.updateStatus(id, status));
}
