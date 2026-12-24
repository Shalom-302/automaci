import '../../../../core/constants/app_constants.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../shared/mock/mock_store.dart';
import '../../../sales/domain/entities/sale.dart';
import '../../domain/entities/market.dart';
import '../../domain/entities/vehicle.dart';
import '../../domain/entities/vehicle_filter.dart';
import 'vehicle_remote_data_source.dart';

/// Implémentation SIMULÉE : lit et alimente le [MockStore].
class VehicleMockDataSource implements VehicleRemoteDataSource {
  final MockStore _store = MockStore.instance;

  Future<void> _wait([int ms = 250]) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  Set<int> get _favorites {
    final user = _store.currentUser;
    return user == null ? const {} : _store.favorites[user.id] ?? const {};
  }

  Vehicle _decorate(Vehicle v) => v.copyWith(isFavorite: _favorites.contains(v.id));

  Iterable<Vehicle> get _published =>
      _store.vehicles.where((v) => v.status == VehicleStatus.publie);

  @override
  Future<VehiclePage> getVehicles(
    VehicleFilter filter, {
    int page = 1,
    int size = VehicleFilter.pageSize,
  }) async {
    await _wait();
    final list = _published.where(filter.matches).map(_decorate).toList()
      ..sort(filter.compare);
    return VehiclePage(
      items: list.skip((page - 1) * size).take(size).toList(),
      total: list.length,
      page: page,
      size: size,
    );
  }

  @override
  Future<List<BrandCount>> getBrands() async {
    await _wait(150);
    final counts = <String, int>{};
    for (final v in _published) {
      counts[v.brand] = (counts[v.brand] ?? 0) + 1;
    }
    return [
      for (final entry in counts.entries)
        BrandCount(brand: entry.key, count: entry.value),
    ]..sort((a, b) => b.count.compareTo(a.count));
  }

  @override
  Future<Cote> getCote({
    required String brand,
    required String model,
    required int year,
  }) async {
    await _wait(400);
    bool same(Vehicle v) =>
        v.brand.toLowerCase() == brand.toLowerCase() &&
        v.model.toLowerCase() == model.toLowerCase() &&
        (v.year - year).abs() <= 2;
    final prices = <int>[
      for (final v in _published.where(same)) v.price,
      for (final s in _store.sales.where((s) => s.status == SaleStatus.conclue))
        if (_store.vehicleById(s.vehicleId) case final v? when same(v))
          s.agreedPrice,
    ];
    return Cote.fromPrices(prices);
  }

  @override
  Future<List<Vehicle>> getFavorites() async {
    await _wait();
    final ids = _store.favorites[_store.userId] ?? const <int>{};
    return [
      for (final v in _store.vehicles)
        if (ids.contains(v.id)) v.copyWith(isFavorite: true),
    ];
  }

  @override
  Future<Vehicle> getVehicle(int id) async {
    await _wait();
    final vehicle = _store.vehicleById(id);
    final user = _store.currentUser;
    final visible = vehicle != null &&
        (vehicle.status == VehicleStatus.publie ||
            vehicle.status == VehicleStatus.vendu ||
            vehicle.ownerId == user?.id ||
            (user?.isAdmin ?? false));
    if (!visible) {
      throw const ServerException(
        message: 'Ce véhicule n\'est plus disponible.',
        statusCode: 404,
      );
    }
    return _decorate(vehicle);
  }

  @override
  Future<bool> setFavorite(int id, {required bool favorite}) async {
    await _wait(150);
    final set = _store.favorites.putIfAbsent(_store.userId, () => <int>{});
    favorite ? set.add(id) : set.remove(id);
    return favorite;
  }

  @override
  Future<List<SearchAlert>> getAlerts() async {
    await _wait();
    return [...?_store.alerts[_store.userId]];
  }

  @override
  Future<SearchAlert> createAlert(SearchAlert alert) async {
    await _wait(350);
    final list = _store.alerts.putIfAbsent(_store.userId, () => []);
    if (list.length >= AppConstants.maxAlerts) {
      throw const ServerException(
        message: 'Vous avez déjà 5 alertes : supprimez-en une pour continuer.',
        statusCode: 400,
      );
    }
    final created = SearchAlert(
      id: _store.nextId(),
      brand: alert.brand,
      model: alert.model,
      maxPrice: alert.maxPrice,
      commune: alert.commune,
      inspectedOnly: alert.inspectedOnly,
    );
    list.add(created);
    return created;
  }

  @override
  Future<void> deleteAlert(int id) async {
    await _wait(150);
    _store.alerts[_store.userId]?.removeWhere((a) => a.id == id);
  }
}
