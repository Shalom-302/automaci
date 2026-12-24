import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/ui_kit.dart';
import '../../domain/entities/market.dart';
import '../controllers/vehicle_controllers.dart';

/// M7 — Cote : marque, modèle, année → fourchette de prix observée.
class CoteScreen extends ConsumerStatefulWidget {
  const CoteScreen({super.key});

  @override
  ConsumerState<CoteScreen> createState() => _CoteScreenState();
}

class _CoteScreenState extends ConsumerState<CoteScreen> {
  final _model = TextEditingController();
  final _year = TextEditingController();
  String? _brand;
  bool _loading = false;
  String? _error;
  Cote? _cote;

  @override
  void dispose() {
    _model.dispose();
    _year.dispose();
    super.dispose();
  }

  Future<void> _estimate() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
      _cote = null;
    });
    final result = await ref.read(vehicleActionsProvider).cote(
          brand: _brand ?? '',
          model: _model.text,
          year: int.tryParse(_year.text.trim()) ?? 0,
        );
    if (!mounted) return;
    setState(() {
      _loading = false;
      result.match((f) => _error = f.message, (cote) => _cote = cote);
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final cote = _cote;
    return Scaffold(
      appBar: AppBar(title: const Text('Cote AutomaCI')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Text(
            'Estimez le juste prix d\'un véhicule à partir des annonces '
            'publiées et des ventes conclues sur AutomaCI.',
            style: textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            value: _brand,
            decoration: const InputDecoration(labelText: 'Marque'),
            items: [
              for (final brand in AppConstants.brands)
                DropdownMenuItem(value: brand, child: Text(brand)),
            ],
            onChanged: (value) => setState(() => _brand = value),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _model,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Modèle',
              hintText: 'Corolla, RAV4, Tucson…',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _year,
            keyboardType: TextInputType.number,
            maxLength: 4,
            decoration: const InputDecoration(labelText: 'Année', counterText: ''),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _loading ? null : _estimate,
            child: Text(_loading ? 'Calcul…' : 'Estimer la cote'),
          ),
          const SizedBox(height: 20),
          if (_error != null)
            InfoBanner(_error!, tone: Tone.danger, icon: Icons.error_outline),
          if (cote != null && !cote.hasEstimate)
            InfoBanner(
              'Pas assez de références pour ce modèle '
              '(${cote.count} trouvée${cote.count > 1 ? 's' : ''}, 3 nécessaires). '
              'Essayez une année voisine.',
              tone: Tone.pending,
            ),
          if (cote != null && cote.hasEstimate)
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Prix médian', style: textTheme.bodySmall),
                  Text(
                    Formatters.fcfa(cote.median!),
                    style: AppTheme.display(size: 26, color: AppColors.accentText),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _Bound(label: 'Fourchette basse', value: cote.low!),
                      ),
                      Expanded(
                        child: _Bound(label: 'Fourchette haute', value: cote.high!),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Calculé sur ${cote.count} véhicules de même marque et '
                    'modèle, à deux ans près. Indication, pas une expertise.',
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Bound extends StatelessWidget {
  const _Bound({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: textTheme.bodySmall),
        Text(Formatters.fcfaShort(value), style: textTheme.titleMedium),
      ],
    );
  }
}
