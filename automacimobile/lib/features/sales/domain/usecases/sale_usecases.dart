import 'package:fpdart/fpdart.dart';

import '../../../../core/domain/upload_file.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/sale.dart';
import '../repositories/sale_repository.dart';

typedef OpenSaleParams = ({
  int vehicleId,
  int agreedPrice,
  PaymentMethod paymentMethod,
  String buyerFullName,
  String buyerIdNumber,
});

/// Use Case : ouvrir un dossier de cession.
///
/// Règle non-custodial portée par le domaine : au-delà de 5 000 000 FCFA,
/// seul le compte séquestre est admis. Le serveur applique la même règle.
class OpenSaleUseCase implements UseCase<Sale, OpenSaleParams> {
  const OpenSaleUseCase(this._repository);
  final SaleRepository _repository;

  @override
  Future<Either<Failure, Sale>> call(OpenSaleParams params) async {
    final error = SaleRules.validate(params.agreedPrice, params.paymentMethod);
    if (error != null) return Left(ValidationFailure(error));
    if (params.buyerFullName.trim().isEmpty) {
      return const Left(ValidationFailure('Indiquez votre nom complet.'));
    }
    if (params.buyerIdNumber.trim().length < SaleRules.minIdNumberLength) {
      return const Left(ValidationFailure(SaleRules.idNumberMessage));
    }
    return _repository.open(
      vehicleId: params.vehicleId,
      agreedPrice: params.agreedPrice,
      paymentMethod: params.paymentMethod,
      buyerFullName: params.buyerFullName.trim(),
      buyerIdNumber: params.buyerIdNumber.trim(),
    );
  }
}

class GetMySalesUseCase implements UseCase<List<Sale>, NoParams> {
  const GetMySalesUseCase(this._repository);
  final SaleRepository _repository;

  @override
  Future<Either<Failure, List<Sale>>> call(NoParams params) =>
      _repository.getMine();
}

class GetSaleUseCase implements UseCase<Sale, int> {
  const GetSaleUseCase(this._repository);
  final SaleRepository _repository;

  @override
  Future<Either<Failure, Sale>> call(int params) => _repository.getSale(params);
}

class CancelSaleUseCase implements UseCase<Sale, int> {
  const CancelSaleUseCase(this._repository);
  final SaleRepository _repository;

  @override
  Future<Either<Failure, Sale>> call(int params) => _repository.cancel(params);
}

class DownloadDeedUseCase implements UseCase<PrivateFile, int> {
  const DownloadDeedUseCase(this._repository);
  final SaleRepository _repository;

  @override
  Future<Either<Failure, PrivateFile>> call(int params) =>
      _repository.downloadDeed(params);
}

class GetCollaboratorSalesUseCase implements UseCase<List<Sale>, NoParams> {
  const GetCollaboratorSalesUseCase(this._repository);
  final SaleRepository _repository;

  @override
  Future<Either<Failure, List<Sale>>> call(NoParams params) =>
      _repository.getCollaboratorSales();
}

typedef ConcludeSaleParams = ({
  int id,
  String sellerFullName,
  String sellerIdNumber,
});

/// Use Case : conclure la vente (génère l'acte de cession côté serveur).
class ConcludeSaleUseCase implements UseCase<Sale, ConcludeSaleParams> {
  const ConcludeSaleUseCase(this._repository);
  final SaleRepository _repository;

  @override
  Future<Either<Failure, Sale>> call(ConcludeSaleParams params) async {
    if (params.sellerFullName.trim().isEmpty) {
      return const Left(ValidationFailure('Indiquez le nom complet du vendeur.'));
    }
    if (params.sellerIdNumber.trim().length < SaleRules.minIdNumberLength) {
      return const Left(ValidationFailure(SaleRules.idNumberMessage));
    }
    return _repository.conclude(
      params.id,
      sellerFullName: params.sellerFullName.trim(),
      sellerIdNumber: params.sellerIdNumber.trim(),
    );
  }
}
