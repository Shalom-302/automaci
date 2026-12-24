import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/network/error_mapper.dart';
import '../models/otp_models.dart';
import '../models/user_model.dart';

/// Source de données DISTANTE : tout ce qui parle au backend FastAPI.
abstract interface class AuthRemoteDataSource {
  /// Fait envoyer un code sur WhatsApp. [phone] est déjà normalisé.
  Future<OtpChallengeModel> requestOtp(String phone);

  /// Échange le code contre une session (jetons + utilisateur).
  Future<OtpSessionModel> verifyOtp({
    required String phone,
    required String code,
  });

  Future<UserModel> getCurrentUser();

  Future<void> updateFullName(String fullName);

  Future<void> logout();
}

/// Implémentation RÉELLE : connexion sans mot de passe par WhatsApp.
///
/// L'enveloppe `{"code", "msg", "data"}` est déjà retirée par
/// l'intercepteur Dio : `response.data` contient directement `data`.
class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  AuthRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  @override
  Future<OtpChallengeModel> requestOtp(String phone) async {
    try {
      final response = await _dio.post(
        ApiEndpoints.requestOtp,
        data: {'phone': phone},
      );
      final data = response.data;
      return OtpChallengeModel.fromJson(
        data is Map ? data.cast<String, dynamic>() : const {},
        fallbackPhone: phone,
      );
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  @override
  Future<OtpSessionModel> verifyOtp({
    required String phone,
    required String code,
  }) async {
    try {
      final response = await _dio.post(
        ApiEndpoints.verifyOtp,
        data: {'phone': phone, 'code': code},
      );
      final data = response.data;
      if (data is! Map) {
        throw const ServerException(
          message: 'Réponse inattendue du serveur. Réessayez.',
        );
      }
      final session = OtpSessionModel.fromJson(data.cast<String, dynamic>());
      if (session.accessToken.isEmpty) {
        throw const ServerException(
          message: 'Connexion impossible pour le moment. Réessayez.',
        );
      }
      return session;
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  @override
  Future<UserModel> getCurrentUser() async {
    try {
      // Le jeton est ajouté automatiquement par l'AuthInterceptor.
      final response = await _dio.get(ApiEndpoints.currentUser);
      return UserModel.fromJson(
        (response.data as Map).cast<String, dynamic>(),
      );
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  @override
  Future<void> updateFullName(String fullName) async {
    try {
      await _dio.patch(
        ApiEndpoints.currentUser,
        data: {'full_name': fullName},
      );
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  @override
  Future<void> logout() async {
    try {
      await _dio.post(ApiEndpoints.logout);
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }
}
