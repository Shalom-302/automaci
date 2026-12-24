import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../../core/utils/either_x.dart';
import '../../domain/entities/market.dart';
import '../../domain/entities/vehicle.dart';
import '../../domain/entities/vehicle_filter.dart';
import '../providers/vehicle_providers.dart';

/// Critères courants de l'onglet Explorer.
final vehicleFilterProvider =
    StateProvider<VehicleFilter>((ref) => const VehicleFilter());

/// Ce que l'onglet Explorer affiche : les pages déjà chargées, bout à bout.
class VehicleCatalog extends Equatable {
  const VehicleCatalog({
    required this.items,
    required this.total,
    this.page = 1,
    this.loadingMore = false,
    this.loadMoreError,
  });

  final List<Vehicle> items;

  /// Nombre total de véhicules correspondant aux critères (toutes pages).
  final int total;

  /// Dernière page chargée.
  final int page;
  final bool loadingMore;

  /// Message de l'échec du dernier chargement de page, s'il y en a un.
  final String? loadMoreError;

  bool get hasMore => items.length < total;

  VehicleCatalog copyWith({
    List<Vehicle>? items,
    int? total,
    int? page,
    bool? loadingMore,
    String? loadMoreError,
  }) =>
      VehicleCatalog(
        items: items ?? this.items,
        total: total ?? this.total,
        page: page ?? this.page,
        loadingMore: loadingMore ?? this.loadingMore,
        loadMoreError: loadMoreError,
      );

  @override
  List<Object?> get props => [items, total, page, loadingMore, loadMoreError];
}

/// Catalogue public paginé : la première page est rechargée à chaque
/// changement de critères, les suivantes arrivent au défilement.
class VehicleListController extends AsyncNotifier<VehicleCatalog> {
  @override
  Future<VehicleCatalog> build() async {
    final filter = ref.watch(vehicleFilterProvider);
    final first = (await ref
            .watch(getVehiclesUseCaseProvider)
            .call((filter: filter, page: 1)))
        .unwrap();
    return VehicleCatalog(items: first.items, total: first.total);
  }

  /// Charge la page suivante et l'ajoute à la liste.
  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (current == null || current.loadingMore || !current.hasMore) return;
    final filter = ref.read(vehicleFilterProvider);
    state = AsyncData(current.copyWith(loadingMore: true));
    final result = await ref
        .read(getVehiclesUseCaseProvider)
        .call((filter: filter, page: current.page + 1));
    // Les critères ont changé pendant l'appel : cette page n'a plus cours.
    if (ref.read(vehicleFilterProvider) != filter) return;
    final latest = state.valueOrNull ?? current;
    state = AsyncData(
      result.match(
        (failure) => latest.copyWith(
          loadingMore: false,
          loadMoreError: failure.message,
        ),
        (next) {
          final known = {for (final v in latest.items) v.id};
          return latest.copyWith(
            items: [
              ...latest.items,
              // Un véhicule publié entre deux pages peut décaler la suite.
              for (final v in next.items)
                if (!known.contains(v.id)) v,
            ],
            // Page vide : on s'arrête là, quel que soit le total annoncé.
            total: next.items.isEmpty ? latest.items.length : next.total,
            page: next.page,
            loadingMore: false,
          );
        },
      ),
    );
  }

  /// Reflète un favori sans recharger ni perdre la position de défilement.
  void setFavoriteLocally(int id, {required bool favorite}) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        items: [
          for (final v in current.items)
            v.id == id ? v.copyWith(isFavorite: favorite) : v,
        ],
        loadMoreError: current.loadMoreError,
      ),
    );
  }
}

final vehicleListProvider =
    AsyncNotifierProvider<VehicleListController, VehicleCatalog>(
  VehicleListController.new,
);

final brandsProvider = FutureProvider<List<BrandCount>>((ref) async =>
    (await ref.watch(getBrandsUseCaseProvider).call(const NoParams())).unwrap());

final vehicleDetailProvider =
    FutureProvider.autoDispose.family<Vehicle, int>((ref, id) async =>
        (await ref.watch(getVehicleUseCaseProvider).call(id)).unwrap());

final favoritesProvider = FutureProvider.autoDispose<List<Vehicle>>((ref) async =>
    (await ref.watch(getFavoritesUseCaseProvider).call(const NoParams())).unwrap());

final alertsProvider = FutureProvider.autoDispose<List<SearchAlert>>((ref) async =>
    (await ref.watch(getAlertsUseCaseProvider).call(const NoParams())).unwrap());

/// Actions du catalogue : chaque méthode renvoie un `Either` pour que
/// l'écran affiche la confirmation ou le message d'erreur.
class VehicleActions {
  VehicleActions(this._ref);

  final Ref _ref;

  Future<Either<Failure, bool>> setFavorite(int id, {required bool favorite}) async {
    final result = await _ref
        .read(setFavoriteUseCaseProvider)
        .call((id: id, favorite: favorite));
    if (result.isRight()) {
      _ref
          .read(vehicleListProvider.notifier)
          .setFavoriteLocally(id, favorite: result.getOrElse((_) => favorite));
      _ref.invalidate(vehicleDetailProvider(id));
      _ref.invalidate(favoritesProvider);
    }
    return result;
  }

  Future<Either<Failure, SearchAlert>> createAlert(SearchAlert alert) async {
    final result = await _ref.read(createAlertUseCaseProvider).call(alert);
    if (result.isRight()) _ref.invalidate(alertsProvider);
    return result;
  }

  Future<Either<Failure, Unit>> deleteAlert(int id) async {
    final result = await _ref.read(deleteAlertUseCaseProvider).call(id);
    if (result.isRight()) _ref.invalidate(alertsProvider);
    return result;
  }

  Future<Either<Failure, Cote>> cote({
    required String brand,
    required String model,
    required int year,
  }) =>
      _ref.read(getCoteUseCaseProvider).call((brand: brand, model: model, year: year));
}

final vehicleActionsProvider = Provider(VehicleActions.new);
