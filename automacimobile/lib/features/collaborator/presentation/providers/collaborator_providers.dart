import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_environment.dart';
import '../../../../core/providers/core_providers.dart';
import '../../data/datasources/collaborator_mock_data_source.dart';
import '../../data/datasources/collaborator_remote_data_source.dart';
import '../../data/datasources/vehicle_draft_local_data_source.dart';
import '../../data/repositories/collaborator_repository_impl.dart';
import '../../domain/repositories/collaborator_repository.dart';
import '../../domain/usecases/collaborator_usecases.dart';

final collaboratorRemoteDataSourceProvider =
    Provider<CollaboratorRemoteDataSource>((ref) {
  if (AppEnvironment.useMockData) return CollaboratorMockDataSource();
  return CollaboratorRemoteDataSourceImpl(ref.watch(dioProvider));
});

final vehicleDraftLocalDataSourceProvider = Provider<VehicleDraftLocalDataSource>(
  (ref) => VehicleDraftLocalDataSourceImpl(ref.watch(secureStorageServiceProvider)),
);

final collaboratorRepositoryProvider = Provider<CollaboratorRepository>(
  (ref) => CollaboratorRepositoryImpl(
    ref.watch(collaboratorRemoteDataSourceProvider),
    ref.watch(vehicleDraftLocalDataSourceProvider),
  ),
);

final getCollaboratorProfileUseCaseProvider = Provider((ref) =>
    GetCollaboratorProfileUseCase(ref.watch(collaboratorRepositoryProvider)));
final applyCollaboratorUseCaseProvider = Provider(
    (ref) => ApplyCollaboratorUseCase(ref.watch(collaboratorRepositoryProvider)));
final uploadKycDocumentUseCaseProvider = Provider(
    (ref) => UploadKycDocumentUseCase(ref.watch(collaboratorRepositoryProvider)));
final getCollaboratorDashboardUseCaseProvider = Provider((ref) =>
    GetCollaboratorDashboardUseCase(ref.watch(collaboratorRepositoryProvider)));
final getMyVehiclesUseCaseProvider = Provider(
    (ref) => GetMyVehiclesUseCase(ref.watch(collaboratorRepositoryProvider)));
final saveVehicleUseCaseProvider =
    Provider((ref) => SaveVehicleUseCase(ref.watch(collaboratorRepositoryProvider)));
final addVehiclePhotoUseCaseProvider = Provider(
    (ref) => AddVehiclePhotoUseCase(ref.watch(collaboratorRepositoryProvider)));
final removeVehiclePhotoUseCaseProvider = Provider(
    (ref) => RemoveVehiclePhotoUseCase(ref.watch(collaboratorRepositoryProvider)));
final getVehicleDocumentsUseCaseProvider = Provider(
    (ref) => GetVehicleDocumentsUseCase(ref.watch(collaboratorRepositoryProvider)));
final uploadVehicleDocumentUseCaseProvider = Provider((ref) =>
    UploadVehicleDocumentUseCase(ref.watch(collaboratorRepositoryProvider)));
final submitVehicleUseCaseProvider = Provider(
    (ref) => SubmitVehicleUseCase(ref.watch(collaboratorRepositoryProvider)));
final readVehicleDraftUseCaseProvider = Provider(
    (ref) => ReadVehicleDraftUseCase(ref.watch(collaboratorRepositoryProvider)));
final saveVehicleDraftUseCaseProvider = Provider(
    (ref) => SaveVehicleDraftUseCase(ref.watch(collaboratorRepositoryProvider)));
final clearVehicleDraftUseCaseProvider = Provider(
    (ref) => ClearVehicleDraftUseCase(ref.watch(collaboratorRepositoryProvider)));
