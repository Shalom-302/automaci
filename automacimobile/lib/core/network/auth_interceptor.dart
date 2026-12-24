import 'dart:async';

import 'package:dio/dio.dart';

import '../constants/api_endpoints.dart';
import '../constants/app_constants.dart';
import '../storage/secure_storage_service.dart';
import 'api_envelope.dart';
import 'dio_client.dart';

/// Extrait la nouvelle valeur du jeton de rafraîchissement des en-têtes
/// `Set-Cookie` d'une réponse (`automaci_refresh_token=<valeur>; Path=/; …`).
/// Renvoie `null` si le cookie n'y figure pas.
String? parseRefreshCookie(List<String>? setCookieHeaders) {
  if (setCookieHeaders == null) return null;
  const prefix = '${AppConstants.refreshCookieName}=';
  for (final header in setCookieHeaders) {
    for (final part in header.split(';')) {
      final trimmed = part.trim();
      if (trimmed.startsWith(prefix)) {
        var value = trimmed.substring(prefix.length);
        // Certains serveurs entourent la valeur de guillemets.
        if (value.length >= 2 && value.startsWith('"') && value.endsWith('"')) {
          value = value.substring(1, value.length - 1);
        }
        return value.isEmpty ? null : value;
      }
    }
  }
  return null;
}

/// Intercepteur d'authentification. Deux rôles :
///
/// 1. **Avant chaque requête** : ajoute `Authorization: Bearer <jeton>`.
/// 2. **Sur un 401** : le jeton d'accès a expiré. On demande un nouveau
///    jeton au backend (`POST /auth/refresh`), puis on REJOUE la requête
///    d'origine. L'utilisateur ne voit rien.
///
/// Le backend lit le jeton de rafraîchissement dans un COOKIE. Une app
/// mobile n'a pas de « pot à cookies » comme un navigateur : on garde donc
/// le jeton dans le stockage chiffré et on écrit l'en-tête `Cookie` à la
/// main. La réponse contient un cookie renouvelé (`Set-Cookie`), que l'on
/// enregistre à la place de l'ancien.
///
/// *Single-flight* : si dix requêtes reçoivent un 401 en même temps, UN
/// seul rafraîchissement part ; les autres attendent son résultat.
class AuthInterceptor extends Interceptor {
  AuthInterceptor(
    this._storage, {
    this.onSessionExpired,
    Dio? refreshDio,
  }) : _refreshDio = refreshDio ?? Dio(DioClient.baseOptions());

  final SecureStorageService _storage;

  /// Appelé quand la session ne peut plus être prolongée (reconnexion
  /// nécessaire). Le stockage local a déjà été vidé.
  final void Function()? onSessionExpired;

  /// Client SANS intercepteur, réservé à l'appel de rafraîchissement
  /// (sinon un 401 sur `/auth/refresh` relancerait un rafraîchissement…).
  final Dio _refreshDio;

  /// Le Dio principal, nécessaire pour rejouer la requête d'origine.
  Dio? _dio;

  /// Rafraîchissement en cours, partagé par toutes les requêtes en attente.
  Future<String?>? _refreshing;

  /// Marqueur posé sur une requête déjà rejouée : on ne réessaie qu'UNE fois.
  static const _retriedKey = 'automaci_retried';

  void attach(Dio dio) => _dio = dio;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final token = await _storage.readAccessToken();
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final request = err.requestOptions;
    final dio = _dio;

    final shouldRefresh = err.response?.statusCode == 401 &&
        dio != null &&
        request.extra[_retriedKey] != true &&
        !_isAuthEndpoint(request.path);
    if (!shouldRefresh) return handler.next(err);

    // Jeton avec lequel la requête est partie. S'il a changé entre-temps,
    // un autre appel a déjà rafraîchi la session : on rejoue directement.
    final sentToken = _bearerOf(request);
    final currentToken = await _storage.readAccessToken();
    String? token;
    if (currentToken != null &&
        currentToken.isNotEmpty &&
        currentToken != sentToken) {
      token = currentToken;
    } else {
      token = await _refreshOnce();
    }

    if (token == null) return handler.next(err);

    try {
      final response = await dio.fetch<dynamic>(
        request.copyWith(
          headers: {...request.headers, 'Authorization': 'Bearer $token'},
          extra: {...request.extra, _retriedKey: true},
          // Un corps multipart (`FormData`) ne se relit pas deux fois.
          data: request.data is FormData
              ? (request.data as FormData).clone()
              : request.data,
        ),
      );
      handler.resolve(response);
    } on DioException catch (e) {
      handler.next(e);
    }
  }

  /// Lance un rafraîchissement, ou se greffe sur celui déjà en cours.
  Future<String?> _refreshOnce() {
    return _refreshing ??= _refresh().whenComplete(() => _refreshing = null);
  }

  /// Demande un nouveau jeton d'accès. Renvoie `null` en cas d'échec.
  Future<String?> _refresh() async {
    final refreshToken = await _storage.readRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) {
      await _expireSession();
      return null;
    }
    final accessToken = await _storage.readAccessToken();

    try {
      final response = await _refreshDio.post<dynamic>(
        ApiEndpoints.refreshToken,
        options: Options(
          headers: {
            'Cookie': '${AppConstants.refreshCookieName}=$refreshToken',
            // Le backend relit aussi l'ancien jeton d'accès (même expiré).
            if (accessToken != null && accessToken.isNotEmpty)
              'Authorization': 'Bearer $accessToken',
          },
        ),
      );

      final data = unwrapEnvelope(response.data);
      final newAccess = data is Map ? data['access_token'] : null;
      if (newAccess is! String || newAccess.isEmpty) {
        await _expireSession();
        return null;
      }

      await _storage.saveAccessToken(newAccess);
      // Rotation : le serveur renvoie un nouveau jeton de rafraîchissement.
      // Il est lu dans le corps, à défaut dans l'en-tête `Set-Cookie`.
      final bodyRefresh = data is Map ? data['refresh_token'] : null;
      final rotated = bodyRefresh is String && bodyRefresh.isNotEmpty
          ? bodyRefresh
          : parseRefreshCookie(response.headers['set-cookie']);
      if (rotated != null) await _storage.saveRefreshToken(rotated);
      return newAccess;
    } on DioException catch (e) {
      // Refus explicite du serveur : la session est terminée. Une simple
      // coupure réseau, elle, ne doit PAS déconnecter l'utilisateur.
      final status = e.response?.statusCode;
      if (status != null && status >= 400 && status < 500) {
        await _expireSession();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _expireSession() async {
    try {
      await _storage.clear();
    } catch (_) {
      // Stockage indisponible : on signale quand même la fin de session.
    }
    onSessionExpired?.call();
  }

  /// Sur ces routes, un 401 n'est pas un jeton expiré : on ne rafraîchit pas.
  bool _isAuthEndpoint(String path) =>
      path.contains(ApiEndpoints.refreshToken) ||
      path.contains(ApiEndpoints.requestOtp) ||
      path.contains(ApiEndpoints.verifyOtp) ||
      path.contains(ApiEndpoints.logout);

  String? _bearerOf(RequestOptions request) {
    final header = request.headers['Authorization'];
    if (header is String && header.startsWith('Bearer ')) {
      return header.substring(7);
    }
    return null;
  }
}
