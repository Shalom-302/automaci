import 'package:fpdart/fpdart.dart';

import '../../../../core/domain/upload_file.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../inspections/domain/entities/grid_rules.dart';
import '../../../inspections/domain/entities/inspection.dart';
import '../entities/garage.dart';
import '../repositories/garage_repository.dart';

class GetMyGarageUseCase implements UseCase<Garage, NoParams> {
  const GetMyGarageUseCase(this._repository);
  final GarageRepository _repository;

  @override
  Future<Either<Failure, Garage>> call(NoParams params) => _repository.getMe();
}

class GetMissionsUseCase implements UseCase<List<Inspection>, InspectionStatus?> {
  const GetMissionsUseCase(this._repository);
  final GarageRepository _repository;

  @override
  Future<Either<Failure, List<Inspection>>> call(InspectionStatus? params) =>
      _repository.getMissions(status: params);
}

class DownloadMissionDocumentUseCase
    implements UseCase<PrivateFile, ({int missionId, int docId})> {
  const DownloadMissionDocumentUseCase(this._repository);
  final GarageRepository _repository;

  @override
  Future<Either<Failure, PrivateFile>> call(
    ({int missionId, int docId}) params,
  ) =>
      _repository.downloadDocument(params.missionId, params.docId);
}

class StartMissionUseCase implements UseCase<Inspection, int> {
  const StartMissionUseCase(this._repository);
  final GarageRepository _repository;

  @override
  Future<Either<Failure, Inspection>> call(int params) =>
      _repository.start(params);
}

class SaveGridUseCase
    implements UseCase<Inspection, ({int missionId, GridSubmission grid})> {
  const SaveGridUseCase(this._repository);
  final GarageRepository _repository;

  @override
  Future<Either<Failure, Inspection>> call(
    ({int missionId, GridSubmission grid}) params,
  ) async {
    final km = params.grid.realMileageKm;
    if (km != null && km < 0) {
      return const Left(
        ValidationFailure('Le kilométrage réel ne peut pas être négatif.'),
      );
    }
    return _repository.saveGrid(params.missionId, params.grid);
  }
}

/// Use Case : déposer le rapport. Seul un PDF de 10 Mo au plus est admis.
class UploadReportUseCase
    implements UseCase<Inspection, ({int missionId, UploadFile file})> {
  const UploadReportUseCase(this._repository);
  final GarageRepository _repository;

  @override
  Future<Either<Failure, Inspection>> call(
    ({int missionId, UploadFile file}) params,
  ) async {
    if (!params.file.isPdf) {
      return const Left(ValidationFailure('Le rapport doit être un fichier PDF.'));
    }
    if (params.file.bytes.length > UploadFile.maxBytes) {
      return const Left(
        ValidationFailure('Fichier trop volumineux (10 Mo maximum).'),
      );
    }
    return _repository.uploadReport(params.missionId, params.file);
  }
}

/// Use Case : signer l'inspection.
///
/// Règle de certification portée par le domaine : rapport déposé et aucun
/// point « non vérifié » dans la grille.
class CertifyMissionUseCase
    implements
        UseCase<Inspection, ({Inspection mission, List<GridSection> template})> {
  const CertifyMissionUseCase(this._repository);
  final GarageRepository _repository;

  @override
  Future<Either<Failure, Inspection>> call(
    ({Inspection mission, List<GridSection> template}) params,
  ) async {
    final mission = params.mission;
    if (mission.status != InspectionStatus.rapportDepose) {
      return const Left(
        ValidationFailure('Déposez le rapport PDF avant de signer.'),
      );
    }
    final remaining = GridRules.remaining(params.template, mission.grid);
    if (remaining > 0) {
      return Left(
        ValidationFailure(
          '$remaining point(s) encore « non vérifié » : complétez la grille.',
        ),
      );
    }
    return _repository.certify(mission.id);
  }
}
