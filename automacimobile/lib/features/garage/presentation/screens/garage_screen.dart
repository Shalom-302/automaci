import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../../shared/widgets/ui_kit.dart';
import '../../../inspections/domain/entities/inspection.dart';
import '../../../inspections/presentation/screens/inspection_screen.dart'
    show inspectionTone;
import '../controllers/garage_controllers.dart';

/// M11 — Espace garage : les missions d'inspection, par statut.
class GarageScreen extends ConsumerWidget {
  const GarageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final garage = ref.watch(myGarageProvider).valueOrNull;
    final missions = ref.watch(missionsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(garage?.name ?? 'Espace garage')),
      body: missions.when(
        loading: () => const LoadingSpinner(),
        error: (error, _) => ErrorView(
          error: error,
          onRetry: () => ref.invalidate(missionsProvider),
        ),
        data: (list) {
          final groups = <(String, List<Inspection>)>[
            (
              'À démarrer',
              [for (final m in list) if (m.status == InspectionStatus.assignee) m],
            ),
            ('En cours', [for (final m in list) if (m.gridEditable) m]),
            ('Certifiées', [for (final m in list) if (m.isCertified) m]),
          ];
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(myGarageProvider);
              ref.invalidate(missionsProvider);
              await ref.read(missionsProvider.future);
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                if (garage != null)
                  SectionCard(
                    child: Row(
                      children: [
                        const Icon(Icons.garage_outlined, color: AppColors.accent),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '${garage.commune}'
                            '${garage.address == null ? '' : ' · ${garage.address}'}',
                            style: textTheme.bodySmall,
                          ),
                        ),
                        StatusPill(
                          garage.isActive ? 'Agréé' : 'Suspendu',
                          tone: garage.isActive ? Tone.success : Tone.danger,
                        ),
                      ],
                    ),
                  ),
                if (list.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 40),
                    child: EmptyState(
                      icon: Icons.fact_check_outlined,
                      title: 'Aucune mission',
                      message: 'Les inspections Automa Check qui vous sont '
                          'affectées apparaîtront ici.',
                    ),
                  ),
                for (final (title, items) in groups)
                  if (items.isNotEmpty) ...[
                    SectionTitle('$title (${items.length})'),
                    for (final m in items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(AppRadius.lg),
                          onTap: () => context.push(AppRoutes.garageMissionOf(m.id)),
                          child: SectionCard(
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(m.vehicleTitle, style: textTheme.titleSmall),
                                      const SizedBox(height: 4),
                                      Text(
                                        [
                                          if (m.vehicle?.commune.isNotEmpty ?? false)
                                            m.vehicle!.commune,
                                          if (m.score != null) 'score ${m.score}/100',
                                          if (m.assignedAt != null)
                                            'affectée le ${Formatters.date(m.assignedAt!)}',
                                        ].join(' · '),
                                        style: textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                StatusPill(m.status.label, tone: inspectionTone(m.status)),
                                const Icon(Icons.chevron_right_rounded),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
              ],
            ),
          );
        },
      ),
    );
  }
}
