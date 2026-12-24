import 'package:equatable/equatable.dart';

/// Accusé d'envoi d'un code de connexion sur WhatsApp.
class OtpChallenge extends Equatable {
  const OtpChallenge({
    required this.phone,
    required this.expiresIn,
    required this.resendIn,
  });

  /// Numéro normalisé par le serveur (chiffres, indicatif compris).
  final String phone;

  /// Durée de validité du code, en secondes.
  final int expiresIn;

  /// Délai avant de pouvoir redemander un code, en secondes.
  final int resendIn;

  @override
  List<Object?> get props => [phone, expiresIn, resendIn];
}
