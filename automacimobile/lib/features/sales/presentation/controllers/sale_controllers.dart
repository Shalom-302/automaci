import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/domain/upload_file.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../../core/utils/either_x.dart';
import '../../../vehicles/presentation/controllers/vehicle_controllers.dart';
import '../../domain/entities/sale.dart';
import '../providers/sale_providers.dart';

final mySalesProvider = FutureProvider.autoDispose<List<Sale>>((ref) async =>
    (await ref.watch(getMySalesUseCaseProvider).call(const NoParams())).unwrap());

final collaboratorSalesProvider = FutureProvider.autoDispose<List<Sale>>(
    (ref) async =>
        (await ref.watch(getCollaboratorSalesUseCaseProvider).call(const NoParams()))
            .unwrap());

final saleDetailProvider = FutureProvider.autoDispose.family<Sale, int>(
    (ref, id) async => (await ref.watch(getSaleUseCaseProvider).call(id)).unwrap());

class SaleActions {
  SaleActions(this._ref);

  final Ref _ref;

  void _refresh(int? id) {
    _ref.invalidate(mySalesProvider);
    _ref.invalidate(collaboratorSalesProvider);
    if (id != null) _ref.invalidate(saleDetailProvider(id));
  }

  Future<Either<Failure, Sale>> open(OpenSaleParamsView params) async {
    final result = await _ref.read(openSaleUseCaseProvider).call((
      vehicleId: params.vehicleId,
      agreedPrice: params.agreedPrice,
      paymentMethod: params.paymentMethod,
      buyerFullName: params.buyerFullName,
      buyerIdNumber: params.buyerIdNumber,
    ));
    if (result.isRight()) _refresh(null);
    return result;
  }

  Future<Either<Failure, Sale>> cancel(int id) async {
    final result = await _ref.read(cancelSaleUseCaseProvider).call(id);
    if (result.isRight()) _refresh(id);
    return result;
  }

  Future<Either<Failure, Sale>> conclude(
    int id, {
    required String sellerFullName,
    required String sellerIdNumber,
  }) async {
    final result = await _ref.read(concludeSaleUseCaseProvider).call((
      id: id,
      sellerFullName: sellerFullName,
      sellerIdNumber: sellerIdNumber,
    ));
    if (result.isRight()) {
      _refresh(id);
      // Le véhicule passe à « vendu » : le catalogue change.
      _ref.invalidate(vehicleListProvider);
    }
    return result;
  }

  Future<Either<Failure, PrivateFile>> downloadDeed(int id) =>
      _ref.read(downloadDeedUseCaseProvider).call(id);
}

/// Saisie du formulaire d'ouverture d'un dossier de cession.
class OpenSaleParamsView {
  const OpenSaleParamsView({
    required this.vehicleId,
    required this.agreedPrice,
    required this.paymentMethod,
    required this.buyerFullName,
    required this.buyerIdNumber,
  });

  final int vehicleId;
  final int agreedPrice;
  final PaymentMethod paymentMethod;
  final String buyerFullName;
  final String buyerIdNumber;
}

final saleActionsProvider = Provider(SaleActions.new);
