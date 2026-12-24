import 'package:fpdart/fpdart.dart';

import '../../../../core/domain/upload_file.dart';
import '../../../../core/error/failures.dart';
import '../entities/sale.dart';

abstract interface class SaleRepository {
  Future<Either<Failure, Sale>> open({
    required int vehicleId,
    required int agreedPrice,
    required PaymentMethod paymentMethod,
    required String buyerFullName,
    required String buyerIdNumber,
  });
  Future<Either<Failure, List<Sale>>> getMine();
  Future<Either<Failure, Sale>> getSale(int id);
  Future<Either<Failure, Sale>> cancel(int id);

  /// Acte de cession PDF privé.
  Future<Either<Failure, PrivateFile>> downloadDeed(int id);

  /// Ventes du collaborateur connecté.
  Future<Either<Failure, List<Sale>>> getCollaboratorSales();
  Future<Either<Failure, Sale>> conclude(
    int id, {
    required String sellerFullName,
    required String sellerIdNumber,
  });
}
