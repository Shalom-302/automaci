import '../../domain/entities/otp_challenge.dart';
import 'user_model.dart';

int _int(dynamic value, int fallback) =>
    value is num ? value.round() : fallback;

/// Modèle DATA de la réponse de `POST /auth/whatsapp/request-otp`.
class OtpChallengeModel extends OtpChallenge {
  const OtpChallengeModel({
    required super.phone,
    required super.expiresIn,
    required super.resendIn,
  });

  /// [fallbackPhone] : numéro envoyé, utilisé si le serveur ne le répète pas.
  factory OtpChallengeModel.fromJson(
    Map<String, dynamic> json, {
    required String fallbackPhone,
  }) {
    final phone = (json['phone'] ?? '').toString();
    return OtpChallengeModel(
      phone: phone.isEmpty ? fallbackPhone : phone,
      expiresIn: _int(json['expires_in'], 600),
      resendIn: _int(json['resend_in'], 60),
    );
  }
}

/// Modèle DATA de la réponse de `POST /auth/whatsapp/verify-otp` : les
/// jetons de session et l'utilisateur.
class OtpSessionModel {
  const OtpSessionModel({
    required this.accessToken,
    required this.user,
    this.refreshToken,
  });

  /// Jeton d'accès (courte durée), envoyé dans `Authorization: Bearer …`.
  final String accessToken;

  /// Jeton de rafraîchissement (longue durée). Le navigateur le reçoit dans
  /// un cookie ; l'app mobile le lit dans le corps de la réponse.
  final String? refreshToken;

  final UserModel user;

  factory OtpSessionModel.fromJson(Map<String, dynamic> json) {
    final user = (json['user'] as Map?)?.cast<String, dynamic>() ?? const {};
    final refresh = json['refresh_token'];
    return OtpSessionModel(
      accessToken: (json['access_token'] ?? '').toString(),
      refreshToken: refresh is String && refresh.isNotEmpty ? refresh : null,
      user: UserModel.fromJson(user),
    );
  }
}
