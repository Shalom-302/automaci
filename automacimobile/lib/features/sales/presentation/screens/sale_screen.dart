import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/files.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../../shared/widgets/ui_kit.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../vehicles/presentation/controllers/vehicle_controllers.dart';
import '../../domain/entities/sale.dart';
import '../controllers/sale_controllers.dart';

const _nonCustodialNotice =
    'AutomaCI ne reçoit jamais le prix de vente : le paiement va directement '
    'de l\'acheteur au vendeur, par le mode choisi ci-dessous.';

/// M6 — Ouverture d'un dossier de cession (`/sales/new?vehicle=`).
class NewSaleScreen extends ConsumerStatefulWidget {
  const NewSaleScreen({super.key, required this.vehicleId});

  final int vehicleId;

  @override
  ConsumerState<NewSaleScreen> createState() => _NewSaleScreenState();
}

class _NewSaleScreenState extends ConsumerState<NewSaleScreen> {
  final _price = TextEditingController();
  final _name = TextEditingController();
  final _idNumber = TextEditingController();
  PaymentMethod _method = PaymentMethod.virement;
  bool _prefilled = false;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name.text = ref.read(authControllerProvider).user?.fullName ?? '';
    // Pré-remplit le prix affiché dès que la fiche est chargée (hors `build`).
    ref.listenManual(
      vehicleDetailProvider(widget.vehicleId),
      (_, next) {
        final v = next.valueOrNull;
        if (v == null || _prefilled) return;
        _prefilled = true;
        _price.text = '${v.price}';
        if (SaleRules.requiresEscrow(v.price)) _method = PaymentMethod.sequestre;
        if (mounted) setState(() {});
      },
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _price.dispose();
    _name.dispose();
    _idNumber.dispose();
    super.dispose();
  }

  int get _amount => int.tryParse(_price.text.replaceAll(RegExp(r'\D'), '')) ?? 0;

  /// Applique la règle du séquestre à chaque changement de prix.
  void _onPriceChanged() {
    setState(() {
      if (SaleRules.requiresEscrow(_amount)) _method = PaymentMethod.sequestre;
      _error = null;
    });
  }

  Future<void> _submit() async {
    setState(() {
      _sending = true;
      _error = null;
    });
    final result = await ref.read(saleActionsProvider).open(
          OpenSaleParamsView(
            vehicleId: widget.vehicleId,
            agreedPrice: _amount,
            paymentMethod: _method,
            buyerFullName: _name.text,
            buyerIdNumber: _idNumber.text,
          ),
        );
    if (!mounted) return;
    result.match(
      (failure) => setState(() {
        _sending = false;
        _error = failure.message;
      }),
      (sale) => context.pushReplacement(AppRoutes.saleDetailOf(sale.id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final vehicle = ref.watch(vehicleDetailProvider(widget.vehicleId));
    final escrow = SaleRules.requiresEscrow(_amount);
    final allowed = SaleRules.allowedMethods(_amount);

    return Scaffold(
      appBar: AppBar(title: const Text('Dossier de cession')),
      body: vehicle.when(
        loading: () => const LoadingSpinner(),
        error: (error, _) => ErrorView(
          error: error,
          onRetry: () => ref.invalidate(vehicleDetailProvider(widget.vehicleId)),
        ),
        data: (v) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(v.title, style: textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      'Prix affiché : ${Formatters.fcfa(v.price)}',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const InfoBanner(_nonCustodialNotice, icon: Icons.shield_outlined),
              const SectionTitle('Prix convenu'),
              TextField(
                controller: _price,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) => _onPriceChanged(),
                decoration: InputDecoration(
                  labelText: 'Prix convenu avec le vendeur',
                  suffixText: 'FCFA',
                  helperText: _amount > 0 ? Formatters.fcfa(_amount) : null,
                ),
              ),
              const SectionTitle('Mode de paiement'),
              for (final method in PaymentMethod.values)
                RadioListTile<PaymentMethod>(
                  contentPadding: EdgeInsets.zero,
                  title: Text(method.label),
                  value: method,
                  groupValue: _method,
                  onChanged: allowed.contains(method)
                      ? (m) => setState(() => _method = m ?? _method)
                      : null,
                ),
              if (escrow)
                const InfoBanner(
                  'Au-delà de 5 000 000 FCFA, le paiement passe obligatoirement '
                  'par un compte séquestre : la banque ne libère les fonds au '
                  'vendeur qu\'une fois la cession signée. C\'est votre protection.',
                  tone: Tone.pending,
                  icon: Icons.lock_outline_rounded,
                ),
              const SectionTitle('Votre identité'),
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Nom complet'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _idNumber,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Numéro de CNI ou de passeport',
                ),
              ),
              const SizedBox(height: 18),
              if (_error != null) ...[
                InfoBanner(_error!, tone: Tone.danger, icon: Icons.error_outline),
                const SizedBox(height: 12),
              ],
              FilledButton(
                onPressed: _sending ? null : _submit,
                child: Text(_sending ? 'Ouverture…' : 'Ouvrir le dossier'),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// M6 — Détail d'un dossier de cession (`/sales/:id`) : acheteur ou
/// collaborateur. Le collaborateur y complète l'identité du vendeur et conclut.
class SaleScreen extends ConsumerWidget {
  const SaleScreen({super.key, required this.saleId});

  final int saleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sale = ref.watch(saleDetailProvider(saleId));
    return Scaffold(
      appBar: AppBar(title: const Text('Dossier de cession')),
      body: sale.when(
        loading: () => const LoadingSpinner(),
        error: (error, _) => ErrorView(
          error: error,
          onRetry: () => ref.invalidate(saleDetailProvider(saleId)),
        ),
        data: (s) => _SaleBody(sale: s),
      ),
    );
  }
}

class _SaleBody extends ConsumerWidget {
  const _SaleBody({required this.sale});

  final Sale sale;

  Future<void> _conclude(BuildContext context, WidgetRef ref) async {
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ConcludeSheet(saleId: sale.id),
    );
    if (done == true && context.mounted) {
      showMessage(context, 'Vente conclue : l\'acte de cession est archivé.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final user = ref.watch(authControllerProvider).user;
    final s = sale;
    final isSeller = user != null && user.id == s.collaboratorId;
    final tone = switch (s.status) {
      SaleStatus.conclue => Tone.success,
      SaleStatus.ouverte => Tone.pending,
      SaleStatus.annulee => Tone.neutral,
    };

    Widget row(String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              Expanded(child: Text(label, style: textTheme.bodySmall)),
              Flexible(
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(s.vehicleTitle, style: textTheme.titleMedium)),
                  StatusPill(s.status.label, tone: tone),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                Formatters.fcfa(s.agreedPrice),
                style: AppTheme.display(size: 22, color: AppColors.accentText),
              ),
              const Divider(height: 24),
              row('Mode de paiement', s.paymentMethod.label),
              row('Acheteur', s.buyerFullName),
              row('Pièce de l\'acheteur', s.buyerIdNumber),
              if (s.sellerFullName != null) row('Vendeur', s.sellerFullName!),
              if (s.sellerIdNumber != null)
                row('Pièce du vendeur', s.sellerIdNumber!),
              if (s.concludedAt != null)
                row('Conclue le', Formatters.date(s.concludedAt!)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const InfoBanner(_nonCustodialNotice, icon: Icons.shield_outlined),
        if (SaleRules.requiresEscrow(s.agreedPrice)) ...[
          const SizedBox(height: 10),
          const InfoBanner(
            'Montant supérieur à 5 000 000 FCFA : compte séquestre obligatoire.',
            tone: Tone.pending,
            icon: Icons.lock_outline_rounded,
          ),
        ],
        if (isSeller) ...[
          const SectionTitle('Commission'),
          SectionCard(
            child: Column(
              children: [
                row('Taux', '${s.commissionRate.toString().replaceAll('.', ',')} %'),
                row('Montant', Formatters.fcfa(s.commissionAmount)),
                row('État', s.commissionStatus.label),
              ],
            ),
          ),
        ],
        if (s.deedAvailable) ...[
          const SectionTitle('Acte de cession'),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Empreinte SHA-256', style: textTheme.bodySmall),
                SelectableText(
                  s.deedSha256 ?? '—',
                  style: textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'À imprimer et à signer à la main par les deux parties.',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => openPrivateFile(
                    context,
                    () => ref.read(saleActionsProvider).downloadDeed(s.id),
                  ),
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: const Text('Ouvrir l\'acte de cession'),
                ),
              ],
            ),
          ),
        ],
        if (s.isOpen) ...[
          const SizedBox(height: 20),
          if (isSeller)
            FilledButton.icon(
              onPressed: () => _conclude(context, ref),
              icon: const Icon(Icons.task_alt_rounded),
              label: const Text('Conclure la vente'),
            )
          else
            const InfoBanner(
              'Le collaborateur complète l\'identité du vendeur puis conclut '
              'la vente : l\'acte de cession est alors généré et archivé.',
            ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: () async {
              final ok = await confirmAction(
                context,
                title: 'Annuler le dossier',
                message: 'Le dossier de cession sera annulé. Le véhicule reste '
                    'en vente.',
                confirmLabel: 'Annuler le dossier',
              );
              if (!ok || !context.mounted) return;
              final result = await ref.read(saleActionsProvider).cancel(s.id);
              if (!context.mounted) return;
              showMessage(
                context,
                result.match((f) => f.message, (_) => 'Dossier annulé.'),
              );
            },
            child: const Text('Annuler le dossier'),
          ),
        ],
      ],
    );
  }
}

class _ConcludeSheet extends ConsumerStatefulWidget {
  const _ConcludeSheet({required this.saleId});

  final int saleId;

  @override
  ConsumerState<_ConcludeSheet> createState() => _ConcludeSheetState();
}

class _ConcludeSheetState extends ConsumerState<_ConcludeSheet> {
  final _name = TextEditingController();
  final _idNumber = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _idNumber.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _sending = true;
      _error = null;
    });
    final result = await ref.read(saleActionsProvider).conclude(
          widget.saleId,
          sellerFullName: _name.text,
          sellerIdNumber: _idNumber.text,
        );
    if (!mounted) return;
    result.match(
      (failure) => setState(() {
        _sending = false;
        _error = failure.message;
      }),
      (_) => Navigator.of(context).pop(true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Conclure la vente', style: textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(
              'L\'acte de cession est généré avec ces informations, puis '
              'archivé avec son empreinte. Le véhicule passe à « vendu ».',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration:
                  const InputDecoration(labelText: 'Nom complet du vendeur'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _idNumber,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Numéro de pièce du vendeur',
              ),
            ),
            const SizedBox(height: 16),
            if (_error != null) ...[
              InfoBanner(_error!, tone: Tone.danger, icon: Icons.error_outline),
              const SizedBox(height: 12),
            ],
            FilledButton(
              onPressed: _sending ? null : _submit,
              child: Text(_sending ? 'Génération de l\'acte…' : 'Conclure et générer l\'acte'),
            ),
          ],
        ),
      ),
    );
  }
}
