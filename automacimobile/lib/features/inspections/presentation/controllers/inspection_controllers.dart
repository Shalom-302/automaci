import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/domain/upload_file.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../../core/utils/either_x.dart';
import '../../domain/entities/inspection.dart';
import '../providers/inspection_providers.dart';

final myInspectionsProvider = FutureProvider.autoDispose<List<Inspection>>(
    (ref) async =>
        (await ref.watch(getMyInspectionsUseCaseProvider).call(const NoParams()))
            .unwrap());

final inspectionDetailProvider =
    FutureProvider.autoDispose.family<Inspection, int>((ref, id) async =>
        (await ref.watch(getInspectionUseCaseProvider).call(id)).unwrap());

/// Modèle de grille : fourni par le serveur, gardé en mémoire pour la session.
final gridTemplateProvider = FutureProvider<List<GridSection>>((ref) async =>
    (await ref.watch(getGridTemplateUseCaseProvider).call(const NoParams()))
        .unwrap());

class InspectionActions {
  InspectionActions(this._ref);

  final Ref _ref;

  Future<Either<Failure, Inspection>> order(int vehicleId) async {
    final result = await _ref.read(orderInspectionUseCaseProvider).call(vehicleId);
    if (result.isRight()) _ref.invalidate(myInspectionsProvider);
    return result;
  }

  Future<Either<Failure, Inspection>> cancel(int id) async {
    final result = await _ref.read(cancelInspectionUseCaseProvider).call(id);
    if (result.isRight()) {
      _ref.invalidate(myInspectionsProvider);
      _ref.invalidate(inspectionDetailProvider(id));
    }
    return result;
  }

  Future<Either<Failure, PrivateFile>> downloadReport(int id) =>
      _ref.read(downloadInspectionReportUseCaseProvider).call(id);
}

final inspectionActionsProvider = Provider(InspectionActions.new);
