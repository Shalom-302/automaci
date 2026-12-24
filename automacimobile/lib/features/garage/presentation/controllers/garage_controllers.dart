import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/domain/upload_file.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../../core/utils/either_x.dart';
import '../../../inspections/domain/entities/inspection.dart';
import '../../../inspections/presentation/controllers/inspection_controllers.dart';
import '../../../vehicles/presentation/controllers/vehicle_controllers.dart';
import '../../domain/entities/garage.dart';
import '../providers/garage_providers.dart';

final myGarageProvider = FutureProvider.autoDispose<Garage>((ref) async =>
    (await ref.watch(getMyGarageUseCaseProvider).call(const NoParams())).unwrap());

final missionsProvider = FutureProvider.autoDispose<List<Inspection>>((ref) async =>
    (await ref.watch(getMissionsUseCaseProvider).call(null)).unwrap());

class GarageActions {
  GarageActions(this._ref);

  final Ref _ref;

  Either<Failure, Inspection> _done(Either<Failure, Inspection> result, int id) {
    if (result.isRight()) {
      _ref.invalidate(missionsProvider);
      _ref.invalidate(inspectionDetailProvider(id));
    }
    return result;
  }

  Future<Either<Failure, Inspection>> start(int id) async =>
      _done(await _ref.read(startMissionUseCaseProvider).call(id), id);

  Future<Either<Failure, Inspection>> saveGrid(int id, GridSubmission grid) async =>
      _done(
        await _ref.read(saveGridUseCaseProvider).call((missionId: id, grid: grid)),
        id,
      );

  Future<Either<Failure, Inspection>> uploadReport(int id, UploadFile file) async =>
      _done(
        await _ref.read(uploadReportUseCaseProvider).call((missionId: id, file: file)),
        id,
      );

  Future<Either<Failure, Inspection>> certify(
    Inspection mission,
    List<GridSection> template,
  ) async {
    final result = await _ref
        .read(certifyMissionUseCaseProvider)
        .call((mission: mission, template: template));
    // Le score est reporté sur le véhicule : la vitrine change.
    if (result.isRight()) _ref.invalidate(vehicleListProvider);
    return _done(result, mission.id);
  }

  Future<Either<Failure, PrivateFile>> downloadDocument(int missionId, int docId) =>
      _ref
          .read(downloadMissionDocumentUseCaseProvider)
          .call((missionId: missionId, docId: docId));
}

final garageActionsProvider = Provider(GarageActions.new);
