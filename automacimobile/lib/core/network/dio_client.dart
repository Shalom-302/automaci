import 'package:dio/dio.dart';

import '../config/app_environment.dart';
import 'api_envelope.dart';
import 'auth_interceptor.dart';

/// Déballe l'enveloppe `{"code", "msg", "data"}` de chaque réponse réussie.
///
/// Grâce à lui, les *datasources* lisent `response.data` comme si le backend
/// renvoyait directement l'objet ou la liste attendus.
class EnvelopeInterceptor extends Interceptor {
  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    response.data = unwrapEnvelope(response.data);
    handler.next(response);
  }
}

/// Fabrique l'instance [Dio] unique partagée par toute l'application.
///
/// Dio est le client HTTP qui dialogue avec le backend FastAPI. On le
/// configure une seule fois (URL de base, timeouts, intercepteurs) puis
/// on l'injecte là où c'est nécessaire via Riverpod.
class DioClient {
  const DioClient._();

  /// Options communes au client principal et au client de rafraîchissement.
  static BaseOptions baseOptions() => BaseOptions(
        baseUrl: AppEnvironment.apiBaseUrl,
        connectTimeout: AppEnvironment.connectTimeout,
        receiveTimeout: AppEnvironment.receiveTimeout,
        contentType: 'application/json',
        // Tout statut >= 400 déclenchera une DioException
        // que les datasources traduiront en Exception métier.
        validateStatus: (status) => status != null && status < 400,
      );

  static Dio create(AuthInterceptor authInterceptor) {
    final dio = Dio(baseOptions());

    // L'ordre compte : l'intercepteur d'auth rejoue la requête après un 401
    // (avec CE même Dio), puis l'enveloppe est retirée de la réponse.
    authInterceptor.attach(dio);
    dio.interceptors.add(authInterceptor);
    dio.interceptors.add(EnvelopeInterceptor());

    // Hors production : trace les requêtes en console. Les corps ne sont
    // PAS tracés : ils contiennent des jetons et des numéros de téléphone.
    if (AppEnvironment.current != Environment.prod) {
      dio.interceptors.add(
        LogInterceptor(requestHeader: false, responseHeader: false),
      );
    }

    return dio;
  }
}
