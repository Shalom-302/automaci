import 'package:fpdart/fpdart.dart';

import '../../../../core/domain/geo_position.dart';
import '../../../../core/domain/upload_file.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../vehicles/domain/entities/vehicle.dart';
import '../../../vehicles/domain/entities/vehicle_document.dart';
import '../entities/collaborator.dart';
import '../repositories/collaborator_repository.dart';

/// Contrôle commun d'un fichier avant envoi (format et taille).
Failure? checkUpload(UploadFile file, {required List<String> extensions}) {
  if (!extensions.contains(file.extension)) {
    return ValidationFailure(
      'Format non accepté. Formats admis : ${extensions.join(', ')}.',
    );
  }
  if (file.bytes.length > UploadFile.maxBytes) {
    return const ValidationFailure('Fichier trop volumineux (10 Mo maximum).');
  }
  return null;
}

class GetCollaboratorProfileUseCase
    implements UseCase<CollaboratorProfile?, NoParams> {
  const GetCollaboratorProfileUseCase(this._repository);
  final CollaboratorRepository _repository;

  @override
  Future<Either<Failure, CollaboratorProfile?>> call(NoParams params) =>
      _repository.getProfile();
}

typedef ApplyParams = ({
  CollaboratorKind kind,
  String? businessName,
  String? zone,
  String? whatsapp,
  bool acceptCharter,
});

/// Use Case : demander le statut de collaborateur.
///
/// Règles du domaine : la charte anti-contournement doit être acceptée, et
/// un parc automobile doit indiquer sa raison sociale.
class ApplyCollaboratorUseCase
    implements UseCase<CollaboratorProfile, ApplyParams> {
  const ApplyCollaboratorUseCase(this._repository);
  final CollaboratorRepository _repository;

  @override
  Future<Either<Failure, CollaboratorProfile>> call(ApplyParams params) async {
    if (!params.acceptCharter) {
      return const Left(
        ValidationFailure('Acceptez la charte anti-contournement pour continuer.'),
      );
    }
    if (params.kind == CollaboratorKind.parc &&
        (params.businessName?.trim().isEmpty ?? true)) {
      return const Left(
        ValidationFailure('Indiquez la raison sociale du parc automobile.'),
      );
    }
    return _repository.apply(
      kind: params.kind,
      businessName: params.businessName,
      zone: params.zone,
      whatsapp: params.whatsapp,
    );
  }
}

class UploadKycDocumentUseCase
    implements UseCase<Unit, ({KycDocumentKind kind, UploadFile file})> {
  const UploadKycDocumentUseCase(this._repository);
  final CollaboratorRepository _repository;

  @override
  Future<Either<Failure, Unit>> call(
    ({KycDocumentKind kind, UploadFile file}) params,
  ) async {
    final failure =
        checkUpload(params.file, extensions: UploadFile.documentExtensions);
    if (failure != null) return Left(failure);
    return _repository.uploadKycDocument(params.kind, params.file);
  }
}

class GetCollaboratorDashboardUseCase
    implements UseCase<CollaboratorDashboard, NoParams> {
  const GetCollaboratorDashboardUseCase(this._repository);
  final CollaboratorRepository _repository;

  @override
  Future<Either<Failure, CollaboratorDashboard>> call(NoParams params) =>
      _repository.getDashboard();
}

class GetMyVehiclesUseCase implements UseCase<List<Vehicle>, VehicleStatus?> {
  const GetMyVehiclesUseCase(this._repository);
  final CollaboratorRepository _repository;

  @override
  Future<Either<Failure, List<Vehicle>>> call(VehicleStatus? params) =>
      _repository.getVehicles(status: params);
}

/// Use Case : créer (id nul) ou modifier un véhicule après validation.
class SaveVehicleUseCase
    implements UseCase<Vehicle, ({int? id, VehicleInput input})> {
  const SaveVehicleUseCase(this._repository);
  final CollaboratorRepository _repository;

  @override
  Future<Either<Failure, Vehicle>> call(
    ({int? id, VehicleInput input}) params,
  ) async {
    final error = params.input.validate();
    if (error != null) return Left(ValidationFailure(error));
    final id = params.id;
    return id == null
        ? _repository.createVehicle(params.input)
        : _repository.updateVehicle(id, params.input);
  }
}

class AddVehiclePhotoUseCase
    implements UseCase<Vehicle, ({Vehicle vehicle, UploadFile file})> {
  const AddVehiclePhotoUseCase(this._repository);
  final CollaboratorRepository _repository;

  static const photoExtensions = ['jpg', 'jpeg', 'png', 'webp'];
  static const int maxPhotos = 12;

  @override
  Future<Either<Failure, Vehicle>> call(
    ({Vehicle vehicle, UploadFile file}) params,
  ) async {
    if (params.vehicle.photos.length >= maxPhotos) {
      return const Left(ValidationFailure('12 photos au maximum par véhicule.'));
    }
    final failure = checkUpload(params.file, extensions: photoExtensions);
    if (failure != null) return Left(failure);
    return _repository.addPhoto(params.vehicle.id, params.file);
  }
}

class RemoveVehiclePhotoUseCase
    implements UseCase<Vehicle, ({int id, String key})> {
  const RemoveVehiclePhotoUseCase(this._repository);
  final CollaboratorRepository _repository;

  @override
  Future<Either<Failure, Vehicle>> call(({int id, String key}) params) =>
      _repository.removePhoto(params.id, params.key);
}

class GetVehicleDocumentsUseCase implements UseCase<VehicleDocuments, int> {
  const GetVehicleDocumentsUseCase(this._repository);
  final CollaboratorRepository _repository;

  @override
  Future<Either<Failure, VehicleDocuments>> call(int params) =>
      _repository.getDocuments(params);
}

typedef UploadVehicleDocumentParams = ({
  int id,
  VehicleDocumentKind kind,
  UploadFile file,
  GeoPosition? position,
});

/// Use Case : archiver une pièce, avec la position de l'appareil si elle
/// est connue (une pièce sans position reste acceptée).
class UploadVehicleDocumentUseCase
    implements UseCase<Unit, UploadVehicleDocumentParams> {
  const UploadVehicleDocumentUseCase(this._repository);
  final CollaboratorRepository _repository;

  @override
  Future<Either<Failure, Unit>> call(UploadVehicleDocumentParams params) async {
    final failure =
        checkUpload(params.file, extensions: UploadFile.documentExtensions);
    if (failure != null) return Left(failure);
    return _repository.uploadDocument(
      params.id,
      params.kind,
      params.file,
      latitude: params.position?.latitude,
      longitude: params.position?.longitude,
    );
  }
}

/// Use Case : soumettre le véhicule au contrôle.
///
/// Règle de complétude portée par le domaine : 4 photos et toutes les pièces
/// obligatoires (la déclaration en douane seulement si le véhicule est importé).
class SubmitVehicleUseCase
    implements UseCase<Vehicle, ({Vehicle vehicle, VehicleDocuments documents})> {
  const SubmitVehicleUseCase(this._repository);
  final CollaboratorRepository _repository;

  @override
  Future<Either<Failure, Vehicle>> call(
    ({Vehicle vehicle, VehicleDocuments documents}) params,
  ) async {
    final vehicle = params.vehicle;
    if (vehicle.photos.length < DocumentChecklist.minPhotos) {
      return const Left(
        ValidationFailure('Ajoutez au moins 4 photos avant de soumettre.'),
      );
    }
    final missing = DocumentChecklist.missing(
      vehicle.origin,
      params.documents.documents.map((d) => d.kind),
    );
    if (missing.isNotEmpty) {
      return Left(
        ValidationFailure(
          'Pièces manquantes : ${missing.map((k) => k.label).join(', ')}.',
        ),
      );
    }
    return _repository.submit(vehicle.id);
  }
}

class ReadVehicleDraftUseCase implements UseCase<VehicleDraft?, NoParams> {
  const ReadVehicleDraftUseCase(this._repository);
  final CollaboratorRepository _repository;

  @override
  Future<Either<Failure, VehicleDraft?>> call(NoParams params) =>
      _repository.readDraft();
}

class SaveVehicleDraftUseCase implements UseCase<Unit, VehicleDraft> {
  const SaveVehicleDraftUseCase(this._repository);
  final CollaboratorRepository _repository;

  @override
  Future<Either<Failure, Unit>> call(VehicleDraft params) =>
      _repository.saveDraft(params);
}

class ClearVehicleDraftUseCase implements UseCase<Unit, NoParams> {
  const ClearVehicleDraftUseCase(this._repository);
  final CollaboratorRepository _repository;

  @override
  Future<Either<Failure, Unit>> call(NoParams params) =>
      _repository.clearDraft();
}
