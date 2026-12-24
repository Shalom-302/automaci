import 'package:fpdart/fpdart.dart';

import '../../../../core/domain/upload_file.dart';
import '../../../../core/error/failures.dart';
import '../../../vehicles/domain/entities/vehicle.dart';
import '../../../vehicles/domain/entities/vehicle_document.dart';
import '../entities/collaborator.dart';

abstract interface class CollaboratorRepository {
  /// `null` tant qu'aucune demande n'a été faite.
  Future<Either<Failure, CollaboratorProfile?>> getProfile();
  Future<Either<Failure, CollaboratorProfile>> apply({
    required CollaboratorKind kind,
    String? businessName,
    String? zone,
    String? whatsapp,
  });
  Future<Either<Failure, Unit>> uploadKycDocument(
    KycDocumentKind kind,
    UploadFile file,
  );
  Future<Either<Failure, CollaboratorDashboard>> getDashboard();
  Future<Either<Failure, List<Vehicle>>> getVehicles({VehicleStatus? status});
  Future<Either<Failure, Vehicle>> createVehicle(VehicleInput input);
  Future<Either<Failure, Vehicle>> updateVehicle(int id, VehicleInput input);
  Future<Either<Failure, Vehicle>> addPhoto(int id, UploadFile file);
  Future<Either<Failure, Vehicle>> removePhoto(int id, String key);
  Future<Either<Failure, VehicleDocuments>> getDocuments(int id);

  /// Archive une pièce : privée, immuable. Une correction est une nouvelle pièce.
  Future<Either<Failure, Unit>> uploadDocument(
    int id,
    VehicleDocumentKind kind,
    UploadFile file, {
    double? latitude,
    double? longitude,
  });
  Future<Either<Failure, Vehicle>> submit(int id);

  // --- Brouillon local du formulaire d'ajout ---
  Future<Either<Failure, VehicleDraft?>> readDraft();
  Future<Either<Failure, Unit>> saveDraft(VehicleDraft draft);
  Future<Either<Failure, Unit>> clearDraft();
}
