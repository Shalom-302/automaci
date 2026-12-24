import 'package:fpdart/fpdart.dart';

import '../../../../core/domain/upload_file.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/network/error_mapper.dart';
import '../../../inspections/domain/entities/inspection.dart';
import '../../domain/entities/garage.dart';
import '../../domain/repositories/garage_repository.dart';
import '../datasources/garage_remote_data_source.dart';

class GarageRepositoryImpl implements GarageRepository {
  GarageRepositoryImpl(this._remote);

  final GarageRemoteDataSource _remote;

  @override
  Future<Either<Failure, Garage>> getMe() => guardRepository(_remote.getMe);

  @override
  Future<Either<Failure, List<Inspection>>> getMissions({InspectionStatus? status}) =>
      guardRepository(() => _remote.getMissions(status: status));

  @override
  Future<Either<Failure, PrivateFile>> downloadDocument(int missionId, int docId) =>
      guardRepository(() => _remote.downloadDocument(missionId, docId));

  @override
  Future<Either<Failure, Inspection>> start(int missionId) =>
      guardRepository(() => _remote.start(missionId));

  @override
  Future<Either<Failure, Inspection>> saveGrid(int missionId, GridSubmission grid) =>
      guardRepository(() => _remote.saveGrid(missionId, grid));

  @override
  Future<Either<Failure, Inspection>> uploadReport(int missionId, UploadFile file) =>
      guardRepository(() => _remote.uploadReport(missionId, file));

  @override
  Future<Either<Failure, Inspection>> certify(int missionId) =>
      guardRepository(() => _remote.certify(missionId));
}
