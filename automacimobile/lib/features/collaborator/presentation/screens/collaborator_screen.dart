import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/phone.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../../shared/widgets/ui_kit.dart';
import '../../../sales/presentation/controllers/sale_controllers.dart';
import '../../../test_drives/domain/entities/test_drive.dart';
import '../../../test_drives/presentation/controllers/test_drive_controllers.dart';
import '../../../vehicles/domain/entities/vehicle.dart';
import '../../../vehicles/presentation/widgets/vehicle_card.dart';
import '../controllers/collaborator_controllers.dart';

/// M8 — Espace collaborateur : chiffres, véhicules par statut, essais à
/// confirmer, ventes à conclure, commissions.
class CollaboratorScreen extends ConsumerStatefulWidget {
  const CollaboratorScreen({super.key});

  @override
  ConsumerState<CollaboratorScreen> createState() => _CollaboratorScreenState();
}

class _CollaboratorScreenState extends ConsumerState<CollaboratorScreen> {
  VehicleStatus? _status;

  @override
  void initState() {
    super.initState();
    // Une saisie restée « à envoyer » après une coupure part dès l'ouverture.
    WidgetsBinding.instance.addPostFrameCallback((_) => _resendDraft());
  }

  Future<void> _resendDraft() async {
    if (!mounted) return;
    final sent = await ref.read(collaboratorActionsProvider).resendPendingDraft();
    if (sent == null || !mounted) return;
    showMessage(
      context,
      '${sent.title} : votre saisie hors connexion a été envoyée. '
      'Ajoutez maintenant les photos et les pièces.',
    );
  }

  Future<void> _refresh() async {
    ref.invalidate(collaboratorDashboardProvider);
    ref.invalidate(myVehiclesProvider);
    ref.invalidate(receivedTestDrivesProvider);
    ref.invalidate(collaboratorSalesProvider);
    await ref.read(collaboratorDashboardProvider.future);
  }

  Future<void> _setTestDrive(TestDrive t, TestDriveStatus status) async {
    final actions = ref.read(testDriveActionsProvider);
    final result = status == TestDriveStatus.annule
        ? await actions.cancel(t.id, reason: 'Annulé par le collaborateur')
        : await actions.updateStatus(t.id, status);
    if (!mounted) return;
    ref.invalidate(collaboratorDashboardProvider);
    showMessage(
      context,
      result.match((f) => f.message, (updated) => 'Essai : ${updated.status.label.toLowerCase()}.'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final dashboard = ref.watch(collaboratorDashboardProvider);
    final vehicles = ref.watch(myVehiclesProvider);
    final testDrives = ref.watch(receivedTestDrivesProvider);
    final sales = ref.watch(collaboratorSalesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Espace collaborateur')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(AppRoutes.collaboratorVehicleNew),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Ajouter un véhicule'),
      ),
      body: dashboard.when(
        loading: () => const LoadingSpinner(),
        error: (error, _) => ErrorView(error: error, onRetry: _refresh),
        data: (d) => RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              Row(
                children: [
                  Expanded(
                    child: _Figure(
                      value: '${d.count(VehicleStatus.publie)}',
                      label: 'Publiés',
                      icon: Icons.directions_car_outlined,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Figure(
                      value: '${d.testDrivesPending}',
                      label: 'Essais à confirmer',
                      icon: Icons.event_outlined,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Figure(
                      value: '${d.salesOpen}',
                      label: 'Ventes ouvertes',
                      icon: Icons.description_outlined,
                    ),
                  ),
                ],
              ),
              const SectionTitle('Commissions'),
              SectionCard(
                child: Column(
                  children: [
                    _Commission('Estimées', d.commissionEstimee, Tone.pending),
                    _Commission('Validées', d.commissionValidee, Tone.info),
                    _Commission('Payées', d.commissionPayee, Tone.success),
                  ],
                ),
              ),
              const SectionTitle('Essais demandés'),
              testDrives.when(
                loading: () => const LoadingSpinner(),
                error: (error, _) => ErrorView(
                  error: error,
                  onRetry: () => ref.invalidate(receivedTestDrivesProvider),
                ),
                data: (list) {
                  final active = list.where((t) => t.status.isActive).toList();
                  if (active.isEmpty) {
                    return SectionCard(
                      child: Text(
                        'Aucun essai en attente sur vos véhicules.',
                        style: textTheme.bodySmall,
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (final t in active)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: SectionCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        t.vehicleTitle,
                                        style: textTheme.titleSmall,
                                      ),
                                    ),
                                    StatusPill(
                                      t.status.label,
                                      tone: t.status == TestDriveStatus.confirme
                                          ? Tone.success
                                          : Tone.pending,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${t.kind.label} · ${Formatters.dateTime(t.scheduledAt)}',
                                  style: textTheme.bodySmall,
                                ),
                                if (t.buyerName != null)
                                  Text(
                                    '${t.buyerName} · ${formatPhone(t.buyerPhone)}',
                                    style: textTheme.bodySmall,
                                  ),
                                if (t.note != null)
                                  Text('« ${t.note} »', style: textTheme.bodySmall),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    if (t.status == TestDriveStatus.demande)
                                      FilledButton.tonal(
                                        onPressed: () => _setTestDrive(
                                          t,
                                          TestDriveStatus.confirme,
                                        ),
                                        child: const Text('Confirmer'),
                                      ),
                                    if (t.status == TestDriveStatus.confirme)
                                      FilledButton.tonal(
                                        onPressed: () => _setTestDrive(
                                          t,
                                          TestDriveStatus.effectue,
                                        ),
                                        child: const Text('Marquer effectué'),
                                      ),
                                    TextButton(
                                      onPressed: () =>
                                          _setTestDrive(t, TestDriveStatus.annule),
                                      child: const Text('Annuler'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SectionTitle('Ventes'),
              sales.when(
                loading: () => const LoadingSpinner(),
                error: (error, _) => ErrorView(
                  error: error,
                  onRetry: () => ref.invalidate(collaboratorSalesProvider),
                ),
                data: (list) => list.isEmpty
                    ? SectionCard(
                        child: Text(
                          'Aucun dossier de cession pour le moment.',
                          style: textTheme.bodySmall,
                        ),
                      )
                    : Column(
                        children: [
                          for (final s in list)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(AppRadius.lg),
                                onTap: () =>
                                    context.push(AppRoutes.saleDetailOf(s.id)),
                                child: SectionCard(
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              s.vehicleTitle,
                                              style: textTheme.titleSmall,
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              '${Formatters.fcfa(s.agreedPrice)} · '
                                              'commission '
                                              '${Formatters.fcfa(s.commissionAmount)} '
                                              '(${s.commissionStatus.label.toLowerCase()})',
                                              style: textTheme.bodySmall,
                                            ),
                                          ],
                                        ),
                                      ),
                                      StatusPill(
                                        s.isOpen ? 'À conclure' : s.status.label,
                                        tone: s.isOpen ? Tone.pending : Tone.neutral,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
              ),
              const SectionTitle('Mes véhicules'),
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    ChoiceChip(
                      label: Text('Tous (${d.totalVehicles})'),
                      selected: _status == null,
                      onSelected: (_) => setState(() => _status = null),
                    ),
                    for (final status in VehicleStatus.values)
                      if (d.count(status) > 0) ...[
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: Text('${status.label} (${d.count(status)})'),
                          selected: _status == status,
                          onSelected: (v) =>
                              setState(() => _status = v ? status : null),
                        ),
                      ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              vehicles.when(
                loading: () => const LoadingSpinner(),
                error: (error, _) => ErrorView(
                  error: error,
                  onRetry: () => ref.invalidate(myVehiclesProvider),
                ),
                data: (list) {
                  final shown = [
                    for (final v in list)
                      if (_status == null || v.status == _status) v,
                  ];
                  if (shown.isEmpty) {
                    return EmptyState(
                      icon: Icons.directions_car_outlined,
                      title: 'Aucun véhicule',
                      message: 'Ajoutez votre premier véhicule : '
                          'caractéristiques, photos, puis pièces du dossier.',
                      actionLabel: 'Ajouter un véhicule',
                      onAction: () =>
                          context.push(AppRoutes.collaboratorVehicleNew),
                    );
                  }
                  return Column(
                    children: [
                      for (final v in shown)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: VehicleCard(
                            vehicle: v,
                            showStatus: true,
                            onTap: () => context.push(
                              AppRoutes.collaboratorVehicleEditOf(v.id),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.value, required this.label, required this.icon});

  final String value;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.accent, size: 20),
          const SizedBox(height: 8),
          Text(value, style: AppTheme.display(size: 22, weight: FontWeight.w700)),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _Commission extends StatelessWidget {
  const _Commission(this.label, this.amount, this.tone);

  final String label;
  final int amount;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          StatusPill(label, tone: tone),
          const Spacer(),
          Text(
            Formatters.fcfa(amount),
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
