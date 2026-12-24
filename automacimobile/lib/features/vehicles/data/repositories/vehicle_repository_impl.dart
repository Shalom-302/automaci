import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/network/error_mapper.dart';
import '../../domain/entities/market.dart';
import '../../domain/entities/vehicle.dart';
import '../../domain/entities/vehicle_filter.dart';
import '../../domain/repositories/vehicle_repository.dart';
import '../datasources/vehicle_remote_data_source.dart';

class VehicleRepositoryImpl implements VehicleRepository {
  VehicleRepositoryImpl(this._remote);

  final VehicleRemoteDataSource _remote;

  @override
  Future<Either<Failure, VehiclePage>> getVehicles(
    VehicleFilter filter, {
    int page = 1,
    int size = VehicleFilter.pageSize,
  }) =>
      guardRepository(() => _remote.getVehicles(filter, page: page, size: size));

  @override
  Future<Either<Failure, List<BrandCount>>> getBrands() =>
      guardRepository(_remote.getBrands);

  @override
  Future<Either<Failure, Cote>> getCote({
    required String brand,
    required String model,
    required int year,
  }) =>
      guardRepository(
        () => _remote.getCote(brand: brand, model: model, year: year),
      );

  @override
  Future<Either<Failure, List<Vehicle>>> getFavorites() =>
      guardRepository(_remote.getFavorites);

  @override
  Future<Either<Failure, Vehicle>> getVehicle(int id) =>
      guardRepository(() => _remote.getVehicle(id));

  @override
  Future<Either<Failure, bool>> setFavorite(int id, {required bool favorite}) =>
      guardRepository(
        () => _remote.setFavorite(id, favorite: favorite),
        unauthorizedMessage: 'Connectez-vous pour enregistrer un favori.',
      );

  @override
  Future<Either<Failure, List<SearchAlert>>> getAlerts() =>
      guardRepository(_remote.getAlerts);

  @override
  Future<Either<Failure, SearchAlert>> createAlert(SearchAlert alert) =>
      guardRepository(
        () => _remote.createAlert(alert),
        unauthorizedMessage: 'Connectez-vous pour créer une alerte.',
      );

  @override
  Future<Either<Failure, Unit>> deleteAlert(int id) => guardRepository(() async {
        await _remote.deleteAlert(id);
        return unit;
      });
}
