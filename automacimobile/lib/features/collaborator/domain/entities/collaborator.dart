import 'package:equatable/equatable.dart';

import '../../../../core/domain/geo_position.dart';
import '../../../vehicles/domain/entities/vehicle.dart';

enum CollaboratorKind {
  independant('independant', 'Démarcheur indépendant'),
  parc('parc', 'Parc automobile');

  const CollaboratorKind(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static CollaboratorKind fromApi(String? v) =>
      values.firstWhere((e) => e.apiValue == v, orElse: () => independant);
}

enum KycStatus {
  enAttente('en_attente', 'En attente'),
  approuve('approuve', 'Approuvé'),
  rejete('rejete', 'Rejeté');

  const KycStatus(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static KycStatus fromApi(String? v) =>
      values.firstWhere((e) => e.apiValue == v, orElse: () => enAttente);
}

enum KycDocumentKind {
  pieceIdentite('piece_identite', 'CNI ou passeport'),
  selfie('selfie', 'Selfie'),
  rccm('rccm', 'RCCM'),
  dfe('dfe', 'DFE');

  const KycDocumentKind(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static KycDocumentKind? fromApi(String? v) {
    for (final kind in values) {
      if (kind.apiValue == v) return kind;
    }
    return null;
  }

  /// Pièces exigées selon le type de collaborateur (contrat, section 4).
  static List<KycDocumentKind> requiredFor(CollaboratorKind kind) =>
      kind == CollaboratorKind.parc
          ? const [rccm, dfe, pieceIdentite]
          : const [pieceIdentite, selfie];
}

class KycDocument extends Equatable {
  const KycDocument({required this.kind, this.uploadedAt, this.sha256 = ''});

  final KycDocumentKind kind;
  final DateTime? uploadedAt;
  final String sha256;

  @override
  List<Object?> get props => [kind, uploadedAt, sha256];
}

/// Profil collaborateur et état de sa demande (KYC).
class CollaboratorProfile extends Equatable {
  const CollaboratorProfile({
    required this.id,
    required this.kind,
    this.businessName,
    this.zone,
    this.whatsapp,
    this.kycStatus = KycStatus.enAttente,
    this.kycNote,
    this.charterAcceptedAt,
    this.documents = const [],
  });

  final int id;
  final CollaboratorKind kind;
  final String? businessName;
  final String? zone;
  final String? whatsapp;
  final KycStatus kycStatus;

  /// Motif du rejet, le cas échéant.
  final String? kycNote;
  final DateTime? charterAcceptedAt;
  final List<KycDocument> documents;

  bool has(KycDocumentKind kind) => documents.any((d) => d.kind == kind);

  List<KycDocumentKind> get missingDocuments => [
        for (final k in KycDocumentKind.requiredFor(kind))
          if (!has(k)) k,
      ];

  bool get isComplete => missingDocuments.isEmpty;

  CollaboratorProfile copyWith({
    KycStatus? kycStatus,
    List<KycDocument>? documents,
  }) =>
      CollaboratorProfile(
        id: id,
        kind: kind,
        businessName: businessName,
        zone: zone,
        whatsapp: whatsapp,
        kycStatus: kycStatus ?? this.kycStatus,
        kycNote: kycNote,
        charterAcceptedAt: charterAcceptedAt,
        documents: documents ?? this.documents,
      );

  @override
  List<Object?> get props => [
        id, kind, businessName, zone, whatsapp, kycStatus, kycNote,
        charterAcceptedAt, documents,
      ];
}

/// Chiffres de l'espace collaborateur.
class CollaboratorDashboard extends Equatable {
  const CollaboratorDashboard({
    this.vehiclesByStatus = const {},
    this.testDrivesPending = 0,
    this.salesOpen = 0,
    this.commissionEstimee = 0,
    this.commissionValidee = 0,
    this.commissionPayee = 0,
  });

  final Map<VehicleStatus, int> vehiclesByStatus;
  final int testDrivesPending;
  final int salesOpen;
  final int commissionEstimee;
  final int commissionValidee;
  final int commissionPayee;

  int get totalVehicles => vehiclesByStatus.values.fold(0, (a, b) => a + b);

  int count(VehicleStatus status) => vehiclesByStatus[status] ?? 0;

  @override
  List<Object?> get props => [
        vehiclesByStatus, testDrivesPending, salesOpen, commissionEstimee,
        commissionValidee, commissionPayee,
      ];
}

/// Valeurs du formulaire d'ajout / d'édition d'un véhicule.
class VehicleInput extends Equatable {
  const VehicleInput({
    required this.brand,
    required this.model,
    required this.year,
    required this.fuel,
    required this.transmission,
    required this.mileageKm,
    required this.price,
    required this.commune,
    required this.origin,
    this.quartier,
    this.color,
    this.description,
    this.vin,
    this.videoUrl,
    this.latitude,
    this.longitude,
  });

  final String brand;
  final String model;
  final int year;
  final FuelType fuel;
  final Transmission transmission;
  final int mileageKm;
  final int price;
  final String commune;
  final VehicleOrigin origin;
  final String? quartier;
  final String? color;
  final String? description;
  final String? vin;
  final String? videoUrl;

  /// Position de la saisie (preuve de présence), si l'appareil l'a donnée.
  final double? latitude;
  final double? longitude;

  VehicleInput withPosition(GeoPosition? position) => position == null
      ? this
      : VehicleInput(
          brand: brand,
          model: model,
          year: year,
          fuel: fuel,
          transmission: transmission,
          mileageKm: mileageKm,
          price: price,
          commune: commune,
          origin: origin,
          quartier: quartier,
          color: color,
          description: description,
          vin: vin,
          videoUrl: videoUrl,
          latitude: position.latitude,
          longitude: position.longitude,
        );

  /// Message d'erreur, ou `null` si la saisie respecte les bornes du contrat.
  String? validate({DateTime? now}) {
    final maxYear = (now ?? DateTime.now()).year + 1;
    if (brand.trim().length < 2 || model.trim().length < 2) {
      return 'Indiquez la marque et le modèle (2 caractères au minimum).';
    }
    if (year < 1980 || year > maxYear) {
      return 'Année attendue entre 1980 et $maxYear.';
    }
    if (mileageKm < 0) return 'Indiquez le kilométrage.';
    if (price <= 0) return 'Indiquez le prix demandé.';
    if (commune.trim().isEmpty) return 'Indiquez la commune.';
    final v = vin?.trim() ?? '';
    if (v.isNotEmpty && v.length != 17) {
      return 'Le numéro de châssis (VIN) compte 17 caractères.';
    }
    final video = videoUrl?.trim() ?? '';
    if (video.isNotEmpty && !video.toLowerCase().startsWith('http')) {
      return 'Le lien vidéo doit commencer par http:// ou https://.';
    }
    return null;
  }

  @override
  List<Object?> get props => [
        brand, model, year, fuel, transmission, mileageKm, price, commune,
        origin, quartier, color, description, vin, videoUrl, latitude,
        longitude,
      ];
}

/// Brouillon local du formulaire d'ajout (saisie brute, peut être incomplète).
class VehicleDraft extends Equatable {
  const VehicleDraft({
    required this.fields,
    required this.savedAt,
    this.pendingSync = false,
  });

  /// Texte de chaque champ du formulaire, par nom de champ d'API.
  final Map<String, String> fields;
  final DateTime savedAt;

  /// Vrai si l'envoi a échoué faute de réseau : à renvoyer à la réouverture.
  final bool pendingSync;

  bool get isEmpty => fields.values.every((v) => v.trim().isEmpty);

  /// Saisie brute convertie en valeurs de formulaire ; les bornes sont
  /// contrôlées ensuite par [VehicleInput.validate].
  VehicleInput toInput() {
    String text(String name) => fields[name] ?? '';
    int number(String name) =>
        int.tryParse(text(name).replaceAll(RegExp(r'\D'), '')) ?? 0;
    return VehicleInput(
      brand: text('brand'),
      model: text('model'),
      year: number('year'),
      fuel: FuelType.fromApi(fields['fuel']),
      transmission: Transmission.fromApi(fields['transmission']),
      mileageKm: text('mileage_km').trim().isEmpty ? -1 : number('mileage_km'),
      price: number('price'),
      commune: text('commune'),
      origin: VehicleOrigin.fromApi(fields['origin']),
      quartier: text('quartier'),
      color: text('color'),
      description: text('description'),
      vin: text('vin'),
      videoUrl: text('video_url'),
    );
  }

  @override
  List<Object?> get props => [fields, savedAt, pendingSync];
}
