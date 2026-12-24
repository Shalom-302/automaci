import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/domain/upload_file.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/files.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../../shared/widgets/ui_kit.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../domain/entities/collaborator.dart';
import '../controllers/collaborator_controllers.dart';

const _charter =
    'Charte anti-contournement. En devenant collaborateur AutomaCI, je '
    'm\'engage à : publier uniquement des véhicules pour lesquels je détiens '
    'un mandat ; fournir des pièces authentiques ; conclure sur la plateforme '
    'toute vente née d\'une mise en relation AutomaCI, sans la détourner ; ne '
    'jamais encaisser le prix de vente pour le compte d\'AutomaCI. Tout '
    'contournement entraîne le retrait du statut et la perte des commissions.';

/// M10 — Devenir collaborateur : type, charte à accepter, pièces KYC, état
/// de la demande.
class ApplyCollaboratorScreen extends ConsumerWidget {
  const ApplyCollaboratorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(collaboratorProfileProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Devenir collaborateur')),
      body: profile.when(
        loading: () => const LoadingSpinner(),
        error: (error, _) => ErrorView(
          error: error,
          onRetry: () => ref.invalidate(collaboratorProfileProvider),
        ),
        data: (p) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            if (p != null) _Status(profile: p),
            if (p == null || p.kycStatus == KycStatus.rejete) _ApplyForm(previous: p),
          ],
        ),
      ),
    );
  }
}

class _Status extends ConsumerStatefulWidget {
  const _Status({required this.profile});

  final CollaboratorProfile profile;

  @override
  ConsumerState<_Status> createState() => _StatusState();
}

class _StatusState extends ConsumerState<_Status> {
  KycDocumentKind? _uploading;

  Future<void> _upload(KycDocumentKind kind) async {
    final file = await pickUpload(extensions: UploadFile.documentExtensions);
    if (file == null || !mounted) return;
    setState(() => _uploading = kind);
    final result = await ref.read(collaboratorActionsProvider).uploadKyc(kind, file);
    if (!mounted) return;
    setState(() => _uploading = null);
    showMessage(
      context,
      result.match((f) => f.message, (_) => '${kind.label} : pièce archivée.'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final p = widget.profile;
    final tone = switch (p.kycStatus) {
      KycStatus.approuve => Tone.success,
      KycStatus.rejete => Tone.danger,
      KycStatus.enAttente => Tone.pending,
    };
    final approved = p.kycStatus == KycStatus.approuve;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      p.businessName ?? p.kind.label,
                      style: textTheme.titleMedium,
                    ),
                  ),
                  StatusPill(p.kycStatus.label, tone: tone),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                [
                  p.kind.label,
                  if (p.zone != null) p.zone!,
                  if (p.charterAcceptedAt != null)
                    'charte acceptée le ${Formatters.date(p.charterAcceptedAt!)}',
                ].join(' · '),
                style: textTheme.bodySmall,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (approved) ...[
          const InfoBanner(
            'Votre demande est approuvée : l\'onglet Collaborateur est ouvert.',
            tone: Tone.success,
            icon: Icons.verified_outlined,
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: () => ref.read(authControllerProvider.notifier).refreshUser(),
            child: const Text('Actualiser mon accès'),
          ),
        ] else if (p.kycStatus == KycStatus.rejete)
          InfoBanner(
            'Demande rejetée${p.kycNote == null ? '.' : ' : ${p.kycNote}'} '
            'Corrigez puis renvoyez votre demande ci-dessous.',
            tone: Tone.danger,
            icon: Icons.error_outline,
          )
        else
          InfoBanner(
            p.isComplete
                ? 'Dossier complet : l\'équipe AutomaCI examine votre demande.'
                : 'Ajoutez les pièces manquantes pour que votre demande soit '
                    'examinée.',
            tone: Tone.pending,
          ),
        const SectionTitle('Pièces justificatives'),
        for (final kind in KycDocumentKind.requiredFor(p.kind))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SectionCard(
              padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
              child: Row(
                children: [
                  Icon(
                    p.has(kind)
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: p.has(kind) ? AppColors.emerald : AppColors.textSecondary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(kind.label, style: textTheme.titleSmall),
                        Text(
                          p.has(kind) ? 'Pièce archivée' : 'Manquante',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (!approved)
                    TextButton(
                      onPressed: _uploading == null ? () => _upload(kind) : null,
                      child: Text(
                        _uploading == kind
                            ? 'Envoi…'
                            : p.has(kind)
                                ? 'Remplacer'
                                : 'Ajouter',
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _ApplyForm extends ConsumerStatefulWidget {
  const _ApplyForm({this.previous});

  final CollaboratorProfile? previous;

  @override
  ConsumerState<_ApplyForm> createState() => _ApplyFormState();
}

class _ApplyFormState extends ConsumerState<_ApplyForm> {
  late CollaboratorKind _kind =
      widget.previous?.kind ?? CollaboratorKind.independant;
  late final _business =
      TextEditingController(text: widget.previous?.businessName ?? '');
  late final _whatsapp =
      TextEditingController(text: widget.previous?.whatsapp ?? '');
  late String? _zone = widget.previous?.zone;
  bool _accepted = false;
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _business.dispose();
    _whatsapp.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _sending = true;
      _error = null;
    });
    final result = await ref.read(collaboratorActionsProvider).apply(
          kind: _kind,
          acceptCharter: _accepted,
          businessName: _kind == CollaboratorKind.parc ? _business.text : null,
          zone: _zone,
          whatsapp: _whatsapp.text,
        );
    if (!mounted) return;
    setState(() {
      _sending = false;
      _error = result.match((f) => f.message, (_) => null);
    });
    if (result.isRight()) {
      showMessage(context, 'Demande enregistrée. Ajoutez maintenant vos pièces.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.previous == null) ...[
          Text(
            'Publiez des véhicules, suivez vos essais et touchez une '
            'commission sur chaque vente conclue.',
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
        ] else
          const SectionTitle('Nouvelle demande'),
        SegmentedButton<CollaboratorKind>(
          segments: [
            for (final kind in CollaboratorKind.values)
              ButtonSegment(value: kind, label: Text(kind.label)),
          ],
          selected: {_kind},
          onSelectionChanged: (s) => setState(() => _kind = s.first),
        ),
        const SizedBox(height: 14),
        if (_kind == CollaboratorKind.parc) ...[
          TextField(
            controller: _business,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Raison sociale du parc'),
          ),
          const SizedBox(height: 12),
        ],
        DropdownButtonFormField<String>(
          value: _zone,
          decoration: const InputDecoration(labelText: 'Zone d\'activité'),
          items: [
            for (final commune in AppConstants.communes)
              DropdownMenuItem(value: commune, child: Text(commune)),
          ],
          onChanged: (v) => setState(() => _zone = v),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _whatsapp,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'Numéro WhatsApp affiché aux acheteurs',
            hintText: 'Par défaut : votre numéro de connexion',
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(child: Text(_charter, style: textTheme.bodySmall)),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _accepted,
          onChanged: (v) => setState(() => _accepted = v ?? false),
          title: const Text('J\'accepte la charte anti-contournement'),
        ),
        Text(
          'Pièces à fournir ensuite : '
          '${KycDocumentKind.requiredFor(_kind).map((k) => k.label).join(', ')}.',
          style: textTheme.bodySmall,
        ),
        const SizedBox(height: 14),
        if (_error != null) ...[
          InfoBanner(_error!, tone: Tone.danger, icon: Icons.error_outline),
          const SizedBox(height: 12),
        ],
        FilledButton(
          onPressed: _sending ? null : _submit,
          child: Text(_sending ? 'Envoi…' : 'Envoyer ma demande'),
        ),
      ],
    );
  }
}
