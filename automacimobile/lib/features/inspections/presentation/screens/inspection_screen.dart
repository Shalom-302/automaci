import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/files.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../../shared/widgets/ui_kit.dart';
import '../../../vehicles/domain/entities/vehicle.dart' show SectionScore;
import '../../../vehicles/presentation/screens/vehicle_detail_screen.dart'
    show SectionScoreBar;
import '../../domain/entities/grid_rules.dart';
import '../../domain/entities/inspection.dart';
import '../controllers/inspection_controllers.dart';

Tone inspectionTone(InspectionStatus status) => switch (status) {
      InspectionStatus.certifiee => Tone.success,
      InspectionStatus.annulee => Tone.neutral,
      InspectionStatus.commandee => Tone.pending,
      _ => Tone.info,
    };

/// M4 — Suivi d'inspection : frise « suivi de colis », score et rubriques
/// une fois certifiée, ouverture du rapport.
class InspectionScreen extends ConsumerWidget {
  const InspectionScreen({super.key, required this.inspectionId});

  final int inspectionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inspection = ref.watch(inspectionDetailProvider(inspectionId));
    return Scaffold(
      appBar: AppBar(title: const Text('Suivi d\'inspection')),
      body: inspection.when(
        loading: () => const LoadingSpinner(),
        error: (error, _) => ErrorView(
          error: error,
          onRetry: () => ref.invalidate(inspectionDetailProvider(inspectionId)),
        ),
        data: (i) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(inspectionDetailProvider(inspectionId));
            await ref.read(inspectionDetailProvider(inspectionId).future);
          },
          child: _Body(inspection: i),
        ),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.inspection});

  final Inspection inspection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final i = inspection;
    final score = i.score;
    final template = ref.watch(gridTemplateProvider).valueOrNull ?? const [];
    // Notes par rubrique : celles du serveur, sinon recalculées sur la grille.
    final sections = i.sections.isNotEmpty
        ? i.sections
        : i.isCertified && i.grid.isNotEmpty
            ? GridRules.sectionScores(template, i.grid)
            : const <SectionScore>[];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(i.vehicleTitle, style: textTheme.titleMedium)),
                  StatusPill(i.status.label, tone: inspectionTone(i.status)),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Automa Check · forfait ${Formatters.fcfa(i.price)}'
                '${i.garageName == null ? '' : ' · ${i.garageName}'}',
                style: textTheme.bodySmall,
              ),
              if (i.timeline.isNotEmpty) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: GridRules.progress(i.timeline),
                    minHeight: 6,
                    backgroundColor: AppColors.infoBg,
                    color: AppColors.emerald,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (i.status == InspectionStatus.commandee) ...[
          const SizedBox(height: 12),
          const InfoBanner(
            'Réglez le forfait auprès de l\'équipe AutomaCI (Wave, Orange Money '
            'ou espèces). L\'inspection démarre dès que le paiement est confirmé.',
            tone: Tone.pending,
          ),
        ],
        if (i.timeline.isNotEmpty) ...[
          const SectionTitle('Suivi en direct'),
          SectionCard(child: InspectionTimeline(steps: i.timeline)),
        ],
        if (i.isCertified && score != null) ...[
          const SectionTitle('Résultat certifié'),
          SectionCard(
            color: AppColors.successBg,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '$score',
                      style: AppTheme.display(
                        size: 40,
                        weight: FontWeight.w700,
                        color: AppColors.emerald,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 7, left: 2),
                      child: Text('/100', style: textTheme.titleMedium),
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(GridRules.scoreLabel(score)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    StatusPill(
                      i.vinVerified
                          ? 'N° de châssis vérifié'
                          : 'N° de châssis non vérifié',
                      tone: i.vinVerified ? Tone.success : Tone.pending,
                    ),
                    StatusPill(
                      i.customsVerified ? 'Douane vérifiée' : 'Douane non vérifiée',
                      tone: i.customsVerified ? Tone.success : Tone.pending,
                    ),
                    if (i.realMileageKm != null)
                      StatusPill(
                        '${Formatters.thousands(i.realMileageKm!)} km relevés',
                        tone: Tone.info,
                      ),
                  ],
                ),
                if (i.summary != null) ...[
                  const SizedBox(height: 12),
                  Text('Avis du garage', style: textTheme.titleSmall),
                  const SizedBox(height: 4),
                  Text(i.summary!),
                ],
                if (i.obdCodes.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text('Codes OBD : ${i.obdCodes.join(', ')}', style: textTheme.bodySmall),
                ],
                if (sections.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  for (final s in sections)
                    SectionScoreBar(label: s.label, score: s.score),
                ],
              ],
            ),
          ),
        ],
        if (i.reportAvailable && !i.reportReadableByBuyer) ...[
          const SectionTitle('Rapport'),
          const InfoBanner(
            'Le rapport est déposé. Il s\'ouvrira ici dès que le garage aura '
            'signé l\'inspection.',
            icon: Icons.hourglass_top_rounded,
          ),
        ],
        if (i.reportReadableByBuyer) ...[
          const SectionTitle('Rapport'),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Empreinte SHA-256', style: textTheme.bodySmall),
                SelectableText(
                  i.reportSha256 ?? '—',
                  style: textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => openPrivateFile(
                    context,
                    () => ref.read(inspectionActionsProvider).downloadReport(i.id),
                  ),
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: const Text('Ouvrir le rapport PDF'),
                ),
              ],
            ),
          ),
        ],
        if (i.canCancelByBuyer) ...[
          const SizedBox(height: 20),
          OutlinedButton(
            onPressed: () async {
              final ok = await confirmAction(
                context,
                title: 'Annuler l\'inspection',
                message: 'La commande sera annulée. Vous pourrez en passer une '
                    'nouvelle à tout moment.',
                confirmLabel: 'Annuler la commande',
              );
              if (!ok || !context.mounted) return;
              final result = await ref.read(inspectionActionsProvider).cancel(i.id);
              if (!context.mounted) return;
              showMessage(
                context,
                result.match((f) => f.message, (_) => 'Inspection annulée.'),
              );
            },
            child: const Text('Annuler la commande'),
          ),
        ],
      ],
    );
  }
}

/// Frise verticale type suivi de colis, construite depuis `timeline`.
class InspectionTimeline extends StatelessWidget {
  const InspectionTimeline({super.key, required this.steps});

  final List<TimelineStep> steps;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final current = GridRules.currentStep(steps);
    return Column(
      children: [
        for (var index = 0; index < steps.length; index++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 28,
                  child: Column(
                    children: [
                      Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: steps[index].done
                              ? AppColors.emerald
                              : index == current
                                  ? AppColors.accent
                                  : AppColors.border,
                        ),
                        child: Icon(
                          steps[index].done
                              ? Icons.check_rounded
                              : index == current
                                  ? Icons.more_horiz_rounded
                                  : Icons.circle,
                          size: steps[index].done || index == current ? 14 : 6,
                          color: Colors.white,
                        ),
                      ),
                      if (index < steps.length - 1)
                        Expanded(
                          child: Container(
                            width: 2,
                            color: steps[index].done
                                ? AppColors.emerald
                                : AppColors.border,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          steps[index].label,
                          style: textTheme.bodyMedium?.copyWith(
                            fontWeight: index == current || steps[index].done
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: steps[index].done || index == current
                                ? AppColors.ink
                                : AppColors.textSecondary,
                          ),
                        ),
                        Text(
                          steps[index].at != null
                              ? Formatters.dateTime(steps[index].at!)
                              : index == current
                                  ? 'En cours'
                                  : 'À venir',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
