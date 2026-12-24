import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/app_routes.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../../shared/widgets/ui_kit.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../inspections/presentation/controllers/inspection_controllers.dart';
import '../../../inspections/presentation/screens/inspection_screen.dart'
    show inspectionTone;
import '../../../sales/domain/entities/sale.dart';
import '../../../sales/presentation/controllers/sale_controllers.dart';
import '../../../test_drives/domain/entities/test_drive.dart';
import '../../../test_drives/presentation/controllers/test_drive_controllers.dart';

Tone testDriveTone(TestDriveStatus status) => switch (status) {
      TestDriveStatus.confirme || TestDriveStatus.effectue => Tone.success,
      TestDriveStatus.demande => Tone.pending,
      TestDriveStatus.annule => Tone.neutral,
    };

Tone saleTone(SaleStatus status) => switch (status) {
      SaleStatus.conclue => Tone.success,
      SaleStatus.ouverte => Tone.pending,
      SaleStatus.annulee => Tone.neutral,
    };

/// M5 — Mes démarches : essais, inspections et dossiers de cession de
/// l'acheteur connecté.
class ActivityScreen extends ConsumerWidget {
  const ActivityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(authControllerProvider).user != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Mes démarches')),
      body: signedIn
          ? const _Activity()
          : Center(
              child: EmptyState(
                icon: Icons.assignment_outlined,
                title: 'Vos démarches, au même endroit',
                message: 'Essais, inspections Automa Check et dossiers de '
                    'cession apparaissent ici une fois connecté.',
                actionLabel: 'Se connecter',
                onAction: () => context.push(AppRoutes.welcome),
              ),
            ),
    );
  }
}

class _Activity extends ConsumerWidget {
  const _Activity();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final testDrives = ref.watch(myTestDrivesProvider);
    final inspections = ref.watch(myInspectionsProvider);
    final sales = ref.watch(mySalesProvider);

    Widget section<T>(
      AsyncValue<List<T>> value, {
      required VoidCallback onRetry,
      required String emptyText,
      required Widget Function(T) builder,
    }) =>
        value.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(20),
            child: LoadingSpinner(),
          ),
          error: (error, _) => ErrorView(error: error, onRetry: onRetry),
          data: (list) => list.isEmpty
              ? SectionCard(child: Text(emptyText, style: textTheme.bodySmall))
              : Column(
                  children: [
                    for (final item in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: builder(item),
                      ),
                  ],
                ),
        );

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(myTestDrivesProvider);
        ref.invalidate(myInspectionsProvider);
        ref.invalidate(mySalesProvider);
        await ref.read(myTestDrivesProvider.future);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
        children: [
          const SectionTitle('Essais et visites vidéo'),
          section<TestDrive>(
            testDrives,
            onRetry: () => ref.invalidate(myTestDrivesProvider),
            emptyText: 'Aucun essai demandé. Depuis une fiche véhicule, touchez '
                '« Essai ou visite vidéo ».',
            builder: (t) => SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(t.vehicleTitle, style: textTheme.titleSmall),
                      ),
                      StatusPill(t.status.label, tone: testDriveTone(t.status)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${t.kind.label} · ${Formatters.dateTime(t.scheduledAt)}',
                    style: textTheme.bodySmall,
                  ),
                  if (t.canCancel)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () async {
                          final ok = await confirmAction(
                            context,
                            title: 'Annuler l\'essai',
                            message: 'Le collaborateur sera prévenu de '
                                'l\'annulation.',
                            confirmLabel: 'Annuler l\'essai',
                          );
                          if (!ok || !context.mounted) return;
                          final result = await ref
                              .read(testDriveActionsProvider)
                              .cancel(t.id);
                          if (!context.mounted) return;
                          showMessage(
                            context,
                            result.match((f) => f.message, (_) => 'Essai annulé.'),
                          );
                        },
                        child: const Text('Annuler'),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SectionTitle('Inspections Automa Check'),
          section(
            inspections,
            onRetry: () => ref.invalidate(myInspectionsProvider),
            emptyText: 'Aucune inspection commandée. Un garage agréé peut '
                'contrôler le véhicule qui vous intéresse sur 120 points.',
            builder: (i) => InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => context.push(AppRoutes.inspectionDetailOf(i.id)),
              child: SectionCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(i.vehicleTitle, style: textTheme.titleSmall),
                          const SizedBox(height: 4),
                          Text(
                            i.score != null
                                ? 'Score ${i.score}/100'
                                    '${i.garageName == null ? '' : ' · ${i.garageName}'}'
                                : i.garageName ?? 'Garage à désigner',
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    StatusPill(i.status.label, tone: inspectionTone(i.status)),
                    const Icon(Icons.chevron_right_rounded),
                  ],
                ),
              ),
            ),
          ),
          const SectionTitle('Dossiers de cession'),
          section<Sale>(
            sales,
            onRetry: () => ref.invalidate(mySalesProvider),
            emptyText: 'Aucun dossier ouvert. Le dossier de cession fixe le '
                'prix convenu et le mode de paiement, sans que le prix passe '
                'par AutomaCI.',
            builder: (s) => InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => context.push(AppRoutes.saleDetailOf(s.id)),
              child: SectionCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.vehicleTitle, style: textTheme.titleSmall),
                          const SizedBox(height: 4),
                          Text(
                            '${Formatters.fcfa(s.agreedPrice)} · '
                            '${s.paymentMethod.label}',
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    StatusPill(s.status.label, tone: saleTone(s.status)),
                    const Icon(Icons.chevron_right_rounded),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
