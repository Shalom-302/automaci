import 'package:fpdart/fpdart.dart';

import '../../../../core/domain/upload_file.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/network/error_mapper.dart';
import '../../../vehicles/domain/entities/vehicle.dart';
import '../../../vehicles/domain/entities/vehicle_document.dart';
import '../../domain/entities/collaborator.dart';
import '../../domain/repositories/collaborator_repository.dart';
import '../datasources/collaborator_remote_data_source.dart';
import '../datasources/vehicle_draft_local_data_source.dart';

class CollaboratorRepositoryImpl implements CollaboratorRepository {
  CollaboratorRepositoryImpl(this._remote, this._drafts);

  final CollaboratorRemoteDataSource _remote;
  final VehicleDraftLocalDataSource _drafts;

  Future<Either<Failure, Unit>> _unit(Future<void> Function() action) =>
      guardRepository(() async {
        await action();
        return unit;
      });

  @override
  Future<Either<Failure, CollaboratorProfile?>> getProfile() =>
      guardRepository(_remote.getProfile);

  @override
  Future<Either<Failure, CollaboratorProfile>> apply({
    required CollaboratorKind kind,
    String? businessName,
    String? zone,
    String? whatsapp,
  }) =>
      guardRepository(
        () => _remote.apply(
          kind: kind,
          businessName: businessName,
          zone: zone,
          whatsapp: whatsapp,
        ),
      );

  @override
  Future<Either<Failure, Unit>> uploadKycDocument(
    KycDocumentKind kind,
    UploadFile file,
  ) =>
      _unit(() => _remote.uploadKycDocument(kind, file));

  @override
  Future<Either<Failure, CollaboratorDashboard>> getDashboard() =>
      guardRepository(_remote.getDashboard);

  @override
  Future<Either<Failure, List<Vehicle>>> getVehicles({VehicleStatus? status}) =>
      guardRepository(() => _remote.getVehicles(status: status));

  @override
  Future<Either<Failure, Vehicle>> createVehicle(VehicleInput input) =>
      guardRepository(() => _remote.createVehicle(input));

  @override
  Future<Either<Failure, Vehicle>> updateVehicle(int id, VehicleInput input) =>
      guardRepository(() => _remote.updateVehicle(id, input));

  @override
  Future<Either<Failure, Vehicle>> addPhoto(int id, UploadFile file) =>
      guardRepository(() => _remote.addPhoto(id, file));

  @override
  Future<Either<Failure, Vehicle>> removePhoto(int id, String key) =>
      guardRepository(() => _remote.removePhoto(id, key));

  @override
  Future<Either<Failure, VehicleDocuments>> getDocuments(int id) =>
      guardRepository(() => _remote.getDocuments(id));

  @override
  Future<Either<Failure, Unit>> uploadDocument(
    int id,
    VehicleDocumentKind kind,
    UploadFile file, {
    double? latitude,
    double? longitude,
  }) =>
      _unit(
        () => _remote.uploadDocument(
          id,
          kind,
          file,
          latitude: latitude,
          longitude: longitude,
        ),
      );

  @override
  Future<Either<Failure, Vehicle>> submit(int id) =>
      guardRepository(() => _remote.submit(id));

  @override
  Future<Either<Failure, VehicleDraft?>> readDraft() =>
      guardRepository(_drafts.read);

  @override
  Future<Either<Failure, Unit>> saveDraft(VehicleDraft draft) =>
      _unit(() => _drafts.save(draft));

  @override
  Future<Either<Failure, Unit>> clearDraft() => _unit(_drafts.clear);
}
