import 'package:fpdart/fpdart.dart';

import '../../../../core/domain/upload_file.dart';
import '../../../../core/error/failures.dart';
import '../../../inspections/domain/entities/inspection.dart';
import '../entities/garage.dart';

abstract interface class GarageRepository {
  Future<Either<Failure, Garage>> getMe();
  Future<Either<Failure, List<Inspection>>> getMissions({InspectionStatus? status});
  Future<Either<Failure, PrivateFile>> downloadDocument(int missionId, int docId);
  Future<Either<Failure, Inspection>> start(int missionId);
  Future<Either<Failure, Inspection>> saveGrid(int missionId, GridSubmission grid);
  Future<Either<Failure, Inspection>> uploadReport(int missionId, UploadFile file);
  Future<Either<Failure, Inspection>> certify(int missionId);
}
