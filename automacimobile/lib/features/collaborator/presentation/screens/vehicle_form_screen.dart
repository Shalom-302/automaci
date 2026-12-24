import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/domain/upload_file.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/files.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../../shared/widgets/ui_kit.dart';
import '../../../../shared/widgets/vehicle_photo.dart';
import '../../../vehicles/domain/entities/vehicle.dart';
import '../../../vehicles/domain/entities/vehicle_document.dart';
import '../../domain/entities/collaborator.dart';
import '../controllers/collaborator_controllers.dart';

/// M9 — Ajout / édition d'un véhicule, en trois étapes : caractéristiques,
/// photos, pièces du dossier, puis soumission au contrôle.
///
/// En création, la saisie est gardée dans un brouillon local (stockage de
/// l'appareil) : elle survit à une fermeture et à une coupure de réseau.
class VehicleFormScreen extends ConsumerStatefulWidget {
  const VehicleFormScreen({super.key, this.vehicleId});

  /// `null` = nouveau véhicule.
  final int? vehicleId;

  @override
  ConsumerState<VehicleFormScreen> createState() => _VehicleFormScreenState();
}

class _VehicleFormScreenState extends ConsumerState<VehicleFormScreen> {
  static const _textFields = [
    'model', 'year', 'mileage_km', 'price', 'quartier', 'color', 'vin',
    'video_url', 'description',
  ];

  late final Map<String, TextEditingController> _text = {
    for (final name in _textFields) name: TextEditingController(),
  };
  String? _brand;
  String? _commune;
  FuelType _fuel = FuelType.essence;
  Transmission _transmission = Transmission.automatique;
  VehicleOrigin _origin = VehicleOrigin.local;

  Vehicle? _vehicle;
  int _step = 0;
  bool _busy = false;
  bool _loaded = false;
  String? _error;
  String? _draftNotice;
  Timer? _draftTimer;

  /// Vrai si la dernière preuve est partie sans position (refus ou GPS coupé).
  bool _positionMissing = false;

  bool get _isNew => widget.vehicleId == null && _vehicle == null;
  bool get _editable => _vehicle?.status.isEditable ?? true;

  @override
  void initState() {
    super.initState();
    if (widget.vehicleId == null) {
      _loaded = true;
      _restoreDraft();
    } else {
      // Remplit le formulaire dès que la liste du collaborateur est chargée.
      ref.listenManual(
        myVehiclesProvider,
        (_, next) {
          final list = next.valueOrNull;
          if (list == null || _loaded) return;
          final vehicle = list.where((v) => v.id == widget.vehicleId).firstOrNull;
          _loaded = true;
          if (vehicle != null) _fill(vehicle);
          if (mounted) setState(() {});
        },
        fireImmediately: true,
      );
    }
  }

  @override
  void dispose() {
    _draftTimer?.cancel();
    for (final controller in _text.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _fill(Vehicle v) {
    _vehicle = v;
    _brand = v.brand;
    _commune = v.commune;
    _fuel = v.fuel;
    _transmission = v.transmission;
    _origin = v.origin;
    _text['model']!.text = v.model;
    _text['year']!.text = '${v.year}';
    _text['mileage_km']!.text = '${v.mileageKm}';
    _text['price']!.text = '${v.price}';
    _text['quartier']!.text = v.quartier ?? '';
    _text['color']!.text = v.color ?? '';
    _text['vin']!.text = v.vin ?? '';
    _text['video_url']!.text = v.videoUrl ?? '';
    _text['description']!.text = v.description ?? '';
  }

  // --- Brouillon local ---

  Map<String, String> get _fields => {
        'brand': _brand ?? '',
        'commune': _commune ?? '',
        'fuel': _fuel.apiValue,
        'transmission': _transmission.apiValue,
        'origin': _origin.apiValue,
        for (final entry in _text.entries) entry.key: entry.value.text,
      };

  Future<void> _restoreDraft() async {
    final actions = ref.read(collaboratorActionsProvider);
    // L'envoi avait échoué faute de réseau : on le retente à la réouverture
    // (ou on attend celui que l'espace collaborateur a déjà lancé).
    final sent = await actions.resendPendingDraft();
    if (!mounted) return;
    if (sent != null) {
      setState(() {
        _fill(sent);
        _step = 1;
      });
      showMessage(context, 'Votre saisie hors connexion a été envoyée.');
      return;
    }
    final draft = await actions.readDraft();
    if (!mounted || draft == null || draft.isEmpty) return;
    final f = draft.fields;
    setState(() {
      _brand = (f['brand']?.isEmpty ?? true) ? null : f['brand'];
      _commune = (f['commune']?.isEmpty ?? true) ? null : f['commune'];
      _fuel = FuelType.fromApi(f['fuel']);
      _transmission = Transmission.fromApi(f['transmission']);
      _origin = VehicleOrigin.fromApi(f['origin']);
      for (final entry in _text.entries) {
        entry.value.text = f[entry.key] ?? '';
      }
      _draftNotice = draft.pendingSync
          ? 'Saisie du ${Formatters.dateTime(draft.savedAt)} en attente de '
              'réseau : elle sera envoyée dès que possible.'
          : 'Brouillon du ${Formatters.dateTime(draft.savedAt)} repris.';
    });
  }

  void _onChanged() {
    if (_error != null) setState(() => _error = null);
    if (!_isNew) return;
    _draftTimer?.cancel();
    _draftTimer = Timer(const Duration(milliseconds: 600), () => _saveDraft());
  }

  Future<void> _saveDraft({bool pendingSync = false}) =>
      ref.read(collaboratorActionsProvider).saveDraft(
            VehicleDraft(
              fields: _fields,
              savedAt: DateTime.now(),
              pendingSync: pendingSync,
            ),
          );

  Future<void> _discardDraft() async {
    _draftTimer?.cancel();
    await ref.read(collaboratorActionsProvider).clearDraft();
    if (!mounted) return;
    setState(() {
      _brand = null;
      _commune = null;
      for (final controller in _text.values) {
        controller.clear();
      }
      _draftNotice = null;
    });
  }

  // --- Étape 1 : caractéristiques ---

  Future<void> _saveCharacteristics() async {
    FocusScope.of(context).unfocus();
    final wasNew = _isNew;
    final draft = VehicleDraft(fields: _fields, savedAt: DateTime.now());
    setState(() {
      _busy = true;
      _error = null;
    });
    final actions = ref.read(collaboratorActionsProvider);
    // Bornes vérifiées avant de solliciter la position de l'appareil.
    final invalid = draft.toInput().validate();
    final position = invalid == null ? await actions.locate() : null;
    final result = await actions.saveVehicle(
      _vehicle?.id,
      draft.toInput().withPosition(position),
    );
    if (!mounted) return;
    final failure = result.getLeft().toNullable();
    if (failure is NetworkFailure && wasNew) {
      _draftTimer?.cancel();
      await _saveDraft(pendingSync: true);
    }
    final saved = result.toNullable();
    if (saved != null && wasNew) {
      _draftTimer?.cancel();
      await actions.clearDraft();
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (saved != null) {
        _vehicle = saved;
        _draftNotice = null;
        _positionMissing = position == null;
        _step = 1;
      } else {
        _error = failure is NetworkFailure && wasNew
            ? 'Hors connexion : votre saisie est conservée sur ce téléphone '
                'et sera envoyée dès votre retour dans l\'espace collaborateur.'
            : failure?.message;
      }
    });
  }

  // --- Étape 2 : photos ---

  Future<void> _addPhoto() async {
    final vehicle = _vehicle;
    if (vehicle == null) return;
    final file = await pickUpload(extensions: imageExtensions);
    if (file == null || !mounted) return;
    setState(() => _busy = true);
    final result = await ref.read(collaboratorActionsProvider).addPhoto(vehicle, file);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _vehicle = result.toNullable() ?? _vehicle;
    });
    result.match((f) => showMessage(context, f.message), (_) {});
  }

  Future<void> _removePhoto(String key) async {
    final vehicle = _vehicle;
    if (vehicle == null) return;
    setState(() => _busy = true);
    final result =
        await ref.read(collaboratorActionsProvider).removePhoto(vehicle.id, key);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _vehicle = result.toNullable() ?? _vehicle;
    });
    result.match((f) => showMessage(context, f.message), (_) {});
  }

  // --- Étape 3 : pièces et soumission ---

  Future<void> _addDocument(VehicleDocumentKind kind) async {
    final vehicle = _vehicle;
    if (vehicle == null) return;
    final file = await pickUpload(extensions: UploadFile.documentExtensions);
    if (file == null || !mounted) return;
    setState(() => _busy = true);
    final actions = ref.read(collaboratorActionsProvider);
    final position = await actions.locate();
    final result =
        await actions.uploadDocument(vehicle.id, kind, file, position: position);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result.isRight()) _positionMissing = position == null;
    });
    showMessage(
      context,
      result.match(
        (f) => f.message,
        (_) => position == null
            ? '${kind.label} : pièce archivée, sans position.'
            : '${kind.label} : pièce archivée avec sa position.',
      ),
    );
  }

  Future<void> _submit(VehicleDocuments documents) async {
    final vehicle = _vehicle;
    if (vehicle == null) return;
    setState(() => _busy = true);
    final result =
        await ref.read(collaboratorActionsProvider).submit(vehicle, documents);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _vehicle = result.toNullable() ?? _vehicle;
    });
    result.match(
      (f) => showMessage(context, f.message),
      (_) {
        showMessage(context, 'Véhicule soumis : le dossier part au contrôle.');
        Navigator.of(context).maybePop();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final vehicle = _vehicle;
    final title = widget.vehicleId == null && vehicle == null
        ? 'Nouveau véhicule'
        : vehicle?.title ?? 'Véhicule';

    Widget body;
    if (!_loaded) {
      body = ref.watch(myVehiclesProvider).maybeWhen(
            error: (error, _) => ErrorView(
              error: error,
              onRetry: () => ref.invalidate(myVehiclesProvider),
            ),
            orElse: () => const LoadingSpinner(),
          );
    } else if (widget.vehicleId != null && vehicle == null) {
      body = const Center(
        child: EmptyState(
          icon: Icons.search_off_rounded,
          title: 'Véhicule introuvable',
          message: 'Ce véhicule n\'existe plus ou ne vous appartient pas.',
        ),
      );
    } else {
      body = Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                const ButtonSegment(value: 0, label: Text('1. Fiche')),
                ButtonSegment(
                  value: 1,
                  label: const Text('2. Photos'),
                  enabled: vehicle != null,
                ),
                ButtonSegment(
                  value: 2,
                  label: const Text('3. Pièces'),
                  enabled: vehicle != null,
                ),
              ],
              selected: {_step},
              onSelectionChanged: (s) => setState(() => _step = s.first),
            ),
          ),
          if (_busy) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                if (vehicle != null && vehicle.status == VehicleStatus.rejete) ...[
                  InfoBanner(
                    'À corriger : ${vehicle.reviewNote ?? 'voir la note de l\'équipe.'}',
                    tone: Tone.danger,
                    icon: Icons.error_outline,
                  ),
                  const SizedBox(height: 12),
                ],
                if (!_editable) ...[
                  InfoBanner(
                    'Statut « ${vehicle!.status.label} » : le véhicule n\'est '
                    'modifiable qu\'en brouillon ou à corriger.',
                  ),
                  const SizedBox(height: 12),
                ],
                if (_positionMissing && _step != 0) ...[
                  Row(
                    children: [
                      const Icon(
                        Icons.location_off_outlined,
                        size: 16,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Position non jointe : autorisez la localisation '
                          'pour l\'ajouter à vos prochaines pièces.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                ...switch (_step) {
                  0 => _characteristics(context),
                  1 => _photos(context, vehicle!),
                  _ => _documents(context, vehicle!),
                },
              ],
            ),
          ),
        ],
      );
    }

    return Scaffold(appBar: AppBar(title: Text(title)), body: body);
  }

  List<Widget> _characteristics(BuildContext context) {
    Widget field(
      String name,
      String label, {
      bool digits = false,
      String? suffix,
      String? hint,
      int maxLines = 1,
      int? maxLength,
      TextCapitalization caps = TextCapitalization.none,
    }) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            controller: _text[name],
            enabled: _editable,
            keyboardType: digits ? TextInputType.number : null,
            inputFormatters:
                digits ? [FilteringTextInputFormatter.digitsOnly] : null,
            textCapitalization: caps,
            maxLines: maxLines,
            maxLength: maxLength,
            onChanged: (_) => _onChanged(),
            decoration: InputDecoration(
              labelText: label,
              suffixText: suffix,
              hintText: hint,
              counterText: '',
            ),
          ),
        );

    Widget choice<T>(String label, List<T> values, T current, String Function(T) text,
            void Function(T) onPick) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  for (final value in values)
                    ChoiceChip(
                      label: Text(text(value)),
                      selected: value == current,
                      onSelected: _editable
                          ? (_) {
                              setState(() => onPick(value));
                              _onChanged();
                            }
                          : null,
                    ),
                ],
              ),
            ],
          ),
        );

    final brands = {...AppConstants.brands, if (_brand != null) _brand!};
    final communes = {...AppConstants.communes, if (_commune != null) _commune!};

    return [
      if (_draftNotice != null) ...[
        Row(
          children: [
            Expanded(
              child: InfoBanner(_draftNotice!, icon: Icons.save_outlined),
            ),
            IconButton(
              tooltip: 'Effacer le brouillon',
              onPressed: _discardDraft,
              icon: const Icon(Icons.delete_outline_rounded),
            ),
          ],
        ),
        const SizedBox(height: 12),
      ],
      DropdownButtonFormField<String>(
        value: _brand,
        decoration: const InputDecoration(labelText: 'Marque'),
        items: [
          for (final brand in brands)
            DropdownMenuItem(value: brand, child: Text(brand)),
        ],
        onChanged: _editable
            ? (v) {
                setState(() => _brand = v);
                _onChanged();
              }
            : null,
      ),
      const SizedBox(height: 12),
      field('model', 'Modèle', caps: TextCapitalization.words),
      field('year', 'Année', digits: true, maxLength: 4),
      field('mileage_km', 'Kilométrage', digits: true, suffix: 'km'),
      field('price', 'Prix demandé', digits: true, suffix: 'FCFA'),
      choice<FuelType>('Carburant', FuelType.values, _fuel, (f) => f.label,
          (f) => _fuel = f),
      choice<Transmission>('Boîte de vitesses', Transmission.values, _transmission,
          (t) => t.label, (t) => _transmission = t),
      choice<VehicleOrigin>('Origine', VehicleOrigin.values, _origin,
          (o) => o.label, (o) => _origin = o),
      if (_origin == VehicleOrigin.importe)
        const Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: InfoBanner(
            'Véhicule importé : la déclaration en douane sera demandée à '
            'l\'étape des pièces.',
          ),
        ),
      DropdownButtonFormField<String>(
        value: _commune,
        decoration: const InputDecoration(labelText: 'Commune'),
        items: [
          for (final commune in communes)
            DropdownMenuItem(value: commune, child: Text(commune)),
        ],
        onChanged: _editable
            ? (v) {
                setState(() => _commune = v);
                _onChanged();
              }
            : null,
      ),
      const SizedBox(height: 12),
      field('quartier', 'Quartier (facultatif)', caps: TextCapitalization.words),
      field('color', 'Couleur (facultatif)', caps: TextCapitalization.sentences),
      field(
        'vin',
        'N° de châssis / VIN (facultatif)',
        hint: '17 caractères',
        maxLength: 17,
        caps: TextCapitalization.characters,
      ),
      field(
        'video_url',
        'Lien vidéo moteur tournant (facultatif)',
        hint: 'https://…',
      ),
      field('description', 'Description (facultatif)', maxLines: 4, maxLength: 1500),
      if (_error != null) ...[
        InfoBanner(_error!, tone: Tone.danger, icon: Icons.error_outline),
        const SizedBox(height: 12),
      ],
      if (_editable)
        FilledButton(
          onPressed: _busy ? null : _saveCharacteristics,
          child: Text(_busy ? 'Enregistrement…' : 'Enregistrer et continuer'),
        ),
      if (_isNew) ...[
        const SizedBox(height: 8),
        Text(
          'Votre saisie est gardée en brouillon sur ce téléphone, même sans '
          'réseau.',
          style: Theme.of(context).textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
    ];
  }

  List<Widget> _photos(BuildContext context, Vehicle vehicle) {
    final textTheme = Theme.of(context).textTheme;
    final count = vehicle.photos.length;
    final enough = count >= AppConstants.minVehiclePhotos;
    return [
      InfoBanner(
        'Prises attendues : les 4 angles (avant, arrière, deux côtés), le '
        'tableau de bord contact mis, le moteur, les pneus. '
        '${AppConstants.minVehiclePhotos} photos au minimum, '
        '${AppConstants.maxVehiclePhotos} au maximum.',
        icon: Icons.photo_camera_outlined,
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          StatusPill(
            '$count / ${AppConstants.maxVehiclePhotos} photos',
            tone: enough ? Tone.success : Tone.pending,
            icon: enough ? Icons.check_rounded : Icons.hourglass_empty_rounded,
          ),
          const Spacer(),
          if (_editable && count < AppConstants.maxVehiclePhotos)
            FilledButton.tonalIcon(
              onPressed: _busy ? null : _addPhoto,
              icon: const Icon(Icons.add_a_photo_outlined),
              label: const Text('Ajouter'),
            ),
        ],
      ),
      const SizedBox(height: 12),
      if (count == 0)
        const EmptyState(
          icon: Icons.photo_library_outlined,
          title: 'Aucune photo',
          message: 'Les acheteurs regardent d\'abord les photos : soignez la '
              'lumière et montrez le véhicule en entier.',
        )
      else
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          children: [
            for (final (index, key) in vehicle.photos.indexed)
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    VehiclePhoto(photoKey: key, iconSize: 28),
                    Positioned(
                      left: 6,
                      bottom: 4,
                      child: Text('${index + 1}', style: textTheme.bodySmall),
                    ),
                    if (_editable)
                      Positioned(
                        right: 0,
                        top: 0,
                        child: IconButton(
                          tooltip: 'Retirer la photo',
                          visualDensity: VisualDensity.compact,
                          onPressed: _busy ? null : () => _removePhoto(key),
                          icon: const Icon(Icons.cancel_rounded),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      const SizedBox(height: 16),
      OutlinedButton(
        onPressed: () => setState(() => _step = 2),
        child: const Text('Continuer vers les pièces'),
      ),
    ];
  }

  List<Widget> _documents(BuildContext context, Vehicle vehicle) {
    final textTheme = Theme.of(context).textTheme;
    final documents = ref.watch(vehicleDocumentsProvider(vehicle.id));
    return [
      const InfoBanner(
        'Chaque pièce est archivée de façon privée avec son empreinte SHA-256 '
        'et son horodatage. Une pièce archivée ne se modifie pas : une '
        'correction est une nouvelle pièce. La position de l\'appareil est '
        'jointe si vous l\'autorisez.',
        icon: Icons.lock_outline_rounded,
      ),
      const SizedBox(height: 12),
      documents.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(24),
          child: LoadingSpinner(),
        ),
        error: (error, _) => ErrorView(
          error: error,
          onRetry: () => ref.invalidate(vehicleDocumentsProvider(vehicle.id)),
        ),
        data: (docs) {
          final required = DocumentChecklist.required(vehicle.origin);
          final missing = DocumentChecklist.missing(
            vehicle.origin,
            docs.documents.map((d) => d.kind),
          );
          final photosOk = vehicle.photos.length >= DocumentChecklist.minPhotos;
          final ready = missing.isEmpty && photosOk;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final kind in required)
                Builder(
                  builder: (context) {
                    final latest =
                        docs.documents.where((d) => d.kind == kind).lastOrNull;
                    final done = latest != null;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: SectionCard(
                        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                        child: Row(
                          children: [
                            Icon(
                              done
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              color:
                                  done ? AppColors.emerald : AppColors.textSecondary,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(kind.label, style: textTheme.titleSmall),
                                  Text(
                                    done
                                        ? 'Fait · ${abbreviateHash(latest.sha256)}'
                                        : 'Manquant',
                                    style: textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            if (_editable)
                              TextButton(
                                onPressed: _busy ? null : () => _addDocument(kind),
                                child: Text(done ? 'Nouvelle pièce' : 'Ajouter'),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              const SizedBox(height: 6),
              if (_editable) ...[
                if (!ready)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: InfoBanner(
                      [
                        if (!photosOk)
                          'Photos : ${vehicle.photos.length} sur '
                              '${DocumentChecklist.minPhotos} nécessaires.',
                        if (missing.isNotEmpty)
                          'Pièces manquantes : '
                              '${missing.map((k) => k.label).join(', ')}.',
                      ].join(' '),
                      tone: Tone.pending,
                    ),
                  ),
                FilledButton.icon(
                  onPressed: _busy || !ready ? null : () => _submit(docs),
                  icon: const Icon(Icons.send_rounded),
                  label: const Text('Soumettre au contrôle'),
                ),
                const SizedBox(height: 8),
                Text(
                  'L\'équipe AutomaCI vérifie la lisibilité et la complétude du '
                  'dossier, jamais l\'état mécanique.',
                  style: textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          );
        },
      ),
    ];
  }
}
