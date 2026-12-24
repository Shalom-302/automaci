import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/market.dart';
import '../entities/vehicle.dart';
import '../entities/vehicle_filter.dart';
import '../repositories/vehicle_repository.dart';

typedef VehiclePageParams = ({VehicleFilter filter, int page});

/// Use Case : lire une page du catalogue public.
class GetVehiclesUseCase implements UseCase<VehiclePage, VehiclePageParams> {
  const GetVehiclesUseCase(this._repository);
  final VehicleRepository _repository;

  @override
  Future<Either<Failure, VehiclePage>> call(VehiclePageParams params) =>
      _repository.getVehicles(params.filter, page: params.page);
}

class GetBrandsUseCase implements UseCase<List<BrandCount>, NoParams> {
  const GetBrandsUseCase(this._repository);
  final VehicleRepository _repository;

  @override
  Future<Either<Failure, List<BrandCount>>> call(NoParams params) =>
      _repository.getBrands();
}

typedef CoteParams = ({String brand, String model, int year});

/// Use Case : estimer la cote. Marque, modèle et année sont obligatoires.
class GetCoteUseCase implements UseCase<Cote, CoteParams> {
  const GetCoteUseCase(this._repository);
  final VehicleRepository _repository;

  @override
  Future<Either<Failure, Cote>> call(CoteParams params) async {
    if (params.brand.trim().isEmpty || params.model.trim().isEmpty) {
      return const Left(ValidationFailure('Indiquez la marque et le modèle.'));
    }
    final maxYear = DateTime.now().year + 1;
    if (params.year < 1980 || params.year > maxYear) {
      return Left(ValidationFailure('Année attendue entre 1980 et $maxYear.'));
    }
    return _repository.getCote(
      brand: params.brand.trim(),
      model: params.model.trim(),
      year: params.year,
    );
  }
}

class GetFavoritesUseCase implements UseCase<List<Vehicle>, NoParams> {
  const GetFavoritesUseCase(this._repository);
  final VehicleRepository _repository;

  @override
  Future<Either<Failure, List<Vehicle>>> call(NoParams params) =>
      _repository.getFavorites();
}

class GetVehicleUseCase implements UseCase<Vehicle, int> {
  const GetVehicleUseCase(this._repository);
  final VehicleRepository _repository;

  @override
  Future<Either<Failure, Vehicle>> call(int params) =>
      _repository.getVehicle(params);
}

class SetFavoriteUseCase implements UseCase<bool, ({int id, bool favorite})> {
  const SetFavoriteUseCase(this._repository);
  final VehicleRepository _repository;

  @override
  Future<Either<Failure, bool>> call(({int id, bool favorite}) params) =>
      _repository.setFavorite(params.id, favorite: params.favorite);
}

class GetAlertsUseCase implements UseCase<List<SearchAlert>, NoParams> {
  const GetAlertsUseCase(this._repository);
  final VehicleRepository _repository;

  @override
  Future<Either<Failure, List<SearchAlert>>> call(NoParams params) =>
      _repository.getAlerts();
}

class CreateAlertUseCase implements UseCase<SearchAlert, SearchAlert> {
  const CreateAlertUseCase(this._repository);
  final VehicleRepository _repository;

  @override
  Future<Either<Failure, SearchAlert>> call(SearchAlert params) =>
      _repository.createAlert(params);
}

class DeleteAlertUseCase implements UseCase<Unit, int> {
  const DeleteAlertUseCase(this._repository);
  final VehicleRepository _repository;

  @override
  Future<Either<Failure, Unit>> call(int params) =>
      _repository.deleteAlert(params);
}
