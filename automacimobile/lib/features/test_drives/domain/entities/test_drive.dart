import 'package:equatable/equatable.dart';

import '../../../vehicles/domain/entities/vehicle.dart';

enum TestDriveKind {
  essai('essai', 'Essai routier'),
  videoWhatsapp('video_whatsapp', 'Visite vidéo WhatsApp');

  const TestDriveKind(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static TestDriveKind fromApi(String? v) =>
      values.firstWhere((e) => e.apiValue == v, orElse: () => essai);
}

enum TestDriveStatus {
  demande('demande', 'Demandé'),
  confirme('confirme', 'Confirmé'),
  effectue('effectue', 'Effectué'),
  annule('annule', 'Annulé');

  const TestDriveStatus(this.apiValue, this.label);
  final String apiValue;
  final String label;

  /// Une demande active bloque une nouvelle demande sur le même véhicule.
  bool get isActive => this == demande || this == confirme;

  static TestDriveStatus fromApi(String? v) =>
      values.firstWhere((e) => e.apiValue == v, orElse: () => demande);
}

/// Entité métier : un essai (ou une visite vidéo) demandé sur un véhicule.
class TestDrive extends Equatable {
  const TestDrive({
    required this.id,
    required this.vehicleId,
    required this.buyerId,
    required this.kind,
    required this.scheduledAt,
    this.status = TestDriveStatus.demande,
    this.vehicle,
    this.note,
    this.cancelReason,
    this.buyerName,
    this.buyerPhone,
  });

  final int id;
  final int vehicleId;
  final int buyerId;
  final TestDriveKind kind;
  final DateTime scheduledAt;
  final TestDriveStatus status;
  final VehicleBrief? vehicle;
  final String? note;
  final String? cancelReason;

  /// Renseignés seulement côté collaborateur.
  final String? buyerName;
  final String? buyerPhone;

  String get vehicleTitle => vehicle?.title ?? 'Véhicule n° $vehicleId';

  /// L'acheteur peut annuler tant que l'essai n'est pas effectué.
  bool get canCancel => status.isActive;

  TestDrive copyWith({TestDriveStatus? status, String? cancelReason}) => TestDrive(
        id: id,
        vehicleId: vehicleId,
        buyerId: buyerId,
        kind: kind,
        scheduledAt: scheduledAt,
        status: status ?? this.status,
        vehicle: vehicle,
        note: note,
        cancelReason: cancelReason ?? this.cancelReason,
        buyerName: buyerName,
        buyerPhone: buyerPhone,
      );

  @override
  List<Object?> get props => [
        id, vehicleId, buyerId, kind, scheduledAt, status, vehicle, note,
        cancelReason, buyerName, buyerPhone,
      ];
}
