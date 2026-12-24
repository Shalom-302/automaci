import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../entities/test_drive.dart';

abstract interface class TestDriveRepository {
  Future<Either<Failure, TestDrive>> request({
    required int vehicleId,
    required TestDriveKind kind,
    required DateTime scheduledAt,
    String? note,
  });

  /// Essais demandés par l'acheteur connecté.
  Future<Either<Failure, List<TestDrive>>> getMine();

  Future<Either<Failure, TestDrive>> cancel(int id, {String? reason});

  /// Essais reçus sur les véhicules du collaborateur connecté.
  Future<Either<Failure, List<TestDrive>>> getReceived({TestDriveStatus? status});

  /// Le collaborateur confirme ou marque effectué.
  Future<Either<Failure, TestDrive>> updateStatus(int id, TestDriveStatus status);
}
