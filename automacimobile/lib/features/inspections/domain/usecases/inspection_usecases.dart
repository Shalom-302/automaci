import 'package:fpdart/fpdart.dart';

import '../../../../core/domain/upload_file.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/inspection.dart';
import '../repositories/inspection_repository.dart';

class GetGridTemplateUseCase implements UseCase<List<GridSection>, NoParams> {
  const GetGridTemplateUseCase(this._repository);
  final InspectionRepository _repository;

  @override
  Future<Either<Failure, List<GridSection>>> call(NoParams params) =>
      _repository.getGridTemplate();
}

class OrderInspectionUseCase implements UseCase<Inspection, int> {
  const OrderInspectionUseCase(this._repository);
  final InspectionRepository _repository;

  @override
  Future<Either<Failure, Inspection>> call(int params) =>
      _repository.order(params);
}

class GetMyInspectionsUseCase implements UseCase<List<Inspection>, NoParams> {
  const GetMyInspectionsUseCase(this._repository);
  final InspectionRepository _repository;

  @override
  Future<Either<Failure, List<Inspection>>> call(NoParams params) =>
      _repository.getMine();
}

class GetInspectionUseCase implements UseCase<Inspection, int> {
  const GetInspectionUseCase(this._repository);
  final InspectionRepository _repository;

  @override
  Future<Either<Failure, Inspection>> call(int params) =>
      _repository.getInspection(params);
}

class CancelInspectionUseCase implements UseCase<Inspection, int> {
  const CancelInspectionUseCase(this._repository);
  final InspectionRepository _repository;

  @override
  Future<Either<Failure, Inspection>> call(int params) =>
      _repository.cancel(params);
}

class DownloadInspectionReportUseCase implements UseCase<PrivateFile, int> {
  const DownloadInspectionReportUseCase(this._repository);
  final InspectionRepository _repository;

  @override
  Future<Either<Failure, PrivateFile>> call(int params) =>
      _repository.downloadReport(params);
}
