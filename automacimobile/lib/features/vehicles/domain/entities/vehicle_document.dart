import 'package:equatable/equatable.dart';

import 'vehicle.dart';

/// Nature d'une pièce privée du dossier d'un véhicule.
enum VehicleDocumentKind {
  carteGrise('carte_grise', 'Carte grise'),
  douane('douane', 'Déclaration en douane'),
  visiteTechnique('visite_technique', 'Visite technique'),
  assurance('assurance', 'Assurance'),
  vinPhoto('vin_photo', 'Photo du numéro de châssis'),
  cniProprietaire('cni_proprietaire', 'Pièce du propriétaire'),
  mandat('mandat', 'Mandat de vente');

  const VehicleDocumentKind(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static VehicleDocumentKind? fromApi(String? v) {
    for (final kind in values) {
      if (kind.apiValue == v) return kind;
    }
    return null;
  }
}

/// Pièce archivée : immuable, identifiée par son empreinte SHA-256.
class VehicleDocument extends Equatable {
  const VehicleDocument({
    required this.id,
    required this.kind,
    this.sha256 = '',
    this.uploadedAt,
    this.latitude,
    this.longitude,
  });

  final int id;
  final VehicleDocumentKind kind;
  final String sha256;
  final DateTime? uploadedAt;
  final double? latitude;
  final double? longitude;

  @override
  List<Object?> get props => [id, kind, sha256, uploadedAt, latitude, longitude];
}

/// Dossier de pièces d'un véhicule et pièces encore manquantes.
class VehicleDocuments extends Equatable {
  const VehicleDocuments({this.documents = const [], this.missing = const []});

  final List<VehicleDocument> documents;
  final List<VehicleDocumentKind> missing;

  bool has(VehicleDocumentKind kind) => documents.any((d) => d.kind == kind);

  @override
  List<Object?> get props => [documents, missing];
}

/// Règle de complétude du dossier (contrat, section 4, transitions).
class DocumentChecklist {
  const DocumentChecklist._();

  static const int minPhotos = 4;

  /// Pièces exigées pour soumettre. La déclaration en douane n'est demandée
  /// que pour un véhicule importé.
  static List<VehicleDocumentKind> required(VehicleOrigin origin) => [
        VehicleDocumentKind.carteGrise,
        VehicleDocumentKind.visiteTechnique,
        VehicleDocumentKind.assurance,
        VehicleDocumentKind.vinPhoto,
        VehicleDocumentKind.cniProprietaire,
        VehicleDocumentKind.mandat,
        if (origin == VehicleOrigin.importe) VehicleDocumentKind.douane,
      ];

  static List<VehicleDocumentKind> missing(
    VehicleOrigin origin,
    Iterable<VehicleDocumentKind> present,
  ) {
    final have = present.toSet();
    return [
      for (final kind in required(origin))
        if (!have.contains(kind)) kind,
    ];
  }

  /// Vrai si le véhicule peut être soumis au contrôle.
  static bool canSubmit({
    required VehicleOrigin origin,
    required int photoCount,
    required Iterable<VehicleDocumentKind> present,
  }) =>
      photoCount >= minPhotos && missing(origin, present).isEmpty;
}
