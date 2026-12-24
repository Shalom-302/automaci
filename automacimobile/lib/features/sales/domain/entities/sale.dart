import 'package:equatable/equatable.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../vehicles/domain/entities/vehicle.dart';

enum SaleStatus {
  ouverte('ouverte', 'Ouverte'),
  conclue('conclue', 'Conclue'),
  annulee('annulee', 'Annulée');

  const SaleStatus(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static SaleStatus fromApi(String? v) =>
      values.firstWhere((e) => e.apiValue == v, orElse: () => ouverte);
}

enum PaymentMethod {
  virement('virement', 'Virement bancaire'),
  chequeBanque('cheque_banque', 'Chèque de banque certifié'),
  sequestre('sequestre', 'Compte séquestre');

  const PaymentMethod(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static PaymentMethod fromApi(String? v) =>
      values.firstWhere((e) => e.apiValue == v, orElse: () => virement);
}

enum CommissionStatus {
  estimee('estimee', 'Estimée'),
  validee('validee', 'Validée'),
  payee('payee', 'Payée');

  const CommissionStatus(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static CommissionStatus fromApi(String? v) =>
      values.firstWhere((e) => e.apiValue == v, orElse: () => estimee);
}

/// Règles non-custodial d'une vente (le serveur reste seul juge).
class SaleRules {
  const SaleRules._();

  /// Au-delà de 5 000 000 FCFA (strictement), le séquestre est obligatoire.
  static bool requiresEscrow(int agreedPrice) =>
      agreedPrice > AppConstants.escrowThreshold;

  /// Modes de paiement proposés pour un prix convenu.
  static List<PaymentMethod> allowedMethods(int agreedPrice) =>
      requiresEscrow(agreedPrice)
          ? const [PaymentMethod.sequestre]
          : PaymentMethod.values;

  /// Message d'erreur, ou `null` si le couple prix / mode est admis.
  static String? validate(int agreedPrice, PaymentMethod method) {
    if (agreedPrice <= 0) return 'Indiquez le prix convenu.';
    if (requiresEscrow(agreedPrice) && method != PaymentMethod.sequestre) {
      return 'Au-delà de 5 000 000 FCFA, le paiement passe obligatoirement '
          'par un compte séquestre.';
    }
    return null;
  }

  /// Longueur minimale d'un numéro de pièce d'identité (même borne que le
  /// serveur).
  static const int minIdNumberLength = 3;
  static const String idNumberMessage =
      'Le numéro de pièce d\'identité compte au moins 3 caractères.';

  /// Commission du collaborateur, arrondie au franc.
  static int commission(int agreedPrice, double ratePercent) =>
      (agreedPrice * ratePercent / 100).round();
}

/// Entité métier : un dossier de cession.
class Sale extends Equatable {
  const Sale({
    required this.id,
    required this.vehicleId,
    required this.buyerId,
    required this.collaboratorId,
    required this.agreedPrice,
    required this.paymentMethod,
    required this.buyerFullName,
    required this.buyerIdNumber,
    this.status = SaleStatus.ouverte,
    this.vehicle,
    this.sellerFullName,
    this.sellerIdNumber,
    this.concludedAt,
    this.deedSha256,
    this.commissionRate = 2.5,
    this.commissionAmount = 0,
    this.commissionStatus = CommissionStatus.estimee,
    this.createdAt,
  });

  final int id;
  final int vehicleId;
  final int buyerId;
  final int collaboratorId;
  final int agreedPrice;
  final PaymentMethod paymentMethod;
  final String buyerFullName;
  final String buyerIdNumber;
  final SaleStatus status;
  final VehicleBrief? vehicle;
  final String? sellerFullName;
  final String? sellerIdNumber;
  final DateTime? concludedAt;
  final String? deedSha256;
  final double commissionRate;
  final int commissionAmount;
  final CommissionStatus commissionStatus;
  final DateTime? createdAt;

  String get vehicleTitle => vehicle?.title ?? 'Véhicule n° $vehicleId';

  bool get isOpen => status == SaleStatus.ouverte;

  /// L'acte de cession existe une fois la vente conclue.
  bool get deedAvailable => status == SaleStatus.conclue;

  @override
  List<Object?> get props => [
        id, vehicleId, buyerId, collaboratorId, agreedPrice, paymentMethod,
        buyerFullName, buyerIdNumber, status, vehicle, sellerFullName,
        sellerIdNumber, concludedAt, deedSha256, commissionRate,
        commissionAmount, commissionStatus,
      ];
}
