import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../shared/widgets/files.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../../shared/widgets/ui_kit.dart';
import '../../../inspections/domain/entities/grid_rules.dart';
import '../../../inspections/domain/entities/inspection.dart';
import '../../../inspections/presentation/controllers/inspection_controllers.dart';
import '../../../inspections/presentation/screens/inspection_screen.dart'
    show inspectionTone;
import '../controllers/garage_controllers.dart';

/// M12 — Mission garage : pièces du véhicule, démarrage, grille par
/// rubrique, codes OBD, kilométrage réel, VIN / douane, avis, dépôt du PDF,
/// signature.
class MissionScreen extends ConsumerStatefulWidget {
  const MissionScreen({super.key, required this.missionId});

  final int missionId;

  @override
  ConsumerState<MissionScreen> createState() => _MissionScreenState();
}

class _MissionScreenState extends ConsumerState<MissionScreen> {
  final _obd = TextEditingController();
  final _mileage = TextEditingController();
  final _summary = TextEditingController();
  Map<String, PointEntry> _grid = {};
  bool _vin = false;
  bool _customs = false;
  Inspection? _mission;
  bool _dirty = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // Reprend la saisie enregistrée dès que la mission est chargée.
    ref.listenManual(
      inspectionDetailProvider(widget.missionId),
      (_, next) {
        final mission = next.valueOrNull;
        if (mission == null) return;
        final first = _mission == null;
        _mission = mission;
        if (first || !_dirty) _load(mission);
        if (mounted) setState(() {});
      },
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _obd.dispose();
    _mileage.dispose();
    _summary.dispose();
    super.dispose();
  }

  void _load(Inspection m) {
    _grid = {...m.grid};
    _vin = m.vinVerified;
    _customs = m.customsVerified;
    _obd.text = m.obdCodes.join(', ');
    _mileage.text = m.realMileageKm?.toString() ?? '';
    _summary.text = m.summary ?? '';
    _dirty = false;
  }

  GridSubmission get _submission => GridSubmission(
        grid: _grid,
        obdCodes: [
          for (final code in _obd.text.split(RegExp(r'[,;\s]+')))
            if (code.trim().isNotEmpty) code.trim().toUpperCase(),
        ],
        realMileageKm: int.tryParse(_mileage.text.trim()),
        vinVerified: _vin,
        customsVerified: _customs,
        summary: _summary.text.trim().isEmpty ? null : _summary.text.trim(),
      );

  void _setPoint(String code, PointResult result) => setState(() {
        _grid[code] = PointEntry(result: result, note: _grid[code]?.note);
        _dirty = true;
      });

  Future<void> _editNote(GridPoint point) async {
    final controller = TextEditingController(text: _grid[point.code]?.note ?? '');
    final note = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(point.label),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Note du contrôleur'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Retour'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (note == null || !mounted) return;
    setState(() {
      _grid[point.code] = PointEntry(
        result: _grid[point.code]?.result ?? PointResult.nonVerifie,
        note: note.trim().isEmpty ? null : note.trim(),
      );
      _dirty = true;
    });
  }

  /// Exécute une action du garage et reprend la mission renvoyée.
  Future<bool> _run(
    Future<dynamic> Function() action,
    String success, {
    bool reload = false,
  }) async {
    setState(() => _busy = true);
    final result = await action();
    if (!mounted) return false;
    final Inspection? updated = result.toNullable() as Inspection?;
    setState(() {
      _busy = false;
      if (updated != null) {
        _mission = updated;
        if (reload) _load(updated);
      }
    });
    showMessage(
      context,
      updated != null ? success : (result.getLeft().toNullable()?.message ?? 'Échec.'),
    );
    return updated != null;
  }

  Future<bool> _save() => _run(
        () => ref.read(garageActionsProvider).saveGrid(widget.missionId, _submission),
        'Grille enregistrée.',
        reload: true,
      );

  Future<void> _uploadReport() async {
    final file = await pickUpload(extensions: const ['pdf']);
    if (file == null || !mounted) return;
    if (_dirty && !await _save()) return;
    await _run(
      () => ref.read(garageActionsProvider).uploadReport(widget.missionId, file),
      'Rapport déposé et archivé.',
    );
  }

  Future<void> _certify(List<GridSection> template) async {
    final ok = await confirmAction(
      context,
      title: 'Signer l\'inspection',
      message: 'Vous engagez votre garage sur ce résultat. Après signature, '
          'plus rien n\'est modifiable.',
      confirmLabel: 'Signer et certifier',
    );
    if (!ok || !mounted) return;
    if (_dirty && !await _save()) return;
    final mission = _mission;
    if (mission == null) return;
    await _run(
      () => ref.read(garageActionsProvider).certify(mission, template),
      'Inspection certifiée : le score est publié sur la fiche.',
      reload: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(inspectionDetailProvider(widget.missionId));
    final template = ref.watch(gridTemplateProvider);
    final mission = _mission;

    return Scaffold(
      appBar: AppBar(title: Text(mission?.vehicleTitle ?? 'Mission')),
      body: mission == null
          ? detail.maybeWhen(
              error: (error, _) => ErrorView(
                error: error,
                onRetry: () =>
                    ref.invalidate(inspectionDetailProvider(widget.missionId)),
              ),
              orElse: () => const LoadingSpinner(),
            )
          : template.when(
              loading: () => const LoadingSpinner(),
              error: (error, _) => ErrorView(
                error: error,
                onRetry: () => ref.invalidate(gridTemplateProvider),
              ),
              data: (sections) => _content(context, mission, sections),
            ),
    );
  }

  Widget _content(BuildContext context, Inspection m, List<GridSection> template) {
    final textTheme = Theme.of(context).textTheme;
    final total = template.fold<int>(0, (sum, s) => sum + s.points.length);
    final remaining = GridRules.remaining(template, _grid);
    final liveScore = GridRules.score(_grid.values, total: total);
    final editable = m.gridEditable;

    return Column(
      children: [
        if (_busy) const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(m.vehicleTitle, style: textTheme.titleMedium),
                        ),
                        StatusPill(m.status.label, tone: inspectionTone(m.status)),
                      ],
                    ),
                    if (m.vehicle?.vin != null) ...[
                      const SizedBox(height: 4),
                      Text('VIN déclaré : ${m.vehicle!.vin}', style: textTheme.bodySmall),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Text(
                          '${m.isCertified ? m.score ?? liveScore : liveScore}',
                          style: AppTheme.display(
                            size: 30,
                            weight: FontWeight.w700,
                            color: AppColors.emerald,
                          ),
                        ),
                        Text('/100', style: textTheme.titleSmall),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            remaining == 0
                                ? 'Grille complète'
                                : '$remaining point(s) à vérifier sur $total',
                            style: textTheme.bodySmall,
                            textAlign: TextAlign.end,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (m.documents.isNotEmpty) ...[
                const SectionTitle('Pièces du véhicule'),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final doc in m.documents)
                      ActionChip(
                        avatar: const Icon(Icons.description_outlined, size: 16),
                        label: Text(doc.kind.label),
                        onPressed: () => openPrivateFile(
                          context,
                          () => ref
                              .read(garageActionsProvider)
                              .downloadDocument(m.id, doc.id),
                        ),
                      ),
                  ],
                ),
              ],
              if (m.status == InspectionStatus.assignee) ...[
                const SizedBox(height: 20),
                const InfoBanner(
                  'Démarrez l\'inspection à l\'arrivée du véhicule : la grille '
                  'des 120 points s\'ouvre alors.',
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _run(
                            () => ref.read(garageActionsProvider).start(m.id),
                            'Inspection démarrée.',
                            reload: true,
                          ),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Démarrer l\'inspection'),
                ),
              ],
              if (editable || m.isCertified) ...[
                const SectionTitle('Grille de contrôle'),
                for (final section in template)
                  _SectionTile(
                    section: section,
                    grid: _grid,
                    enabled: editable && !_busy,
                    onPoint: _setPoint,
                    onNote: _editNote,
                    onAllOk: () => setState(() {
                      for (final p in section.points) {
                        _grid[p.code] = PointEntry(
                          result: PointResult.ok,
                          note: _grid[p.code]?.note,
                        );
                      }
                      _dirty = true;
                    }),
                  ),
                const SectionTitle('Relevés'),
                TextField(
                  controller: _mileage,
                  enabled: editable,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => _dirty = true,
                  decoration: const InputDecoration(
                    labelText: 'Kilométrage réel relevé',
                    suffixText: 'km',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _obd,
                  enabled: editable,
                  textCapitalization: TextCapitalization.characters,
                  onChanged: (_) => _dirty = true,
                  decoration: const InputDecoration(
                    labelText: 'Codes défaut OBD',
                    hintText: 'P0420, P0171 (vide si aucun)',
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('N° de châssis conforme à la carte grise'),
                  value: _vin,
                  onChanged: editable
                      ? (v) => setState(() {
                            _vin = v;
                            _dirty = true;
                          })
                      : null,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Dédouanement vérifié'),
                  value: _customs,
                  onChanged: editable
                      ? (v) => setState(() {
                            _customs = v;
                            _dirty = true;
                          })
                      : null,
                ),
                TextField(
                  controller: _summary,
                  enabled: editable,
                  maxLines: 4,
                  onChanged: (_) => _dirty = true,
                  decoration: const InputDecoration(labelText: 'Avis du garage'),
                ),
              ],
              if (editable) ...[
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _save,
                  icon: const Icon(Icons.save_outlined),
                  label: const Text('Enregistrer la grille'),
                ),
                const SectionTitle('Rapport et signature'),
                SectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            m.reportAvailable
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            color: m.reportAvailable
                                ? AppColors.emerald
                                : AppColors.textSecondary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              m.reportAvailable
                                  ? 'Rapport déposé · ${abbreviateHash(m.reportSha256)}'
                                  : 'Rapport PDF à déposer',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: _busy ? null : _uploadReport,
                        icon: const Icon(Icons.upload_file_outlined),
                        label: Text(
                          m.reportAvailable
                              ? 'Déposer un nouveau rapport'
                              : 'Déposer le rapport PDF',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (remaining > 0 || !m.reportAvailable)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: InfoBanner(
                      [
                        if (remaining > 0)
                          '$remaining point(s) encore « non vérifié ».',
                        if (!m.reportAvailable) 'Le rapport PDF n\'est pas déposé.',
                      ].join(' '),
                      tone: Tone.pending,
                    ),
                  ),
                FilledButton.icon(
                  onPressed: _busy || remaining > 0 || !m.reportAvailable
                      ? null
                      : () => _certify(template),
                  icon: const Icon(Icons.verified_outlined),
                  label: const Text('Signer et certifier'),
                ),
              ],
              if (m.isCertified) ...[
                const SizedBox(height: 16),
                const InfoBanner(
                  'Inspection certifiée : plus rien n\'est modifiable.',
                  tone: Tone.success,
                  icon: Icons.verified_outlined,
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => openPrivateFile(
                    context,
                    () => ref.read(inspectionActionsProvider).downloadReport(m.id),
                  ),
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: const Text('Ouvrir le rapport PDF'),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Une rubrique de la grille, repliable, avec ses points.
class _SectionTile extends StatelessWidget {
  const _SectionTile({
    required this.section,
    required this.grid,
    required this.enabled,
    required this.onPoint,
    required this.onNote,
    required this.onAllOk,
  });

  final GridSection section;
  final Map<String, PointEntry> grid;
  final bool enabled;
  final void Function(String code, PointResult result) onPoint;
  final void Function(GridPoint point) onNote;
  final VoidCallback onAllOk;

  static const _icons = {
    PointResult.ok: Icons.check_circle_outline_rounded,
    PointResult.aSurveiller: Icons.visibility_outlined,
    PointResult.defaut: Icons.error_outline_rounded,
    PointResult.nonVerifie: Icons.help_outline_rounded,
  };

  static Color _color(PointResult result) => switch (result) {
        PointResult.ok => AppColors.emerald,
        PointResult.aSurveiller => AppColors.accent,
        PointResult.defaut => AppColors.error,
        PointResult.nonVerifie => AppColors.textSecondary,
      };

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final done = section.points
        .where((p) =>
            (grid[p.code]?.result ?? PointResult.nonVerifie) !=
            PointResult.nonVerifie)
        .length;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        shape: const Border(),
        title: Text(section.label, style: textTheme.titleSmall),
        subtitle: Text(
          '$done / ${section.points.length} vérifiés',
          style: textTheme.bodySmall,
        ),
        trailing: done == section.points.length
            ? const Icon(Icons.check_circle_rounded, color: AppColors.emerald)
            : null,
        children: [
          if (enabled)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onAllOk,
                icon: const Icon(Icons.done_all_rounded, size: 18),
                label: const Text('Tout conforme'),
              ),
            ),
          for (final point in section.points)
            Builder(
              builder: (context) {
                final entry = grid[point.code] ?? const PointEntry();
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 4, 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(point.label, style: textTheme.bodyMedium),
                            if (entry.note != null)
                              Text('« ${entry.note} »', style: textTheme.bodySmall),
                          ],
                        ),
                      ),
                      PopupMenuButton<PointResult>(
                        enabled: enabled,
                        tooltip: 'Résultat du point',
                        initialValue: entry.result,
                        onSelected: (r) => onPoint(point.code, r),
                        itemBuilder: (_) => [
                          for (final r in PointResult.values)
                            PopupMenuItem(
                              value: r,
                              child: Row(
                                children: [
                                  Icon(_icons[r], color: _color(r), size: 20),
                                  const SizedBox(width: 10),
                                  Text(r.label),
                                ],
                              ),
                            ),
                        ],
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _icons[entry.result],
                                color: _color(entry.result),
                                size: 20,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                entry.result.label,
                                style: textTheme.bodySmall
                                    ?.copyWith(color: _color(entry.result)),
                              ),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Note',
                        onPressed: enabled ? () => onNote(point) : null,
                        icon: Icon(
                          entry.note == null
                              ? Icons.edit_note_rounded
                              : Icons.sticky_note_2_outlined,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}
