import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../../shared/widgets/ui_kit.dart';
import '../controllers/vehicle_controllers.dart';
import '../widgets/vehicle_card.dart';

/// M13 — Alertes d'arrivage et favoris.
class AlertsScreen extends ConsumerWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alerts = ref.watch(alertsProvider);
    final favorites = ref.watch(favoritesProvider);
    final actions = ref.read(vehicleActionsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Alertes et favoris')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(alertsProvider);
          ref.invalidate(favoritesProvider);
          await ref.read(alertsProvider.future);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
          children: [
            const SectionTitle('Mes alertes'),
            alerts.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(24),
                child: LoadingSpinner(),
              ),
              error: (error, _) => ErrorView(
                error: error,
                onRetry: () => ref.invalidate(alertsProvider),
              ),
              data: (list) => list.isEmpty
                  ? const EmptyState(
                      icon: Icons.notifications_none_rounded,
                      title: 'Aucune alerte',
                      message: 'Depuis Explorer, réglez vos filtres puis touchez '
                          '« Créer une alerte » : vous serez prévenu sur WhatsApp.',
                    )
                  : Column(
                      children: [
                        for (final alert in list)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: SectionCard(
                              padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.notifications_active_outlined,
                                    color: AppColors.accent,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(alert.describe(Formatters.fcfa)),
                                  ),
                                  IconButton(
                                    tooltip: 'Supprimer l\'alerte',
                                    onPressed: () async {
                                      final result =
                                          await actions.deleteAlert(alert.id);
                                      if (!context.mounted) return;
                                      showMessage(
                                        context,
                                        result.match(
                                          (f) => f.message,
                                          (_) => 'Alerte supprimée.',
                                        ),
                                      );
                                    },
                                    icon: const Icon(Icons.delete_outline_rounded),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
            const SectionTitle('Mes favoris'),
            favorites.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(24),
                child: LoadingSpinner(),
              ),
              error: (error, _) => ErrorView(
                error: error,
                onRetry: () => ref.invalidate(favoritesProvider),
              ),
              data: (list) => list.isEmpty
                  ? const EmptyState(
                      icon: Icons.favorite_border_rounded,
                      title: 'Aucun favori',
                      message: 'Touchez le cœur d\'un véhicule pour le retrouver ici.',
                    )
                  : Column(
                      children: [
                        for (final vehicle in list)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: VehicleCard(
                              vehicle: vehicle,
                              onTap: () => context
                                  .push(AppRoutes.vehicleDetailOf(vehicle.id)),
                              onFavorite: () async {
                                final result = await actions.setFavorite(
                                  vehicle.id,
                                  favorite: false,
                                );
                                if (!context.mounted) return;
                                result.match(
                                  (f) => showMessage(context, f.message),
                                  (_) {},
                                );
                              },
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
