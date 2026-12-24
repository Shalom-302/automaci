import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_environment.dart';
import '../../../../core/providers/core_providers.dart';
import '../../data/datasources/sale_remote_data_source.dart';
import '../../data/repositories/sale_repository_impl.dart';
import '../../domain/repositories/sale_repository.dart';
import '../../domain/usecases/sale_usecases.dart';

final saleRemoteDataSourceProvider = Provider<SaleRemoteDataSource>((ref) {
  if (AppEnvironment.useMockData) return SaleMockDataSource();
  return SaleRemoteDataSourceImpl(ref.watch(dioProvider));
});

final saleRepositoryProvider = Provider<SaleRepository>(
  (ref) => SaleRepositoryImpl(ref.watch(saleRemoteDataSourceProvider)),
);

final openSaleUseCaseProvider =
    Provider((ref) => OpenSaleUseCase(ref.watch(saleRepositoryProvider)));
final getMySalesUseCaseProvider =
    Provider((ref) => GetMySalesUseCase(ref.watch(saleRepositoryProvider)));
final getSaleUseCaseProvider =
    Provider((ref) => GetSaleUseCase(ref.watch(saleRepositoryProvider)));
final cancelSaleUseCaseProvider =
    Provider((ref) => CancelSaleUseCase(ref.watch(saleRepositoryProvider)));
final downloadDeedUseCaseProvider =
    Provider((ref) => DownloadDeedUseCase(ref.watch(saleRepositoryProvider)));
final getCollaboratorSalesUseCaseProvider = Provider(
    (ref) => GetCollaboratorSalesUseCase(ref.watch(saleRepositoryProvider)));
final concludeSaleUseCaseProvider =
    Provider((ref) => ConcludeSaleUseCase(ref.watch(saleRepositoryProvider)));
