import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/test_drive.dart';
import '../repositories/test_drive_repository.dart';

typedef RequestTestDriveParams = ({
  int vehicleId,
  TestDriveKind kind,
  DateTime scheduledAt,
  String? note,
});

/// Use Case : demander un essai. Règle du domaine : la date est à venir.
class RequestTestDriveUseCase
    implements UseCase<TestDrive, RequestTestDriveParams> {
  const RequestTestDriveUseCase(this._repository);
  final TestDriveRepository _repository;

  @override
  Future<Either<Failure, TestDrive>> call(RequestTestDriveParams params) async {
    if (!params.scheduledAt.isAfter(DateTime.now())) {
      return const Left(
        ValidationFailure('Choisissez une date et une heure à venir.'),
      );
    }
    return _repository.request(
      vehicleId: params.vehicleId,
      kind: params.kind,
      scheduledAt: params.scheduledAt,
      note: params.note,
    );
  }
}

class GetMyTestDrivesUseCase implements UseCase<List<TestDrive>, NoParams> {
  const GetMyTestDrivesUseCase(this._repository);
  final TestDriveRepository _repository;

  @override
  Future<Either<Failure, List<TestDrive>>> call(NoParams params) =>
      _repository.getMine();
}

class CancelTestDriveUseCase
    implements UseCase<TestDrive, ({int id, String? reason})> {
  const CancelTestDriveUseCase(this._repository);
  final TestDriveRepository _repository;

  @override
  Future<Either<Failure, TestDrive>> call(({int id, String? reason}) params) =>
      _repository.cancel(params.id, reason: params.reason);
}

class GetReceivedTestDrivesUseCase
    implements UseCase<List<TestDrive>, TestDriveStatus?> {
  const GetReceivedTestDrivesUseCase(this._repository);
  final TestDriveRepository _repository;

  @override
  Future<Either<Failure, List<TestDrive>>> call(TestDriveStatus? params) =>
      _repository.getReceived(status: params);
}

/// Use Case : le collaborateur confirme l'essai ou le marque effectué.
class UpdateTestDriveStatusUseCase
    implements UseCase<TestDrive, ({int id, TestDriveStatus status})> {
  const UpdateTestDriveStatusUseCase(this._repository);
  final TestDriveRepository _repository;

  @override
  Future<Either<Failure, TestDrive>> call(
    ({int id, TestDriveStatus status}) params,
  ) async {
    if (params.status != TestDriveStatus.confirme &&
        params.status != TestDriveStatus.effectue) {
      return const Left(ValidationFailure('Changement d\'état non autorisé.'));
    }
    return _repository.updateStatus(params.id, params.status);
  }
}
