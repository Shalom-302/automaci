import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../../shared/widgets/ui_kit.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../domain/entities/market.dart';
import '../../domain/entities/vehicle.dart';
import '../../domain/entities/vehicle_filter.dart';
import '../controllers/vehicle_controllers.dart';
import '../widgets/vehicle_card.dart';

/// M1 — Explorer : le catalogue public, consultable sans compte.
class ExplorerScreen extends ConsumerStatefulWidget {
  const ExplorerScreen({super.key});

  @override
  ConsumerState<ExplorerScreen> createState() => _ExplorerScreenState();
}

class _ExplorerScreenState extends ConsumerState<ExplorerScreen> {
  final _search = TextEditingController();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  /// Défilement infini : la page suivante est demandée avant la fin de liste.
  void _onScroll() {
    if (_scroll.position.extentAfter < 600) {
      ref.read(vehicleListProvider.notifier).loadMore();
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  void _update(VehicleFilter Function(VehicleFilter) change) {
    final notifier = ref.read(vehicleFilterProvider.notifier);
    notifier.state = change(notifier.state);
  }

  Future<void> _toggleFavorite(Vehicle vehicle) async {
    if (!ensureSignedIn(
      context,
      ref,
      'Vos favoris sont enregistrés sur votre compte.',
    )) {
      return;
    }
    final result = await ref
        .read(vehicleActionsProvider)
        .setFavorite(vehicle.id, favorite: !vehicle.isFavorite);
    if (!mounted) return;
    result.match((f) => showMessage(context, f.message), (_) {});
  }

  Future<void> _createAlert() async {
    if (!ensureSignedIn(
      context,
      ref,
      'Une alerte vous prévient sur WhatsApp dès qu\'un véhicule correspond.',
    )) {
      return;
    }
    final filter = ref.read(vehicleFilterProvider);
    final alert = SearchAlert(
      id: 0,
      brand: filter.brand,
      model: filter.model,
      maxPrice: filter.priceMax,
      commune: filter.commune,
      inspectedOnly: filter.inspectedOnly,
    );
    final ok = await confirmAction(
      context,
      title: 'Créer une alerte',
      message: 'Vous serez prévenu sur WhatsApp à chaque arrivage : '
          '${alert.describe(Formatters.fcfa)}.',
      confirmLabel: 'Créer l\'alerte',
    );
    if (!ok || !mounted) return;
    final result = await ref.read(vehicleActionsProvider).createAlert(alert);
    if (!mounted) return;
    showMessage(
      context,
      result.match((f) => f.message, (_) => 'Alerte créée.'),
    );
  }

  void _openFilters() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _FilterSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(vehicleFilterProvider);
    final vehicles = ref.watch(vehicleListProvider);
    final brands = ref.watch(brandsProvider).valueOrNull ?? const <BrandCount>[];
    final signedIn = ref.watch(authControllerProvider).user != null;

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppConstants.appName),
        actions: [
          IconButton(
            tooltip: 'Estimer une cote',
            onPressed: () => context.push(AppRoutes.cote),
            icon: const Icon(Icons.price_check_rounded),
          ),
          if (signedIn)
            IconButton(
              tooltip: 'Alertes et favoris',
              onPressed: () => context.push(AppRoutes.alerts),
              icon: const Icon(Icons.notifications_none_rounded),
            )
          else
            TextButton(
              onPressed: () => context.push(AppRoutes.welcome),
              child: const Text('Connexion'),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _search,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (value) => _update((f) => f.copyWith(query: value)),
                    decoration: InputDecoration(
                      hintText: 'Marque, modèle, commune…',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: (filter.query?.isNotEmpty ?? false)
                          ? IconButton(
                              tooltip: 'Effacer',
                              onPressed: () {
                                _search.clear();
                                _update((f) => f.copyWith(query: null));
                              },
                              icon: const Icon(Icons.close_rounded),
                            )
                          : null,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Badge(
                  isLabelVisible: filter.activeCount > 0,
                  label: Text('${filter.activeCount}'),
                  child: IconButton.filledTonal(
                    tooltip: 'Filtres',
                    onPressed: _openFilters,
                    icon: const Icon(Icons.tune_rounded),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                FilterChip(
                  avatar: const Icon(Icons.verified_rounded, size: 16),
                  label: const Text('Inspectés'),
                  selected: filter.inspectedOnly,
                  selectedColor: AppColors.successBg,
                  onSelected: (v) => _update((f) => f.copyWith(inspectedOnly: v)),
                ),
                for (final b in brands) ...[
                  const SizedBox(width: 8),
                  FilterChip(
                    label: Text('${b.brand} (${b.count})'),
                    selected: filter.brand == b.brand,
                    onSelected: (v) =>
                        _update((f) => f.copyWith(brand: v ? b.brand : null)),
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 8, 0),
            child: Row(
              children: [
                Text(
                  vehicles.maybeWhen(
                    data: (catalog) => catalog.total > 1
                        ? '${catalog.total} véhicules'
                        : '${catalog.total} véhicule',
                    orElse: () => '',
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _createAlert,
                      icon: const Icon(Icons.add_alert_outlined, size: 18),
                      label: const Text(
                        'Créer une alerte',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
                PopupMenuButton<VehicleSort>(
                  tooltip: 'Trier',
                  icon: const Icon(Icons.sort_rounded),
                  initialValue: filter.sort,
                  onSelected: (sort) => _update((f) => f.copyWith(sort: sort)),
                  itemBuilder: (_) => [
                    for (final sort in VehicleSort.values)
                      PopupMenuItem(value: sort, child: Text(sort.label)),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: vehicles.when(
              loading: () => const LoadingSpinner(),
              error: (error, _) => ErrorView(
                error: error,
                onRetry: () => ref.invalidate(vehicleListProvider),
              ),
              data: (catalog) => RefreshIndicator(
                onRefresh: () async {
                  ref.invalidate(brandsProvider);
                  ref.invalidate(vehicleListProvider);
                  await ref.read(vehicleListProvider.future);
                },
                child: catalog.items.isEmpty
                    ? ListView(
                        children: [
                          const SizedBox(height: 40),
                          EmptyState(
                            icon: Icons.search_off_rounded,
                            title: 'Aucun véhicule ne correspond',
                            message: 'Élargissez vos critères, ou créez une '
                                'alerte pour être prévenu du prochain arrivage.',
                            actionLabel: 'Effacer les filtres',
                            onAction: () {
                              _search.clear();
                              ref.read(vehicleFilterProvider.notifier).state =
                                  const VehicleFilter();
                            },
                          ),
                        ],
                      )
                    : ListView.separated(
                        controller: _scroll,
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        // Une ligne de plus tant qu'il reste des pages.
                        itemCount:
                            catalog.items.length + (catalog.hasMore ? 1 : 0),
                        separatorBuilder: (_, __) => const SizedBox(height: 14),
                        itemBuilder: (context, index) {
                          if (index >= catalog.items.length) {
                            return _MoreFooter(catalog: catalog);
                          }
                          final vehicle = catalog.items[index];
                          return VehicleCard(
                            vehicle: vehicle,
                            onTap: () => context
                                .push(AppRoutes.vehicleDetailOf(vehicle.id)),
                            onFavorite: () => _toggleFavorite(vehicle),
                          );
                        },
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pied de liste : chargement de la page suivante, ou reprise après échec.
class _MoreFooter extends ConsumerWidget {
  const _MoreFooter({required this.catalog});

  final VehicleCatalog catalog;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final error = catalog.loadMoreError;
    if (error == null) {
      // Liste plus courte que l'écran : aucun défilement ne viendra
      // demander la suite, on la demande ici.
      if (!catalog.loadingMore) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => ref.read(vehicleListProvider.notifier).loadMore(),
        );
      }
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
      );
    }
    return Column(
      children: [
        Text(
          error,
          style: Theme.of(context).textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
        TextButton(
          onPressed: () => ref.read(vehicleListProvider.notifier).loadMore(),
          child: Text(
            'Charger la suite (${catalog.items.length} sur ${catalog.total})',
          ),
        ),
      ],
    );
  }
}

/// Feuille des filtres : marque, modèle, année, kilométrage, budget,
/// commune, carburant, boîte.
class _FilterSheet extends ConsumerStatefulWidget {
  const _FilterSheet();

  @override
  ConsumerState<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends ConsumerState<_FilterSheet> {
  static const _budgets = [5000000, 8000000, 12000000, 15000000, 20000000];
  static const _mileages = [50000, 100000, 150000, 200000];

  late final _model =
      TextEditingController(text: ref.read(vehicleFilterProvider).model ?? '');

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  /// Le modèle saisi est appliqué à la validation du champ et à la
  /// fermeture de la feuille, pas à chaque lettre.
  void _applyModel() {
    final notifier = ref.read(vehicleFilterProvider.notifier);
    notifier.state = notifier.state.copyWith(model: _model.text);
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(vehicleFilterProvider);
    final years = [
      for (var y = DateTime.now().year + 1; y >= 2000; y--) y,
    ];

    Widget yearField(String label, int? value, void Function(int?) onPick) =>
        DropdownButtonFormField<int?>(
          value: value,
          isExpanded: true,
          decoration: InputDecoration(labelText: label),
          items: [
            const DropdownMenuItem<int?>(value: null, child: Text('Indifférent')),
            for (final year in years)
              DropdownMenuItem<int?>(value: year, child: Text('$year')),
          ],
          onChanged: onPick,
        );

    final textTheme = Theme.of(context).textTheme;
    void update(VehicleFilter next) =>
        ref.read(vehicleFilterProvider.notifier).state = next;

    Widget group(String title, List<Widget> chips) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 16),
            Text(title, style: textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 4, children: chips),
          ],
        );

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(child: Text('Filtres', style: textTheme.titleLarge)),
                TextButton(
                  onPressed: () {
                    _model.clear();
                    update(VehicleFilter(query: filter.query, sort: filter.sort));
                  },
                  child: const Text('Tout effacer'),
                ),
              ],
            ),
            group('Budget maximal', [
              for (final budget in _budgets)
                ChoiceChip(
                  label: Text(Formatters.fcfaShort(budget)),
                  selected: filter.priceMax == budget,
                  onSelected: (v) =>
                      update(filter.copyWith(priceMax: v ? budget : null)),
                ),
            ]),
            group('Marque', [
              for (final brand in AppConstants.brands)
                ChoiceChip(
                  label: Text(brand),
                  selected: filter.brand == brand,
                  onSelected: (v) => update(filter.copyWith(brand: v ? brand : null)),
                ),
            ]),
            const SizedBox(height: 16),
            TextField(
              controller: _model,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _applyModel(),
              onTapOutside: (_) => _applyModel(),
              decoration: const InputDecoration(
                labelText: 'Modèle',
                hintText: 'RAV4, Corolla, Tucson…',
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: yearField(
                    'Année min.',
                    filter.yearMin,
                    (y) => update(
                      filter.copyWith(
                        yearMin: y,
                        // Bornes cohérentes : le maximum suit le minimum.
                        yearMax: (y != null &&
                                filter.yearMax != null &&
                                filter.yearMax! < y)
                            ? y
                            : filter.yearMax,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: yearField(
                    'Année max.',
                    filter.yearMax,
                    (y) => update(
                      filter.copyWith(
                        yearMax: y,
                        yearMin: (y != null &&
                                filter.yearMin != null &&
                                filter.yearMin! > y)
                            ? y
                            : filter.yearMin,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            group('Kilométrage maximal', [
              for (final km in _mileages)
                ChoiceChip(
                  label: Text('${Formatters.thousands(km)} km'),
                  selected: filter.mileageMax == km,
                  onSelected: (v) =>
                      update(filter.copyWith(mileageMax: v ? km : null)),
                ),
            ]),
            group('Commune', [
              for (final commune in AppConstants.communes)
                ChoiceChip(
                  label: Text(commune),
                  selected: filter.commune == commune,
                  onSelected: (v) =>
                      update(filter.copyWith(commune: v ? commune : null)),
                ),
            ]),
            group('Carburant', [
              for (final fuel in FuelType.values)
                ChoiceChip(
                  label: Text(fuel.label),
                  selected: filter.fuel == fuel,
                  onSelected: (v) => update(filter.copyWith(fuel: v ? fuel : null)),
                ),
            ]),
            group('Boîte de vitesses', [
              for (final t in Transmission.values)
                ChoiceChip(
                  label: Text(t.label),
                  selected: filter.transmission == t,
                  onSelected: (v) =>
                      update(filter.copyWith(transmission: v ? t : null)),
                ),
            ]),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Inspectés seulement'),
              subtitle: const Text('Véhicules passés par un garage agréé'),
              value: filter.inspectedOnly,
              onChanged: (v) => update(filter.copyWith(inspectedOnly: v)),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () {
                _applyModel();
                Navigator.of(context).pop();
              },
              child: const Text('Voir les véhicules'),
            ),
          ],
        ),
      ),
    );
  }
}
