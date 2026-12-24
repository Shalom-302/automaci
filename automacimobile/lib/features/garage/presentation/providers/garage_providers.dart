import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_environment.dart';
import '../../../../core/providers/core_providers.dart';
import '../../data/datasources/garage_remote_data_source.dart';
import '../../data/repositories/garage_repository_impl.dart';
import '../../domain/repositories/garage_repository.dart';
import '../../domain/usecases/garage_usecases.dart';

final garageRemoteDataSourceProvider = Provider<GarageRemoteDataSource>((ref) {
  if (AppEnvironment.useMockData) return GarageMockDataSource();
  return GarageRemoteDataSourceImpl(ref.watch(dioProvider));
});

final garageRepositoryProvider = Provider<GarageRepository>(
  (ref) => GarageRepositoryImpl(ref.watch(garageRemoteDataSourceProvider)),
);

final getMyGarageUseCaseProvider =
    Provider((ref) => GetMyGarageUseCase(ref.watch(garageRepositoryProvider)));
final getMissionsUseCaseProvider =
    Provider((ref) => GetMissionsUseCase(ref.watch(garageRepositoryProvider)));
final downloadMissionDocumentUseCaseProvider = Provider(
    (ref) => DownloadMissionDocumentUseCase(ref.watch(garageRepositoryProvider)));
final startMissionUseCaseProvider =
    Provider((ref) => StartMissionUseCase(ref.watch(garageRepositoryProvider)));
final saveGridUseCaseProvider =
    Provider((ref) => SaveGridUseCase(ref.watch(garageRepositoryProvider)));
final uploadReportUseCaseProvider =
    Provider((ref) => UploadReportUseCase(ref.watch(garageRepositoryProvider)));
final certifyMissionUseCaseProvider =
    Provider((ref) => CertifyMissionUseCase(ref.watch(garageRepositoryProvider)));
