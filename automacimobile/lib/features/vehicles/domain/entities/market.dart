import 'package:equatable/equatable.dart';

import 'vehicle.dart';

/// Marque et nombre de véhicules publiés (`GET /vehicles/brands`).
class BrandCount extends Equatable {
  const BrandCount({required this.brand, required this.count});

  final String brand;
  final int count;

  @override
  List<Object?> get props => [brand, count];
}

/// Cote : fourchette de prix observée. Moins de 3 points → pas d'estimation.
class Cote extends Equatable {
  const Cote({required this.count, this.low, this.median, this.high});

  /// Calcule la cote à partir d'une liste de prix (mode démonstration,
  /// même règle que le serveur).
  factory Cote.fromPrices(List<int> prices) {
    if (prices.length < minPoints) return Cote(count: prices.length);
    final sorted = [...prices]..sort();
    final mid = sorted.length ~/ 2;
    final median = sorted.length.isOdd
        ? sorted[mid]
        : ((sorted[mid - 1] + sorted[mid]) / 2).round();
    return Cote(
      count: sorted.length,
      low: sorted.first,
      median: median,
      high: sorted.last,
    );
  }

  static const int minPoints = 3;

  final int count;
  final int? low;
  final int? median;
  final int? high;

  bool get hasEstimate => low != null && median != null && high != null;

  @override
  List<Object?> get props => [count, low, median, high];
}

/// Alerte d'arrivage : prévenu par WhatsApp quand un véhicule correspond.
class SearchAlert extends Equatable {
  const SearchAlert({
    required this.id,
    this.brand,
    this.model,
    this.maxPrice,
    this.commune,
    this.inspectedOnly = false,
    this.isActive = true,
  });

  final int id;
  final String? brand;
  final String? model;
  final int? maxPrice;
  final String? commune;
  final bool inspectedOnly;
  final bool isActive;

  /// Résumé lisible : « Toyota RAV4 · inspectés seulement ».
  String describe(String Function(int) formatPrice) {
    final parts = <String>[
      [brand, model].whereType<String>().join(' '),
      if (commune != null) commune!,
      if (maxPrice != null) 'jusqu\'à ${formatPrice(maxPrice!)}',
      if (inspectedOnly) 'inspectés seulement',
    ].where((p) => p.trim().isNotEmpty).toList();
    return parts.isEmpty ? 'Tous les véhicules' : parts.join(' · ');
  }

  bool matches(Vehicle v) {
    bool same(String? a, String b) =>
        a == null || a.toLowerCase() == b.toLowerCase();
    return same(brand, v.brand) &&
        same(model, v.model) &&
        same(commune, v.commune) &&
        (maxPrice == null || v.price <= maxPrice!) &&
        (!inspectedOnly || v.isInspected);
  }

  @override
  List<Object?> get props =>
      [id, brand, model, maxPrice, commune, inspectedOnly, isActive];
}
