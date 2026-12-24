import 'package:equatable/equatable.dart';

/// Carburant (valeurs d'API du contrat, section 3).
enum FuelType {
  essence('essence', 'Essence'),
  diesel('diesel', 'Diesel'),
  hybride('hybride', 'Hybride'),
  electrique('electrique', 'Électrique');

  const FuelType(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static FuelType fromApi(String? v) =>
      values.firstWhere((e) => e.apiValue == v, orElse: () => essence);
}

enum Transmission {
  automatique('automatique', 'Automatique'),
  manuelle('manuelle', 'Manuelle');

  const Transmission(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static Transmission fromApi(String? v) =>
      values.firstWhere((e) => e.apiValue == v, orElse: () => automatique);
}

enum VehicleOrigin {
  local('local', 'Vendu en Côte d\'Ivoire'),
  importe('importe', 'Importé');

  const VehicleOrigin(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static VehicleOrigin fromApi(String? v) =>
      values.firstWhere((e) => e.apiValue == v, orElse: () => local);
}

enum VehicleStatus {
  brouillon('brouillon', 'Brouillon'),
  soumis('soumis', 'En contrôle'),
  complet('complet', 'Dossier complet'),
  publie('publie', 'Publié'),
  rejete('rejete', 'À corriger'),
  vendu('vendu', 'Vendu');

  const VehicleStatus(this.apiValue, this.label);
  final String apiValue;
  final String label;

  /// Le propriétaire ne modifie son véhicule qu'en brouillon ou à corriger.
  bool get isEditable => this == brouillon || this == rejete;

  static VehicleStatus fromApi(String? v) =>
      values.firstWhere((e) => e.apiValue == v, orElse: () => brouillon);
}

/// Annonceur d'un véhicule (collaborateur), tel que renvoyé dans le détail.
class VehicleOwner extends Equatable {
  const VehicleOwner({
    required this.id,
    required this.fullName,
    this.businessName,
    this.whatsapp,
    this.kycStatus = 'en_attente',
  });

  final int id;
  final String fullName;
  final String? businessName;
  final String? whatsapp;
  final String kycStatus;

  String get displayName =>
      (businessName?.trim().isNotEmpty ?? false) ? businessName! : fullName;

  bool get isKycApproved => kycStatus == 'approuve';

  @override
  List<Object?> get props => [id, fullName, businessName, whatsapp, kycStatus];
}

/// Note d'une rubrique de la grille (résumé public d'une inspection).
class SectionScore extends Equatable {
  const SectionScore({required this.key, required this.label, required this.score});

  final String key;
  final String label;
  final int score;

  @override
  List<Object?> get props => [key, label, score];
}

/// Résumé PUBLIC de la dernière inspection certifiée d'un véhicule.
class InspectionSummary extends Equatable {
  const InspectionSummary({
    required this.score,
    required this.garage,
    this.date,
    this.vinVerified = false,
    this.customsVerified = false,
    this.reportSha256,
    this.sections = const [],
  });

  final int score;
  final String garage;
  final DateTime? date;
  final bool vinVerified;
  final bool customsVerified;
  final String? reportSha256;
  final List<SectionScore> sections;

  @override
  List<Object?> get props =>
      [score, garage, date, vinVerified, customsVerified, reportSha256, sections];
}

/// Entité métier : un véhicule.
class Vehicle extends Equatable {
  const Vehicle({
    required this.id,
    required this.ownerId,
    required this.brand,
    required this.model,
    required this.year,
    required this.fuel,
    required this.transmission,
    required this.mileageKm,
    required this.price,
    required this.commune,
    this.quartier,
    this.origin = VehicleOrigin.local,
    this.color,
    this.description,
    this.vin,
    this.photos = const [],
    this.videoUrl,
    this.latitude,
    this.longitude,
    this.status = VehicleStatus.brouillon,
    this.reviewNote,
    this.publishedAt,
    this.isFeatured = false,
    this.inspectionScore,
    this.inspectedBy,
    this.inspectedAt,
    this.vinVerified = false,
    this.customsVerified = false,
    this.owner,
    this.isFavorite = false,
    this.inspection,
  });

  final int id;
  final int ownerId;
  final String brand;
  final String model;
  final int year;
  final FuelType fuel;
  final Transmission transmission;
  final int mileageKm;

  /// Prix demandé, en FCFA.
  final int price;
  final String commune;
  final String? quartier;
  final VehicleOrigin origin;
  final String? color;
  final String? description;
  final String? vin;

  /// Clés publiques des photos (à passer par `/media/...`). Peut être vide.
  final List<String> photos;
  final String? videoUrl;
  final double? latitude;
  final double? longitude;
  final VehicleStatus status;
  final String? reviewNote;
  final DateTime? publishedAt;

  /// « Top Parc », posé par l'administration.
  final bool isFeatured;

  // Champs dénormalisés de la dernière inspection certifiée.
  final int? inspectionScore;
  final String? inspectedBy;
  final DateTime? inspectedAt;
  final bool vinVerified;
  final bool customsVerified;

  final VehicleOwner? owner;
  final bool isFavorite;
  final InspectionSummary? inspection;

  /// Seul un garage agréé produit un score : pas de score, pas de badge.
  bool get isInspected => inspectionScore != null;

  String get title => '$brand $model $year';

  String get place =>
      (quartier?.trim().isNotEmpty ?? false) ? '$quartier, $commune' : commune;

  bool get isImported => origin == VehicleOrigin.importe;

  String? get firstPhoto => photos.isEmpty ? null : photos.first;

  Vehicle copyWith({
    String? brand,
    String? model,
    int? year,
    FuelType? fuel,
    Transmission? transmission,
    int? mileageKm,
    int? price,
    String? commune,
    String? quartier,
    VehicleOrigin? origin,
    String? color,
    String? description,
    String? vin,
    List<String>? photos,
    String? videoUrl,
    VehicleStatus? status,
    String? reviewNote,
    int? inspectionScore,
    String? inspectedBy,
    DateTime? inspectedAt,
    bool? vinVerified,
    bool? customsVerified,
    VehicleOwner? owner,
    bool? isFavorite,
    InspectionSummary? inspection,
  }) {
    return Vehicle(
      id: id,
      ownerId: ownerId,
      brand: brand ?? this.brand,
      model: model ?? this.model,
      year: year ?? this.year,
      fuel: fuel ?? this.fuel,
      transmission: transmission ?? this.transmission,
      mileageKm: mileageKm ?? this.mileageKm,
      price: price ?? this.price,
      commune: commune ?? this.commune,
      quartier: quartier ?? this.quartier,
      origin: origin ?? this.origin,
      color: color ?? this.color,
      description: description ?? this.description,
      vin: vin ?? this.vin,
      photos: photos ?? this.photos,
      videoUrl: videoUrl ?? this.videoUrl,
      latitude: latitude,
      longitude: longitude,
      status: status ?? this.status,
      reviewNote: reviewNote ?? this.reviewNote,
      publishedAt: publishedAt,
      isFeatured: isFeatured,
      inspectionScore: inspectionScore ?? this.inspectionScore,
      inspectedBy: inspectedBy ?? this.inspectedBy,
      inspectedAt: inspectedAt ?? this.inspectedAt,
      vinVerified: vinVerified ?? this.vinVerified,
      customsVerified: customsVerified ?? this.customsVerified,
      owner: owner ?? this.owner,
      isFavorite: isFavorite ?? this.isFavorite,
      inspection: inspection ?? this.inspection,
    );
  }

  @override
  List<Object?> get props => [
        id, ownerId, brand, model, year, fuel, transmission, mileageKm, price,
        commune, quartier, origin, color, description, vin, photos, videoUrl,
        status, reviewNote, isFeatured, inspectionScore, inspectedBy,
        inspectedAt, vinVerified, customsVerified, owner, isFavorite, inspection,
      ];
}

/// Véhicule « résumé » joint à un essai, une inspection ou une vente.
class VehicleBrief extends Equatable {
  const VehicleBrief({
    required this.id,
    required this.title,
    this.commune = '',
    this.price,
    this.photo,
    this.vin,
  });

  factory VehicleBrief.of(Vehicle v) => VehicleBrief(
        id: v.id,
        title: v.title,
        commune: v.commune,
        price: v.price,
        photo: v.firstPhoto,
        vin: v.vin,
      );

  final int id;
  final String title;
  final String commune;
  final int? price;
  final String? photo;
  final String? vin;

  @override
  List<Object?> get props => [id, title, commune, price, photo, vin];
}
