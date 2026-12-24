import 'dart:convert';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/storage/secure_storage_service.dart';
import '../models/user_model.dart';

/// Source de données LOCALE : la session persistée sur l'appareil.
///
/// Elle s'appuie sur le stockage chiffré. Grâce à elle, l'utilisateur reste
/// connecté entre deux ouvertures de l'application.
abstract interface class AuthLocalDataSource {
  /// Sauvegarde les jetons + l'utilisateur après une connexion réussie.
  Future<void> cacheSession({
    required String accessToken,
    required UserModel user,
    String? refreshToken,
  });

  /// Met à jour l'utilisateur mis en cache (nom, rôles), sans toucher aux
  /// jetons.
  Future<void> cacheUser(UserModel user);

  /// Renvoie l'utilisateur mis en cache, ou `null` si aucun.
  Future<UserModel?> getCachedUser();

  /// Indique si un jeton d'accès est présent (= session a priori active).
  Future<bool> hasValidSession();

  /// Efface toute la session locale.
  Future<void> clearSession();
}

class AuthLocalDataSourceImpl implements AuthLocalDataSource {
  AuthLocalDataSourceImpl(this._storage);

  final SecureStorageService _storage;

  @override
  Future<void> cacheSession({
    required String accessToken,
    required UserModel user,
    String? refreshToken,
  }) async {
    try {
      await _storage.saveAccessToken(accessToken);
      if (refreshToken != null && refreshToken.isNotEmpty) {
        await _storage.saveRefreshToken(refreshToken);
      }
      await _writeUser(user);
    } catch (_) {
      throw const CacheException();
    }
  }

  @override
  Future<void> cacheUser(UserModel user) async {
    try {
      await _writeUser(user);
    } catch (_) {
      throw const CacheException();
    }
  }

  Future<void> _writeUser(UserModel user) {
    return _storage.write(AppConstants.cachedUserKey, jsonEncode(user.toJson()));
  }

  @override
  Future<UserModel?> getCachedUser() async {
    try {
      final raw = await _storage.read(AppConstants.cachedUserKey);
      if (raw == null || raw.isEmpty) return null;
      return UserModel.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      throw const CacheException();
    }
  }

  @override
  Future<bool> hasValidSession() async {
    final token = await _storage.readAccessToken();
    return token != null && token.isNotEmpty;
  }

  @override
  Future<void> clearSession() => _storage.clear();
}
