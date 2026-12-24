import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_environment.dart';
import '../../../../core/providers/core_providers.dart';
import '../../data/datasources/test_drive_remote_data_source.dart';
import '../../data/repositories/test_drive_repository_impl.dart';
import '../../domain/repositories/test_drive_repository.dart';
import '../../domain/usecases/test_drive_usecases.dart';

final testDriveRemoteDataSourceProvider = Provider<TestDriveRemoteDataSource>((ref) {
  if (AppEnvironment.useMockData) return TestDriveMockDataSource();
  return TestDriveRemoteDataSourceImpl(ref.watch(dioProvider));
});

final testDriveRepositoryProvider = Provider<TestDriveRepository>(
  (ref) => TestDriveRepositoryImpl(ref.watch(testDriveRemoteDataSourceProvider)),
);

final requestTestDriveUseCaseProvider = Provider(
    (ref) => RequestTestDriveUseCase(ref.watch(testDriveRepositoryProvider)));
final getMyTestDrivesUseCaseProvider =
    Provider((ref) => GetMyTestDrivesUseCase(ref.watch(testDriveRepositoryProvider)));
final cancelTestDriveUseCaseProvider =
    Provider((ref) => CancelTestDriveUseCase(ref.watch(testDriveRepositoryProvider)));
final getReceivedTestDrivesUseCaseProvider = Provider(
    (ref) => GetReceivedTestDrivesUseCase(ref.watch(testDriveRepositoryProvider)));
final updateTestDriveStatusUseCaseProvider = Provider(
    (ref) => UpdateTestDriveStatusUseCase(ref.watch(testDriveRepositoryProvider)));
