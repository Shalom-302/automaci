import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/ui_kit.dart';
import '../../domain/entities/test_drive.dart';
import '../controllers/test_drive_controllers.dart';

/// M3 — Demande d'essai : type, date et heure, note.
///
/// Se ferme avec `true` quand la demande est enregistrée.
class RequestTestDriveSheet extends ConsumerStatefulWidget {
  const RequestTestDriveSheet({
    super.key,
    required this.vehicleId,
    required this.vehicleTitle,
  });

  final int vehicleId;
  final String vehicleTitle;

  @override
  ConsumerState<RequestTestDriveSheet> createState() =>
      _RequestTestDriveSheetState();
}

class _RequestTestDriveSheetState extends ConsumerState<RequestTestDriveSheet> {
  final _note = TextEditingController();
  TestDriveKind _kind = TestDriveKind.essai;
  DateTime? _when;
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: _when ?? now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 60)),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_when ?? DateTime(now.year, 1, 1, 10)),
    );
    if (time == null) return;
    setState(() {
      _when = DateTime(day.year, day.month, day.day, time.hour, time.minute);
      _error = null;
    });
  }

  Future<void> _submit() async {
    final when = _when;
    if (when == null) {
      setState(() => _error = 'Choisissez une date et une heure.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final result = await ref.read(testDriveActionsProvider).request(
          vehicleId: widget.vehicleId,
          kind: _kind,
          scheduledAt: when,
          note: _note.text,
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
    final when = _when;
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
            Text('Essai ou visite vidéo', style: textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(widget.vehicleTitle, style: textTheme.bodySmall),
            const SizedBox(height: 16),
            SegmentedButton<TestDriveKind>(
              segments: const [
                ButtonSegment(
                  value: TestDriveKind.essai,
                  icon: Icon(Icons.directions_car_outlined),
                  label: Text('Essai routier'),
                ),
                ButtonSegment(
                  value: TestDriveKind.videoWhatsapp,
                  icon: Icon(Icons.videocam_outlined),
                  label: Text('Vidéo WhatsApp'),
                ),
              ],
              selected: {_kind},
              onSelectionChanged: (s) => setState(() => _kind = s.first),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: _sending ? null : _pickDate,
              icon: const Icon(Icons.event_outlined),
              label: Text(
                when == null ? 'Choisir la date et l\'heure' : Formatters.dateTime(when),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _note,
              maxLines: 2,
              maxLength: 300,
              decoration: const InputDecoration(
                labelText: 'Note pour le collaborateur (facultatif)',
              ),
            ),
            if (_error != null) ...[
              InfoBanner(_error!, tone: Tone.danger, icon: Icons.error_outline),
              const SizedBox(height: 12),
            ],
            FilledButton(
              onPressed: _sending ? null : _submit,
              child: Text(_sending ? 'Envoi…' : 'Envoyer la demande'),
            ),
            const SizedBox(height: 8),
            Text(
              'Le collaborateur confirme le rendez-vous. Votre demande sert '
              'aussi de preuve d\'antériorité de la mise en relation.',
              style: textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
