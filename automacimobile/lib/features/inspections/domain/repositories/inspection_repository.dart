import 'package:fpdart/fpdart.dart';

import '../../../../core/domain/upload_file.dart';
import '../../../../core/error/failures.dart';
import '../entities/inspection.dart';

abstract interface class InspectionRepository {
  Future<Either<Failure, List<GridSection>>> getGridTemplate();
  Future<Either<Failure, Inspection>> order(int vehicleId);
  Future<Either<Failure, List<Inspection>>> getMine();
  Future<Either<Failure, Inspection>> getInspection(int id);
  Future<Either<Failure, Inspection>> cancel(int id);

  /// Rapport PDF privé, téléchargé avec la session.
  Future<Either<Failure, PrivateFile>> downloadReport(int id);
}
