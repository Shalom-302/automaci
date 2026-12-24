import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_environment.dart';
import '../../../../core/providers/core_providers.dart';
import '../../data/datasources/vehicle_mock_data_source.dart';
import '../../data/datasources/vehicle_remote_data_source.dart';
import '../../data/repositories/vehicle_repository_impl.dart';
import '../../domain/repositories/vehicle_repository.dart';
import '../../domain/usecases/vehicle_usecases.dart';

/// Injection de dépendances de la fonctionnalité « vehicles ».

final vehicleRemoteDataSourceProvider = Provider<VehicleRemoteDataSource>((ref) {
  if (AppEnvironment.useMockData) return VehicleMockDataSource();
  return VehicleRemoteDataSourceImpl(ref.watch(dioProvider));
});

final vehicleRepositoryProvider = Provider<VehicleRepository>(
  (ref) => VehicleRepositoryImpl(ref.watch(vehicleRemoteDataSourceProvider)),
);

final getVehiclesUseCaseProvider =
    Provider((ref) => GetVehiclesUseCase(ref.watch(vehicleRepositoryProvider)));
final getBrandsUseCaseProvider =
    Provider((ref) => GetBrandsUseCase(ref.watch(vehicleRepositoryProvider)));
final getCoteUseCaseProvider =
    Provider((ref) => GetCoteUseCase(ref.watch(vehicleRepositoryProvider)));
final getFavoritesUseCaseProvider =
    Provider((ref) => GetFavoritesUseCase(ref.watch(vehicleRepositoryProvider)));
final getVehicleUseCaseProvider =
    Provider((ref) => GetVehicleUseCase(ref.watch(vehicleRepositoryProvider)));
final setFavoriteUseCaseProvider =
    Provider((ref) => SetFavoriteUseCase(ref.watch(vehicleRepositoryProvider)));
final getAlertsUseCaseProvider =
    Provider((ref) => GetAlertsUseCase(ref.watch(vehicleRepositoryProvider)));
final createAlertUseCaseProvider =
    Provider((ref) => CreateAlertUseCase(ref.watch(vehicleRepositoryProvider)));
final deleteAlertUseCaseProvider =
    Provider((ref) => DeleteAlertUseCase(ref.watch(vehicleRepositoryProvider)));
