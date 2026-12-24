import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/domain/geo_position.dart';
import '../../../../core/domain/upload_file.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../../core/utils/either_x.dart';
import '../../../vehicles/domain/entities/vehicle.dart';
import '../../../vehicles/domain/entities/vehicle_document.dart';
import '../../domain/entities/collaborator.dart';
import '../providers/collaborator_providers.dart';

final collaboratorProfileProvider =
    FutureProvider.autoDispose<CollaboratorProfile?>((ref) async =>
        (await ref.watch(getCollaboratorProfileUseCaseProvider).call(const NoParams()))
            .unwrap());

final collaboratorDashboardProvider =
    FutureProvider.autoDispose<CollaboratorDashboard>((ref) async => (await ref
            .watch(getCollaboratorDashboardUseCaseProvider)
            .call(const NoParams()))
        .unwrap());

/// Véhicules du collaborateur, tous statuts.
final myVehiclesProvider = FutureProvider.autoDispose<List<Vehicle>>((ref) async =>
    (await ref.watch(getMyVehiclesUseCaseProvider).call(null)).unwrap());

final vehicleDocumentsProvider =
    FutureProvider.autoDispose.family<VehicleDocuments, int>((ref, id) async =>
        (await ref.watch(getVehicleDocumentsUseCaseProvider).call(id)).unwrap());

class CollaboratorActions {
  CollaboratorActions(this._ref);

  final Ref _ref;

  void _refreshVehicles() {
    _ref.invalidate(myVehiclesProvider);
    _ref.invalidate(collaboratorDashboardProvider);
  }

  Future<Either<Failure, CollaboratorProfile>> apply({
    required CollaboratorKind kind,
    required bool acceptCharter,
    String? businessName,
    String? zone,
    String? whatsapp,
  }) async {
    final result = await _ref.read(applyCollaboratorUseCaseProvider).call((
      kind: kind,
      businessName: businessName,
      zone: zone,
      whatsapp: whatsapp,
      acceptCharter: acceptCharter,
    ));
    if (result.isRight()) _ref.invalidate(collaboratorProfileProvider);
    return result;
  }

  Future<Either<Failure, Unit>> uploadKyc(KycDocumentKind kind, UploadFile file) async {
    final result = await _ref
        .read(uploadKycDocumentUseCaseProvider)
        .call((kind: kind, file: file));
    if (result.isRight()) _ref.invalidate(collaboratorProfileProvider);
    return result;
  }

  /// Position de l'appareil, demandée au moment d'enregistrer une preuve.
  /// `null` si elle est refusée ou indisponible : l'envoi se fait sans.
  Future<GeoPosition?> locate() => _ref.read(locationServiceProvider).current();

  Future<Either<Failure, Vehicle>> saveVehicle(int? id, VehicleInput input) async {
    final result =
        await _ref.read(saveVehicleUseCaseProvider).call((id: id, input: input));
    if (result.isRight()) _refreshVehicles();
    return result;
  }

  Future<Either<Failure, Vehicle>> addPhoto(Vehicle vehicle, UploadFile file) async {
    final result = await _ref
        .read(addVehiclePhotoUseCaseProvider)
        .call((vehicle: vehicle, file: file));
    if (result.isRight()) _refreshVehicles();
    return result;
  }

  Future<Either<Failure, Vehicle>> removePhoto(int id, String key) async {
    final result =
        await _ref.read(removeVehiclePhotoUseCaseProvider).call((id: id, key: key));
    if (result.isRight()) _refreshVehicles();
    return result;
  }

  Future<Either<Failure, Unit>> uploadDocument(
    int id,
    VehicleDocumentKind kind,
    UploadFile file, {
    GeoPosition? position,
  }) async {
    final result = await _ref
        .read(uploadVehicleDocumentUseCaseProvider)
        .call((id: id, kind: kind, file: file, position: position));
    if (result.isRight()) _ref.invalidate(vehicleDocumentsProvider(id));
    return result;
  }

  Future<Either<Failure, Vehicle>> submit(
    Vehicle vehicle,
    VehicleDocuments documents,
  ) async {
    final result = await _ref
        .read(submitVehicleUseCaseProvider)
        .call((vehicle: vehicle, documents: documents));
    if (result.isRight()) _refreshVehicles();
    return result;
  }

  Future<VehicleDraft?> readDraft() async =>
      (await _ref.read(readVehicleDraftUseCaseProvider).call(const NoParams()))
          .getOrElse((_) => null);

  Future<void> saveDraft(VehicleDraft draft) =>
      _ref.read(saveVehicleDraftUseCaseProvider).call(draft);

  Future<void> clearDraft() =>
      _ref.read(clearVehicleDraftUseCaseProvider).call(const NoParams());

  Future<Vehicle?>? _resending;

  /// Renvoie le brouillon resté « à envoyer » après une coupure de réseau.
  ///
  /// Appelé à l'ouverture de l'espace collaborateur et du formulaire ; un
  /// seul envoi à la fois, pour ne jamais créer le véhicule en double.
  /// Renvoie le véhicule créé, ou `null` s'il n'y avait rien à envoyer ou
  /// si l'envoi n'a pas abouti (le brouillon est alors conservé).
  Future<Vehicle?> resendPendingDraft() =>
      _resending ??= _resend().whenComplete(() => _resending = null);

  Future<Vehicle?> _resend() async {
    final draft = await readDraft();
    if (draft == null || !draft.pendingSync) return null;
    final input = draft.toInput().withPosition(await locate());
    final result = await saveVehicle(null, input);
    final vehicle = result.toNullable();
    if (vehicle != null) {
      await clearDraft();
      return vehicle;
    }
    // Toujours hors réseau : on réessaiera. Autre refus : la saisie reste
    // en brouillon simple, à corriger dans le formulaire.
    if (result.getLeft().toNullable() is! NetworkFailure) {
      await saveDraft(VehicleDraft(fields: draft.fields, savedAt: draft.savedAt));
    }
    return null;
  }
}

final collaboratorActionsProvider = Provider(CollaboratorActions.new);
