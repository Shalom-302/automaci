import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../constants/app_constants.dart';

/// Accès au stockage chiffré de l'appareil (Keychain sur iOS,
/// Keystore / EncryptedSharedPreferences sur Android).
///
/// On y persiste les données sensibles — en premier lieu les jetons JWT —
/// pour qu'une session survive à la fermeture de l'application.
class SecureStorageService {
  SecureStorageService(this._storage);

  final FlutterSecureStorage _storage;

  // --- Opérations génériques ---
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  Future<String?> read(String key) => _storage.read(key: key);

  Future<void> delete(String key) => _storage.delete(key: key);

  /// Efface TOUT le stockage sécurisé (utilisé à la déconnexion).
  Future<void> clear() => _storage.deleteAll();

  // --- Raccourcis dédiés aux jetons ---
  Future<void> saveAccessToken(String token) =>
      write(AppConstants.accessTokenKey, token);

  Future<void> saveRefreshToken(String token) =>
      write(AppConstants.refreshTokenKey, token);

  Future<String?> readAccessToken() => read(AppConstants.accessTokenKey);

  Future<String?> readRefreshToken() => read(AppConstants.refreshTokenKey);
}
