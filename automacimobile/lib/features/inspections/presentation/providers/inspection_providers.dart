import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_environment.dart';
import '../../../../core/providers/core_providers.dart';
import '../../data/datasources/inspection_remote_data_source.dart';
import '../../data/repositories/inspection_repository_impl.dart';
import '../../domain/repositories/inspection_repository.dart';
import '../../domain/usecases/inspection_usecases.dart';

final inspectionRemoteDataSourceProvider =
    Provider<InspectionRemoteDataSource>((ref) {
  if (AppEnvironment.useMockData) return InspectionMockDataSource();
  return InspectionRemoteDataSourceImpl(ref.watch(dioProvider));
});

final inspectionRepositoryProvider = Provider<InspectionRepository>(
  (ref) => InspectionRepositoryImpl(ref.watch(inspectionRemoteDataSourceProvider)),
);

final getGridTemplateUseCaseProvider = Provider(
    (ref) => GetGridTemplateUseCase(ref.watch(inspectionRepositoryProvider)));
final orderInspectionUseCaseProvider = Provider(
    (ref) => OrderInspectionUseCase(ref.watch(inspectionRepositoryProvider)));
final getMyInspectionsUseCaseProvider = Provider(
    (ref) => GetMyInspectionsUseCase(ref.watch(inspectionRepositoryProvider)));
final getInspectionUseCaseProvider =
    Provider((ref) => GetInspectionUseCase(ref.watch(inspectionRepositoryProvider)));
final cancelInspectionUseCaseProvider = Provider(
    (ref) => CancelInspectionUseCase(ref.watch(inspectionRepositoryProvider)));
final downloadInspectionReportUseCaseProvider = Provider((ref) =>
    DownloadInspectionReportUseCase(ref.watch(inspectionRepositoryProvider)));
