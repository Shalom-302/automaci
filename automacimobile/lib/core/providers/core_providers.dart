import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../network/auth_interceptor.dart';
import '../network/dio_client.dart';
import '../storage/secure_storage_service.dart';

/// Providers de l'infrastructure transverse (réseau, stockage).
///
/// Un `Provider` Riverpod = une « recette » pour fabriquer un objet et le
/// rendre injectable. C'est notre conteneur d'injection de dépendances :
/// pas besoin d'un package séparé comme get_it.

/// Plugin de stockage chiffré (bas niveau).
final flutterSecureStorageProvider = Provider<FlutterSecureStorage>((ref) {
  return const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
});

/// Service applicatif construit par-dessus le stockage chiffré.
final secureStorageServiceProvider = Provider<SecureStorageService>((ref) {
  return SecureStorageService(ref.watch(flutterSecureStorageProvider));
});

/// Signal « la session a expiré » : un simple compteur incrémenté par
/// l'intercepteur réseau quand le jeton ne peut plus être renouvelé.
/// Le contrôleur d'authentification l'écoute et renvoie vers la connexion.
final sessionExpiredSignalProvider = StateProvider<int>((ref) => 0);

/// Instance Dio partagée, déjà équipée de l'intercepteur d'authentification.
final dioProvider = Provider<Dio>((ref) {
  final interceptor = AuthInterceptor(
    ref.watch(secureStorageServiceProvider),
    onSessionExpired: () =>
        ref.read(sessionExpiredSignalProvider.notifier).state++,
  );
  return DioClient.create(interceptor);
});
