import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../entities/market.dart';
import '../entities/vehicle.dart';
import '../entities/vehicle_filter.dart';

/// Contrat du dépôt du catalogue (couche DOMAIN).
abstract interface class VehicleRepository {
  /// Une page du catalogue public ; [page] commence à 1.
  Future<Either<Failure, VehiclePage>> getVehicles(
    VehicleFilter filter, {
    int page = 1,
    int size = VehicleFilter.pageSize,
  });
  Future<Either<Failure, List<BrandCount>>> getBrands();
  Future<Either<Failure, Cote>> getCote({
    required String brand,
    required String model,
    required int year,
  });
  Future<Either<Failure, List<Vehicle>>> getFavorites();
  Future<Either<Failure, Vehicle>> getVehicle(int id);

  /// Renvoie le nouvel état « favori ».
  Future<Either<Failure, bool>> setFavorite(int id, {required bool favorite});
  Future<Either<Failure, List<SearchAlert>>> getAlerts();
  Future<Either<Failure, SearchAlert>> createAlert(SearchAlert alert);
  Future<Either<Failure, Unit>> deleteAlert(int id);
}
