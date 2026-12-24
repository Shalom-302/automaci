import 'package:fpdart/fpdart.dart';

import '../../../../core/domain/upload_file.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/network/error_mapper.dart';
import '../../domain/entities/sale.dart';
import '../../domain/repositories/sale_repository.dart';
import '../datasources/sale_remote_data_source.dart';

class SaleRepositoryImpl implements SaleRepository {
  SaleRepositoryImpl(this._remote);

  final SaleRemoteDataSource _remote;

  @override
  Future<Either<Failure, Sale>> open({
    required int vehicleId,
    required int agreedPrice,
    required PaymentMethod paymentMethod,
    required String buyerFullName,
    required String buyerIdNumber,
  }) =>
      guardRepository(
        () => _remote.open(
          vehicleId: vehicleId,
          agreedPrice: agreedPrice,
          paymentMethod: paymentMethod,
          buyerFullName: buyerFullName,
          buyerIdNumber: buyerIdNumber,
        ),
        unauthorizedMessage: 'Connectez-vous pour ouvrir un dossier de cession.',
      );

  @override
  Future<Either<Failure, List<Sale>>> getMine() => guardRepository(_remote.getMine);

  @override
  Future<Either<Failure, Sale>> getSale(int id) =>
      guardRepository(() => _remote.getSale(id));

  @override
  Future<Either<Failure, Sale>> cancel(int id) =>
      guardRepository(() => _remote.cancel(id));

  @override
  Future<Either<Failure, PrivateFile>> downloadDeed(int id) =>
      guardRepository(() => _remote.downloadDeed(id));

  @override
  Future<Either<Failure, List<Sale>>> getCollaboratorSales() =>
      guardRepository(_remote.getCollaboratorSales);

  @override
  Future<Either<Failure, Sale>> conclude(
    int id, {
    required String sellerFullName,
    required String sellerIdNumber,
  }) =>
      guardRepository(
        () => _remote.conclude(
          id,
          sellerFullName: sellerFullName,
          sellerIdNumber: sellerIdNumber,
        ),
      );
}
