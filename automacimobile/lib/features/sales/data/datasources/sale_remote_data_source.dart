import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/data/datasources/file_transfer.dart';
import '../../../../core/domain/upload_file.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/network/error_mapper.dart';
import '../../../../shared/mock/mock_store.dart';
import '../../../vehicles/domain/entities/vehicle.dart';
import '../../domain/entities/sale.dart';
import '../models/sale_model.dart';

abstract interface class SaleRemoteDataSource {
  Future<Sale> open({
    required int vehicleId,
    required int agreedPrice,
    required PaymentMethod paymentMethod,
    required String buyerFullName,
    required String buyerIdNumber,
  });
  Future<List<Sale>> getMine();
  Future<Sale> getSale(int id);
  Future<Sale> cancel(int id);
  Future<PrivateFile> downloadDeed(int id);
  Future<List<Sale>> getCollaboratorSales();
  Future<Sale> conclude(
    int id, {
    required String sellerFullName,
    required String sellerIdNumber,
  });
}

class SaleRemoteDataSourceImpl implements SaleRemoteDataSource {
  SaleRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  Sale _one(Response<dynamic> response) =>
      SaleModel.fromJson((response.data as Map).cast<String, dynamic>());

  @override
  Future<Sale> open({
    required int vehicleId,
    required int agreedPrice,
    required PaymentMethod paymentMethod,
    required String buyerFullName,
    required String buyerIdNumber,
  }) =>
      _guard(() async => _one(
            await _dio.post(
              ApiEndpoints.sales,
              data: {
                'vehicle_id': vehicleId,
                'agreed_price': agreedPrice,
                'payment_method': paymentMethod.apiValue,
                'buyer_full_name': buyerFullName,
                'buyer_id_number': buyerIdNumber,
              },
            ),
          ));

  @override
  Future<List<Sale>> getMine() => _guard(
      () async => SaleModel.listFromJson((await _dio.get(ApiEndpoints.mySales)).data));

  @override
  Future<Sale> getSale(int id) =>
      _guard(() async => _one(await _dio.get(ApiEndpoints.sale(id))));

  @override
  Future<Sale> cancel(int id) =>
      _guard(() async => _one(await _dio.put(ApiEndpoints.saleCancel(id))));

  @override
  Future<PrivateFile> downloadDeed(int id) => _guard(
        () => downloadPrivateFile(
          _dio,
          ApiEndpoints.saleDeed(id),
          fileName: 'acte-de-cession-$id.pdf',
        ),
      );

  @override
  Future<List<Sale>> getCollaboratorSales() => _guard(() async =>
      SaleModel.listFromJson((await _dio.get(ApiEndpoints.collaboratorSales)).data));

  @override
  Future<Sale> conclude(
    int id, {
    required String sellerFullName,
    required String sellerIdNumber,
  }) =>
      _guard(() async => _one(
            await _dio.put(
              ApiEndpoints.collaboratorSaleConclude(id),
              data: {
                'seller_full_name': sellerFullName,
                'seller_id_number': sellerIdNumber,
              },
            ),
          ));
}

/// Implémentation SIMULÉE : lit et alimente le [MockStore].
class SaleMockDataSource implements SaleRemoteDataSource {
  final MockStore _store = MockStore.instance;

  Future<void> _wait([int ms = 300]) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  Sale _find(int id) {
    final userId = _store.userId;
    final sale = _store.sales.firstWhere(
      (s) => s.id == id,
      orElse: () => throw const ServerException(
        message: 'Dossier de cession introuvable.',
        statusCode: 404,
      ),
    );
    final allowed = sale.buyerId == userId ||
        sale.collaboratorId == userId ||
        (_store.currentUser?.isAdmin ?? false);
    if (!allowed) {
      throw const ServerException(
        message: 'Ce dossier ne vous concerne pas.',
        statusCode: 403,
      );
    }
    return sale;
  }

  Sale _copy(
    Sale s, {
    SaleStatus? status,
    String? sellerFullName,
    String? sellerIdNumber,
    DateTime? concludedAt,
    String? deedSha256,
  }) {
    final updated = Sale(
      id: s.id,
      vehicleId: s.vehicleId,
      buyerId: s.buyerId,
      collaboratorId: s.collaboratorId,
      agreedPrice: s.agreedPrice,
      paymentMethod: s.paymentMethod,
      buyerFullName: s.buyerFullName,
      buyerIdNumber: s.buyerIdNumber,
      status: status ?? s.status,
      vehicle: s.vehicle,
      sellerFullName: sellerFullName ?? s.sellerFullName,
      sellerIdNumber: sellerIdNumber ?? s.sellerIdNumber,
      concludedAt: concludedAt ?? s.concludedAt,
      deedSha256: deedSha256 ?? s.deedSha256,
      commissionRate: s.commissionRate,
      commissionAmount: s.commissionAmount,
      commissionStatus: s.commissionStatus,
      createdAt: s.createdAt,
    );
    _store.sales[_store.sales.indexOf(s)] = updated;
    return updated;
  }

  @override
  Future<Sale> open({
    required int vehicleId,
    required int agreedPrice,
    required PaymentMethod paymentMethod,
    required String buyerFullName,
    required String buyerIdNumber,
  }) async {
    await _wait(500);
    final userId = _store.userId;
    final vehicle = _store.vehicleById(vehicleId);
    if (vehicle == null || vehicle.status != VehicleStatus.publie) {
      throw const ServerException(
        message: 'Ce véhicule n\'est plus disponible.',
        statusCode: 400,
      );
    }
    if (vehicle.ownerId == userId) {
      throw const ServerException(
        message: 'Vous ne pouvez pas ouvrir une vente sur votre propre véhicule.',
        statusCode: 403,
      );
    }
    final error = SaleRules.validate(agreedPrice, paymentMethod);
    if (error != null) throw ServerException(message: error, statusCode: 400);
    if (_store.sales.any((s) => s.vehicleId == vehicleId && s.isOpen)) {
      throw const ServerException(
        message: 'Un dossier de cession est déjà ouvert sur ce véhicule.',
        statusCode: 400,
      );
    }
    final created = Sale(
      id: _store.nextId(),
      vehicleId: vehicleId,
      buyerId: userId,
      collaboratorId: vehicle.ownerId,
      agreedPrice: agreedPrice,
      paymentMethod: paymentMethod,
      buyerFullName: buyerFullName,
      buyerIdNumber: buyerIdNumber,
      vehicle: VehicleBrief.of(vehicle),
      commissionRate: MockStore.commissionRate,
      commissionAmount:
          SaleRules.commission(agreedPrice, MockStore.commissionRate),
      createdAt: DateTime.now(),
    );
    _store.sales.add(created);
    return created;
  }

  @override
  Future<List<Sale>> getMine() async {
    await _wait();
    final userId = _store.userId;
    return _store.sales.reversed.where((s) => s.buyerId == userId).toList();
  }

  @override
  Future<Sale> getSale(int id) async {
    await _wait();
    return _find(id);
  }

  @override
  Future<Sale> cancel(int id) async {
    await _wait();
    final sale = _find(id);
    if (!sale.isOpen) {
      throw const ServerException(
        message: 'Ce dossier n\'est plus ouvert.',
        statusCode: 400,
      );
    }
    return _copy(sale, status: SaleStatus.annulee);
  }

  @override
  Future<PrivateFile> downloadDeed(int id) async {
    await _wait(500);
    final sale = _find(id);
    if (!sale.deedAvailable) {
      throw const ServerException(
        message: 'L\'acte de cession n\'existe qu\'une fois la vente conclue.',
        statusCode: 404,
      );
    }
    return demoPdf('acte-de-cession-$id.pdf', 'Acte de cession - ${sale.vehicleTitle}');
  }

  @override
  Future<List<Sale>> getCollaboratorSales() async {
    await _wait();
    final userId = _store.userId;
    return _store.sales.reversed.where((s) => s.collaboratorId == userId).toList();
  }

  @override
  Future<Sale> conclude(
    int id, {
    required String sellerFullName,
    required String sellerIdNumber,
  }) async {
    await _wait(600);
    final sale = _find(id);
    if (sale.collaboratorId != _store.userId) {
      throw const ServerException(message: 'Action non autorisée.', statusCode: 403);
    }
    if (!sale.isOpen) {
      throw const ServerException(
        message: 'Ce dossier n\'est plus ouvert.',
        statusCode: 400,
      );
    }
    final vehicle = _store.vehicleById(sale.vehicleId);
    if (vehicle != null) {
      _store.replaceVehicle(vehicle.copyWith(status: VehicleStatus.vendu));
    }
    return _copy(
      sale,
      status: SaleStatus.conclue,
      sellerFullName: sellerFullName,
      sellerIdNumber: sellerIdNumber,
      concludedAt: DateTime.now(),
      deedSha256: _store.fakeSha256(900 + sale.id),
    );
  }
}
