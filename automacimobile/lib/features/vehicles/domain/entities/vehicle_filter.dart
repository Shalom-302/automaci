import 'package:equatable/equatable.dart';

import 'vehicle.dart';

enum VehicleSort {
  recent('recent', 'Plus récents'),
  priceAsc('price_asc', 'Prix croissant'),
  priceDesc('price_desc', 'Prix décroissant');

  const VehicleSort(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

/// Une page du catalogue : `{items, total, page, size}` du contrat.
class VehiclePage extends Equatable {
  const VehiclePage({
    required this.items,
    required this.total,
    this.page = 1,
    this.size = VehicleFilter.pageSize,
  });

  final List<Vehicle> items;

  /// Nombre total de véhicules correspondant aux critères, toutes pages.
  final int total;
  final int page;
  final int size;

  @override
  List<Object?> get props => [items, total, page, size];
}

/// Critères de recherche du catalogue (`GET /vehicles`).
class VehicleFilter extends Equatable {
  const VehicleFilter({
    this.brand,
    this.model,
    this.yearMin,
    this.yearMax,
    this.mileageMax,
    this.fuel,
    this.transmission,
    this.priceMax,
    this.commune,
    this.inspectedOnly = false,
    this.query,
    this.sort = VehicleSort.recent,
  });

  final String? brand;

  /// Modèle recherché : le serveur cherche « contient », sans tenir compte
  /// de la casse.
  final String? model;
  final int? yearMin;
  final int? yearMax;

  /// Kilométrage maximal.
  final int? mileageMax;
  final FuelType? fuel;
  final Transmission? transmission;

  /// Budget maximal, en FCFA.
  final int? priceMax;
  final String? commune;
  final bool inspectedOnly;
  final String? query;
  final VehicleSort sort;

  /// Nombre de critères actifs (hors tri et recherche libre).
  int get activeCount =>
      [
        brand, model, yearMin, yearMax, mileageMax, fuel, transmission,
        priceMax, commune,
      ].where((c) => c != null).length +
      (inspectedOnly ? 1 : 0);

  /// Taille d'une page du catalogue (défilement infini).
  static const int pageSize = 20;

  Map<String, dynamic> toQueryParameters({int page = 1, int size = pageSize}) => {
        if (brand != null) 'brand': brand,
        if (model != null) 'model': model,
        if (yearMin != null) 'year_min': yearMin,
        if (yearMax != null) 'year_max': yearMax,
        if (mileageMax != null) 'mileage_max': mileageMax,
        if (fuel != null) 'fuel': fuel!.apiValue,
        if (transmission != null) 'transmission': transmission!.apiValue,
        if (priceMax != null) 'price_max': priceMax,
        if (commune != null) 'commune': commune,
        if (inspectedOnly) 'inspected_only': true,
        if (query != null && query!.trim().isNotEmpty) 'q': query!.trim(),
        'sort': sort.apiValue,
        'page': page,
        'size': size,
      };

  /// Même règle que le serveur, pour le mode démonstration.
  bool matches(Vehicle v) {
    bool same(String? a, String b) =>
        a == null || a.toLowerCase() == b.toLowerCase();
    if (!same(brand, v.brand)) return false;
    if (model != null && !v.model.toLowerCase().contains(model!.toLowerCase())) {
      return false;
    }
    if (yearMin != null && v.year < yearMin!) return false;
    if (yearMax != null && v.year > yearMax!) return false;
    if (mileageMax != null && v.mileageKm > mileageMax!) return false;
    if (fuel != null && v.fuel != fuel) return false;
    if (transmission != null && v.transmission != transmission) return false;
    if (priceMax != null && v.price > priceMax!) return false;
    if (!same(commune, v.commune)) return false;
    if (inspectedOnly && !v.isInspected) return false;
    final q = query?.trim().toLowerCase() ?? '';
    if (q.isNotEmpty && !'${v.title} ${v.commune}'.toLowerCase().contains(q)) {
      return false;
    }
    return true;
  }

  /// Tri du catalogue : les « Top Parc » d'abord à tri égal.
  int compare(Vehicle a, Vehicle b) {
    final int bySort;
    switch (sort) {
      case VehicleSort.priceAsc:
        bySort = a.price.compareTo(b.price);
      case VehicleSort.priceDesc:
        bySort = b.price.compareTo(a.price);
      case VehicleSort.recent:
        bySort = 0;
    }
    if (bySort != 0) return bySort;
    if (a.isFeatured != b.isFeatured) return a.isFeatured ? -1 : 1;
    return a.id.compareTo(b.id);
  }

  static const _unset = Object();

  static String? _blankToNull(String? v) =>
      (v == null || v.trim().isEmpty) ? null : v.trim();

  VehicleFilter copyWith({
    Object? brand = _unset,
    Object? model = _unset,
    Object? yearMin = _unset,
    Object? yearMax = _unset,
    Object? mileageMax = _unset,
    Object? fuel = _unset,
    Object? transmission = _unset,
    Object? priceMax = _unset,
    Object? commune = _unset,
    bool? inspectedOnly,
    Object? query = _unset,
    VehicleSort? sort,
  }) {
    return VehicleFilter(
      brand: brand == _unset ? this.brand : brand as String?,
      model: model == _unset ? this.model : _blankToNull(model as String?),
      yearMin: yearMin == _unset ? this.yearMin : yearMin as int?,
      yearMax: yearMax == _unset ? this.yearMax : yearMax as int?,
      mileageMax: mileageMax == _unset ? this.mileageMax : mileageMax as int?,
      fuel: fuel == _unset ? this.fuel : fuel as FuelType?,
      transmission: transmission == _unset
          ? this.transmission
          : transmission as Transmission?,
      priceMax: priceMax == _unset ? this.priceMax : priceMax as int?,
      commune: commune == _unset ? this.commune : commune as String?,
      inspectedOnly: inspectedOnly ?? this.inspectedOnly,
      query: query == _unset ? this.query : query as String?,
      sort: sort ?? this.sort,
    );
  }

  @override
  List<Object?> get props =>
      [
        brand, model, yearMin, yearMax, mileageMax, fuel, transmission,
        priceMax, commune, inspectedOnly, query, sort,
      ];
}
