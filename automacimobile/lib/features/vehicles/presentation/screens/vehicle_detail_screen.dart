import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../../shared/widgets/ui_kit.dart';
import '../../../../shared/widgets/vehicle_photo.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../inspections/domain/entities/grid_rules.dart';
import '../../../inspections/presentation/controllers/inspection_controllers.dart';
import '../../../test_drives/presentation/widgets/request_test_drive_sheet.dart';
import '../../domain/entities/vehicle.dart';
import '../controllers/vehicle_controllers.dart';

/// M2 — Fiche véhicule : consultable sans compte, actions réservées aux
/// utilisateurs connectés.
class VehicleDetailScreen extends ConsumerWidget {
  const VehicleDetailScreen({super.key, required this.vehicleId});

  final int vehicleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vehicle = ref.watch(vehicleDetailProvider(vehicleId));
    return Scaffold(
      appBar: AppBar(
        title: Text(vehicle.valueOrNull?.title ?? 'Véhicule'),
        actions: [
          if (vehicle.valueOrNull case final v?)
            IconButton(
              tooltip: v.isFavorite ? 'Retirer des favoris' : 'Ajouter aux favoris',
              onPressed: () async {
                if (!ensureSignedIn(
                  context,
                  ref,
                  'Vos favoris sont enregistrés sur votre compte.',
                )) {
                  return;
                }
                final result = await ref
                    .read(vehicleActionsProvider)
                    .setFavorite(v.id, favorite: !v.isFavorite);
                if (!context.mounted) return;
                result.match((f) => showMessage(context, f.message), (_) {});
              },
              icon: Icon(
                v.isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                color: v.isFavorite ? AppColors.accent : null,
              ),
            ),
        ],
      ),
      body: vehicle.when(
        loading: () => const LoadingSpinner(),
        error: (error, _) => ErrorView(
          error: error,
          onRetry: () => ref.invalidate(vehicleDetailProvider(vehicleId)),
        ),
        data: (v) => _Body(vehicle: v),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.vehicle});

  final Vehicle vehicle;

  Future<void> _orderInspection(BuildContext context, WidgetRef ref) async {
    if (!ensureSignedIn(
      context,
      ref,
      'L\'inspection Automa Check est commandée et suivie depuis votre compte.',
    )) {
      return;
    }
    final ok = await confirmAction(
      context,
      title: 'Commander une inspection',
      message: 'Un garage agréé contrôle le véhicule sur 120 points et dépose '
          'un rapport signé. Le forfait se règle hors application ; '
          'l\'inspection démarre dès que le paiement est confirmé.',
      confirmLabel: 'Commander',
    );
    if (!ok || !context.mounted) return;
    final result = await ref.read(inspectionActionsProvider).order(vehicle.id);
    if (!context.mounted) return;
    result.match(
      (f) => showMessage(context, f.message),
      (inspection) => context.push(AppRoutes.inspectionDetailOf(inspection.id)),
    );
  }

  Future<void> _requestTestDrive(BuildContext context, WidgetRef ref) async {
    if (!ensureSignedIn(
      context,
      ref,
      'La demande d\'essai est envoyée au collaborateur depuis votre compte.',
    )) {
      return;
    }
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => RequestTestDriveSheet(
        vehicleId: vehicle.id,
        vehicleTitle: vehicle.title,
      ),
    );
    if (sent == true && context.mounted) {
      showMessage(context, 'Demande envoyée. Suivez-la dans « Mes démarches ».');
    }
  }

  void _openSale(BuildContext context, WidgetRef ref) {
    if (!ensureSignedIn(
      context,
      ref,
      'Le dossier de cession est rattaché à votre compte.',
    )) {
      return;
    }
    context.push(AppRoutes.saleNewFor(vehicle.id));
  }

  Future<void> _whatsapp(BuildContext context, String number) async {
    final text = Uri.encodeComponent(
      'Bonjour, je vous contacte via AutomaCI au sujet du ${vehicle.title}.',
    );
    final uri = Uri.parse('https://wa.me/$number?text=$text');
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      showMessage(context, 'WhatsApp n\'a pas pu être ouvert.');
    }
  }

  /// Ouvre la vidéo « moteur tournant » dans le navigateur ou l'application
  /// qui sait la lire.
  Future<void> _openVideo(BuildContext context, String url) async {
    final uri = Uri.tryParse(url.trim());
    final ok = uri != null &&
        uri.hasScheme &&
        uri.scheme.startsWith('http') &&
        await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      showMessage(context, 'La vidéo n\'a pas pu être ouverte.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final v = vehicle;
    final owner = v.owner;
    final available = v.status == VehicleStatus.publie;
    final isOwner = ref.watch(authControllerProvider).user?.id == v.ownerId;

    return ListView(
      padding: const EdgeInsets.only(bottom: 28),
      children: [
        _Gallery(photos: v.photos),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (v.isFeatured)
                    const StatusPill('Top Parc', tone: Tone.pending, icon: Icons.star_rounded),
                  if (!available)
                    StatusPill(v.status.label, tone: Tone.neutral),
                  StatusPill(v.origin.label, tone: Tone.info),
                ],
              ),
              const SizedBox(height: 10),
              Text(v.title, style: textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text(
                Formatters.fcfa(v.price),
                style: AppTheme.display(size: 24, color: AppColors.accentText),
              ),
              const SizedBox(height: 14),
              SectionCard(
                child: Column(
                  children: [
                    _Spec('Kilométrage', '${Formatters.thousands(v.mileageKm)} km'),
                    _Spec('Carburant', v.fuel.label),
                    _Spec('Boîte', v.transmission.label),
                    _Spec('Lieu', v.place),
                    if (v.color != null) _Spec('Couleur', v.color!),
                    if (v.vin != null) _Spec('N° de châssis', v.vin!),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _InspectionBlock(vehicle: v),
              if (v.description != null) ...[
                const SectionTitle('Description'),
                Text(v.description!, style: textTheme.bodyMedium),
              ],
              if (owner != null) ...[
                const SectionTitle('Présenté par'),
                SectionCard(
                  child: Row(
                    children: [
                      const CircleAvatar(
                        backgroundColor: AppColors.infoBg,
                        child: Icon(Icons.storefront_outlined, color: AppColors.primary),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(owner.displayName, style: textTheme.titleSmall),
                            const SizedBox(height: 4),
                            StatusPill(
                              owner.isKycApproved
                                  ? 'Identité vérifiée'
                                  : 'Vérification en cours',
                              tone: owner.isKycApproved ? Tone.success : Tone.pending,
                            ),
                          ],
                        ),
                      ),
                      if (owner.whatsapp != null)
                        IconButton.filledTonal(
                          tooltip: 'Écrire sur WhatsApp',
                          onPressed: () => _whatsapp(context, owner.whatsapp!),
                          icon: const Icon(Icons.chat_outlined),
                        ),
                    ],
                  ),
                ),
              ],
              if (v.videoUrl != null) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => _openVideo(context, v.videoUrl!),
                  icon: const Icon(Icons.play_circle_outline_rounded),
                  label: const Text('Voir la vidéo du moteur'),
                ),
              ],
              const SizedBox(height: 20),
              if (isOwner)
                const InfoBanner(
                  'C\'est votre annonce : gérez-la depuis l\'onglet Collaborateur. '
                  'Essai et dossier de cession sont ouverts par l\'acheteur.',
                )
              else if (available) ...[
                FilledButton.icon(
                  onPressed: () => _orderInspection(context, ref),
                  icon: const Icon(Icons.fact_check_outlined),
                  label: const Text('Commander une inspection Automa Check'),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => _requestTestDrive(context, ref),
                  icon: const Icon(Icons.event_available_outlined),
                  label: const Text('Essai ou visite vidéo'),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => _openSale(context, ref),
                  icon: const Icon(Icons.description_outlined),
                  label: const Text('Dossier de cession'),
                ),
              ] else
                InfoBanner(
                  v.status == VehicleStatus.vendu
                      ? 'Ce véhicule est vendu : la fiche reste consultable.'
                      : 'Ce véhicule n\'est pas encore publié : '
                          '${v.status.label.toLowerCase()}.',
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Gallery extends StatefulWidget {
  const _Gallery({required this.photos});

  final List<String> photos;

  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final photos = widget.photos;
    return AspectRatio(
      aspectRatio: 16 / 10,
      child: photos.isEmpty
          ? const VehiclePhoto(iconSize: 64)
          : Stack(
              fit: StackFit.expand,
              children: [
                PageView.builder(
                  itemCount: photos.length,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (_, i) => VehiclePhoto(photoKey: photos[i], iconSize: 64),
                ),
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.ink.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${_index + 1} / ${photos.length}',
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _Spec extends StatelessWidget {
  const _Spec(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(child: Text(label, style: textTheme.bodySmall)),
          Flexible(
            child: Text(
              value,
              style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bloc « Automa Check » : badge, score, VIN / douane, empreinte du rapport.
/// Sans inspection certifiée, on le dit : AutomaCI ne certifie rien lui-même.
class _InspectionBlock extends StatelessWidget {
  const _InspectionBlock({required this.vehicle});

  final Vehicle vehicle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final score = vehicle.inspectionScore;
    if (score == null) {
      return const InfoBanner(
        'Ce véhicule n\'a pas encore été inspecté. AutomaCI vérifie la '
        'complétude du dossier, jamais l\'état mécanique : seul un garage '
        'agréé délivre un score.',
      );
    }
    final summary = vehicle.inspection;
    final garage = vehicle.inspectedBy ?? summary?.garage ?? 'un garage agréé';
    final date = vehicle.inspectedAt ?? summary?.date;
    final vin = summary?.vinVerified ?? vehicle.vinVerified;
    final customs = summary?.customsVerified ?? vehicle.customsVerified;

    return SectionCard(
      color: AppColors.successBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.verified_rounded, color: AppColors.emerald),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Inspecté par $garage'
                  '${date == null ? '' : ' le ${Formatters.date(date)}'}',
                  style: textTheme.titleSmall?.copyWith(color: AppColors.successFg),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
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
                  child: Text(GridRules.scoreLabel(score), style: textTheme.bodyMedium),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              StatusPill(
                vin ? 'N° de châssis vérifié' : 'N° de châssis non vérifié',
                tone: vin ? Tone.success : Tone.pending,
                icon: vin ? Icons.check_rounded : Icons.help_outline_rounded,
              ),
              StatusPill(
                customs ? 'Douane vérifiée' : 'Douane non vérifiée',
                tone: customs ? Tone.success : Tone.pending,
                icon: customs ? Icons.check_rounded : Icons.help_outline_rounded,
              ),
            ],
          ),
          if (summary != null && summary.sections.isNotEmpty) ...[
            const SizedBox(height: 14),
            for (final section in summary.sections)
              SectionScoreBar(label: section.label, score: section.score),
          ],
          if (summary?.reportSha256 != null) ...[
            const SizedBox(height: 10),
            Text('Empreinte du rapport (SHA-256)', style: textTheme.bodySmall),
            SelectableText(
              summary!.reportSha256!,
              style: textTheme.bodySmall?.copyWith(
                fontFamily: 'monospace',
                color: AppColors.ink,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Barre de note d'une rubrique de la grille.
class SectionScoreBar extends StatelessWidget {
  const SectionScoreBar({super.key, required this.label, required this.score});

  final String label;
  final int score;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: textTheme.bodySmall)),
              Text(
                '$score',
                style: textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: score / 100,
              minHeight: 6,
              backgroundColor: AppColors.surface,
              color: score >= 75 ? AppColors.emerald : AppColors.accent,
            ),
          ),
        ],
      ),
    );
  }
}
