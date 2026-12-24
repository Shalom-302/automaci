import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/network/error_mapper.dart';
import '../../../../core/utils/json_read.dart';
import '../../domain/entities/market.dart';
import '../../domain/entities/vehicle.dart';
import '../../domain/entities/vehicle_filter.dart';
import '../models/vehicle_model.dart';

/// Contrat de la source de données distante du catalogue.
abstract interface class VehicleRemoteDataSource {
  Future<VehiclePage> getVehicles(
    VehicleFilter filter, {
    int page = 1,
    int size = VehicleFilter.pageSize,
  });
  Future<List<BrandCount>> getBrands();
  Future<Cote> getCote({required String brand, required String model, required int year});
  Future<List<Vehicle>> getFavorites();
  Future<Vehicle> getVehicle(int id);
  Future<bool> setFavorite(int id, {required bool favorite});
  Future<List<SearchAlert>> getAlerts();
  Future<SearchAlert> createAlert(SearchAlert alert);
  Future<void> deleteAlert(int id);
}

/// Implémentation réelle : l'enveloppe `{code, msg, data}` est déjà retirée
/// par l'intercepteur, `response.data` est directement le contenu.
class VehicleRemoteDataSourceImpl implements VehicleRemoteDataSource {
  VehicleRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  @override
  Future<VehiclePage> getVehicles(
    VehicleFilter filter, {
    int page = 1,
    int size = VehicleFilter.pageSize,
  }) =>
      _guard(() async {
        final response = await _dio.get(
          ApiEndpoints.vehicles,
          queryParameters: filter.toQueryParameters(page: page, size: size),
        );
        return VehicleModel.pageFromJson(response.data, page: page, size: size);
      });

  @override
  Future<List<BrandCount>> getBrands() => _guard(() async {
        final response = await _dio.get(ApiEndpoints.vehicleBrands);
        return [
          for (final b in asMapList(response.data))
            BrandCount(brand: asString(b['brand']), count: asInt(b['count'])),
        ];
      });

  @override
  Future<Cote> getCote({
    required String brand,
    required String model,
    required int year,
  }) =>
      _guard(() async {
        final response = await _dio.get(
          ApiEndpoints.vehicleCote,
          queryParameters: {'brand': brand, 'model': model, 'year': year},
        );
        return VehicleModel.coteFromJson(response.data);
      });

  @override
  Future<List<Vehicle>> getFavorites() => _guard(() async {
        final response = await _dio.get(ApiEndpoints.vehicleFavorites);
        return [
          for (final v in VehicleModel.listFromJson(response.data))
            v.copyWith(isFavorite: true),
        ];
      });

  @override
  Future<Vehicle> getVehicle(int id) => _guard(() async {
        final response = await _dio.get(ApiEndpoints.vehicle(id));
        return VehicleModel.fromJson((response.data as Map).cast<String, dynamic>());
      });

  @override
  Future<bool> setFavorite(int id, {required bool favorite}) => _guard(() async {
        final response = await _dio.put(
          ApiEndpoints.vehicleFavorite(id),
          data: {'favorite': favorite},
        );
        final data = response.data;
        return data is Map ? asBool(data['is_favorite']) : favorite;
      });

  @override
  Future<List<SearchAlert>> getAlerts() => _guard(() async {
        final response = await _dio.get(ApiEndpoints.alerts);
        return [
          for (final a in asMapList(response.data)) VehicleModel.alertFromJson(a),
        ];
      });

  @override
  Future<SearchAlert> createAlert(SearchAlert alert) => _guard(() async {
        final response = await _dio.post(
          ApiEndpoints.alerts,
          data: VehicleModel.alertToJson(alert),
        );
        return VehicleModel.alertFromJson(
          (response.data as Map).cast<String, dynamic>(),
        );
      });

  @override
  Future<void> deleteAlert(int id) => _guard(() async {
        await _dio.delete(ApiEndpoints.alert(id));
      });
}
