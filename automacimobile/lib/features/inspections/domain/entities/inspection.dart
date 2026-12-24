import 'package:equatable/equatable.dart';

import '../../../vehicles/domain/entities/vehicle.dart';
import '../../../vehicles/domain/entities/vehicle_document.dart';

enum InspectionStatus {
  commandee('commandee', 'Commandée'),
  payee('payee', 'Paiement confirmé'),
  assignee('assignee', 'Garage désigné'),
  enCours('en_cours', 'Au garage'),
  rapportDepose('rapport_depose', 'Rapport déposé'),
  certifiee('certifiee', 'Certifiée'),
  annulee('annulee', 'Annulée');

  const InspectionStatus(this.apiValue, this.label);
  final String apiValue;
  final String label;

  bool get isActive => this != certifiee && this != annulee;

  static InspectionStatus fromApi(String? v) =>
      values.firstWhere((e) => e.apiValue == v, orElse: () => commandee);
}

enum PointResult {
  ok('ok', 'Conforme'),
  aSurveiller('a_surveiller', 'À surveiller'),
  defaut('defaut', 'Défaut'),
  nonVerifie('non_verifie', 'Non vérifié');

  const PointResult(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static PointResult fromApi(String? v) =>
      values.firstWhere((e) => e.apiValue == v, orElse: () => nonVerifie);
}

/// Résultat saisi pour un point de la grille.
class PointEntry extends Equatable {
  const PointEntry({this.result = PointResult.nonVerifie, this.note});

  final PointResult result;
  final String? note;

  @override
  List<Object?> get props => [result, note];
}

class GridPoint extends Equatable {
  const GridPoint({required this.code, required this.label});

  final String code;
  final String label;

  @override
  List<Object?> get props => [code, label];
}

/// Rubrique du modèle de grille (fourni par le serveur, jamais dupliqué).
class GridSection extends Equatable {
  const GridSection({required this.key, required this.label, required this.points});

  final String key;
  final String label;
  final List<GridPoint> points;

  @override
  List<Object?> get props => [key, label, points];
}

/// Étape de la frise « suivi en direct ».
class TimelineStep extends Equatable {
  const TimelineStep({
    required this.key,
    required this.label,
    this.done = false,
    this.at,
  });

  final String key;
  final String label;
  final bool done;
  final DateTime? at;

  @override
  List<Object?> get props => [key, label, done, at];
}

/// Pièce du véhicule consultable par le garage affecté.
class MissionDocument extends Equatable {
  const MissionDocument({required this.id, required this.kind});

  final int id;
  final VehicleDocumentKind kind;

  @override
  List<Object?> get props => [id, kind];
}

/// Entité métier : une inspection Automa Check.
class Inspection extends Equatable {
  const Inspection({
    required this.id,
    required this.vehicleId,
    required this.buyerId,
    required this.price,
    this.status = InspectionStatus.commandee,
    this.vehicle,
    this.garageId,
    this.garageName,
    this.paymentReference,
    this.paidAt,
    this.assignedAt,
    this.startedAt,
    this.reportAt,
    this.certifiedAt,
    this.grid = const {},
    this.score,
    this.obdCodes = const [],
    this.realMileageKm,
    this.vinVerified = false,
    this.customsVerified = false,
    this.summary,
    this.reportSha256,
    this.hasReport = false,
    this.sections = const [],
    this.timeline = const [],
    this.documents = const [],
    this.createdAt,
  });

  final int id;
  final int vehicleId;
  final int buyerId;

  /// Forfait, en FCFA (payé hors application).
  final int price;
  final InspectionStatus status;
  final VehicleBrief? vehicle;
  final int? garageId;
  final String? garageName;
  final String? paymentReference;
  final DateTime? paidAt;
  final DateTime? assignedAt;
  final DateTime? startedAt;
  final DateTime? reportAt;
  final DateTime? certifiedAt;

  /// `{code du point: résultat}`.
  final Map<String, PointEntry> grid;
  final int? score;
  final List<String> obdCodes;
  final int? realMileageKm;
  final bool vinVerified;
  final bool customsVerified;
  final String? summary;
  final String? reportSha256;
  final bool hasReport;

  /// Note de chaque rubrique, fournie par le serveur une fois certifiée.
  final List<SectionScore> sections;
  final List<TimelineStep> timeline;
  final List<MissionDocument> documents;
  final DateTime? createdAt;

  String get vehicleTitle => vehicle?.title ?? 'Véhicule n° $vehicleId';

  bool get isCertified => status == InspectionStatus.certifiee;

  /// L'acheteur peut annuler tant que le paiement n'est pas confirmé.
  bool get canCancelByBuyer => status == InspectionStatus.commandee;

  /// Le rapport s'ouvre une fois déposé.
  bool get reportAvailable =>
      hasReport ||
      status == InspectionStatus.rapportDepose ||
      status == InspectionStatus.certifiee;

  /// L'acheteur ne lit le rapport qu'une fois l'inspection certifiée
  /// (signée par le garage) : avant, le serveur le lui refuse.
  bool get reportReadableByBuyer => status == InspectionStatus.certifiee;

  /// Le garage saisit la grille pendant ces deux états.
  bool get gridEditable =>
      status == InspectionStatus.enCours ||
      status == InspectionStatus.rapportDepose;

  Inspection copyWith({
    InspectionStatus? status,
    DateTime? startedAt,
    DateTime? reportAt,
    DateTime? certifiedAt,
    Map<String, PointEntry>? grid,
    int? score,
    List<String>? obdCodes,
    int? realMileageKm,
    bool? vinVerified,
    bool? customsVerified,
    String? summary,
    String? reportSha256,
    bool? hasReport,
    List<SectionScore>? sections,
    List<TimelineStep>? timeline,
    List<MissionDocument>? documents,
  }) =>
      Inspection(
        id: id,
        vehicleId: vehicleId,
        buyerId: buyerId,
        price: price,
        status: status ?? this.status,
        vehicle: vehicle,
        garageId: garageId,
        garageName: garageName,
        paymentReference: paymentReference,
        paidAt: paidAt,
        assignedAt: assignedAt,
        startedAt: startedAt ?? this.startedAt,
        reportAt: reportAt ?? this.reportAt,
        certifiedAt: certifiedAt ?? this.certifiedAt,
        grid: grid ?? this.grid,
        score: score ?? this.score,
        obdCodes: obdCodes ?? this.obdCodes,
        realMileageKm: realMileageKm ?? this.realMileageKm,
        vinVerified: vinVerified ?? this.vinVerified,
        customsVerified: customsVerified ?? this.customsVerified,
        summary: summary ?? this.summary,
        reportSha256: reportSha256 ?? this.reportSha256,
        hasReport: hasReport ?? this.hasReport,
        sections: sections ?? this.sections,
        timeline: timeline ?? this.timeline,
        documents: documents ?? this.documents,
        createdAt: createdAt,
      );

  @override
  List<Object?> get props => [
        id, vehicleId, buyerId, price, status, vehicle, garageId, garageName,
        paymentReference, paidAt, assignedAt, startedAt, reportAt, certifiedAt,
        grid, score, obdCodes, realMileageKm, vinVerified, customsVerified,
        summary, reportSha256, hasReport, sections, timeline, documents,
      ];
}

/// Saisie du garage envoyée à `PUT /garage/missions/{id}/grid`.
class GridSubmission extends Equatable {
  const GridSubmission({
    required this.grid,
    this.obdCodes = const [],
    this.realMileageKm,
    this.vinVerified = false,
    this.customsVerified = false,
    this.summary,
  });

  final Map<String, PointEntry> grid;
  final List<String> obdCodes;
  final int? realMileageKm;
  final bool vinVerified;
  final bool customsVerified;
  final String? summary;

  @override
  List<Object?> get props =>
      [grid, obdCodes, realMileageKm, vinVerified, customsVerified, summary];
}
