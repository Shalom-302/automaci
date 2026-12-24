import 'package:fpdart/fpdart.dart';

import '../../../../core/domain/upload_file.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/network/error_mapper.dart';
import '../../domain/entities/inspection.dart';
import '../../domain/repositories/inspection_repository.dart';
import '../datasources/inspection_remote_data_source.dart';

class InspectionRepositoryImpl implements InspectionRepository {
  InspectionRepositoryImpl(this._remote);

  final InspectionRemoteDataSource _remote;

  @override
  Future<Either<Failure, List<GridSection>>> getGridTemplate() =>
      guardRepository(_remote.getGridTemplate);

  @override
  Future<Either<Failure, Inspection>> order(int vehicleId) => guardRepository(
        () => _remote.order(vehicleId),
        unauthorizedMessage: 'Connectez-vous pour commander une inspection.',
      );

  @override
  Future<Either<Failure, List<Inspection>>> getMine() =>
      guardRepository(_remote.getMine);

  @override
  Future<Either<Failure, Inspection>> getInspection(int id) =>
      guardRepository(() => _remote.getInspection(id));

  @override
  Future<Either<Failure, Inspection>> cancel(int id) =>
      guardRepository(() => _remote.cancel(id));

  @override
  Future<Either<Failure, PrivateFile>> downloadReport(int id) =>
      guardRepository(() => _remote.downloadReport(id));
}
