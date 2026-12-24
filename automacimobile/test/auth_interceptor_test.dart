import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:automaci/core/network/auth_interceptor.dart';
import 'package:automaci/core/network/dio_client.dart';
import 'package:automaci/core/storage/secure_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Stockage en mémoire : remplace le stockage chiffré pendant les tests.
class _MemoryStorage implements SecureStorageService {
  final Map<String, String> values = {};

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<void> clear() async => values.clear();

  @override
  Future<void> saveAccessToken(String token) => write('access', token);

  @override
  Future<void> saveRefreshToken(String token) => write('refresh', token);

  @override
  Future<String?> readAccessToken() => read('access');

  @override
  Future<String?> readRefreshToken() => read('refresh');
}

/// Faux serveur : accepte uniquement le jeton d'accès [validToken].
class _FakeServer implements HttpClientAdapter {
  String validToken = 'new-access';
  bool refreshSucceeds = true;
  int refreshCalls = 0;
  int dataCalls = 0;
  String? lastRefreshCookie;

  ResponseBody _json(int status, Object body, {Map<String, List<String>>? headers}) {
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
        ...?headers,
      },
    );
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    // Laisse les requêtes concurrentes se chevaucher.
    await Future<void>.delayed(const Duration(milliseconds: 5));

    if (options.path.contains('/auth/refresh')) {
      refreshCalls++;
      lastRefreshCookie = options.headers['Cookie'] as String?;
      if (!refreshSucceeds) {
        return _json(401, {'code': 401, 'msg': 'Jeton invalide', 'data': null});
      }
      return _json(
        200,
        {
          'code': 200,
          'msg': 'Succès',
          'data': {'access_token': validToken},
        },
        headers: {
          'set-cookie': ['automaci_refresh_token=rotated-refresh; Path=/; HttpOnly'],
        },
      );
    }

    dataCalls++;
    if (options.headers['Authorization'] != 'Bearer $validToken') {
      return _json(401, {'code': 401, 'msg': 'Jeton expiré', 'data': null});
    }
    return _json(200, {
      'code': 200,
      'msg': 'Succès',
      'data': {'path': options.path},
    });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _MemoryStorage storage;
  late _FakeServer server;
  late Dio dio;
  late int expiredSignals;

  setUp(() {
    storage = _MemoryStorage()
      ..values['access'] = 'old-access'
      ..values['refresh'] = 'old-refresh';
    server = _FakeServer();
    expiredSignals = 0;

    final refreshDio = Dio(DioClient.baseOptions())..httpClientAdapter = server;
    final interceptor = AuthInterceptor(
      storage,
      refreshDio: refreshDio,
      onSessionExpired: () => expiredSignals++,
    );
    dio = Dio(DioClient.baseOptions())..httpClientAdapter = server;
    interceptor.attach(dio);
    dio.interceptors
      ..add(interceptor)
      ..add(EnvelopeInterceptor());
  });

  test('un 401 déclenche un rafraîchissement puis rejoue la requête', () async {
    final response = await dio.get<dynamic>('/items');

    expect(response.data, {'path': '/items'});
    expect(server.refreshCalls, 1);
    // Le jeton de rafraîchissement part dans l'en-tête Cookie.
    expect(server.lastRefreshCookie, 'automaci_refresh_token=old-refresh');
    // Nouveaux jetons enregistrés, dont la valeur tournée du Set-Cookie.
    expect(storage.values['access'], 'new-access');
    expect(storage.values['refresh'], 'rotated-refresh');
    expect(expiredSignals, 0);
  });

  test('plusieurs 401 simultanés ne provoquent qu\'UN rafraîchissement', () async {
    final responses = await Future.wait([
      dio.get<dynamic>('/items'),
      dio.get<dynamic>('/orders'),
      dio.get<dynamic>('/profile'),
    ]);

    expect(responses.map((r) => (r.data as Map)['path']), [
      '/items',
      '/orders',
      '/profile',
    ]);
    expect(server.refreshCalls, 1);
  });

  test('rafraîchissement refusé : session effacée et signal émis', () async {
    server.refreshSucceeds = false;

    await expectLater(
      dio.get<dynamic>('/items'),
      throwsA(
        isA<DioException>()
            .having((e) => e.response?.statusCode, 'statut', 401),
      ),
    );
    expect(storage.values, isEmpty);
    expect(expiredSignals, 1);
  });

  test('la requête n\'est rejouée qu\'une seule fois', () async {
    // Le serveur refuse aussi le nouveau jeton : pas de boucle infinie.
    server.validToken = 'never-issued';
    final refreshDio = Dio(DioClient.baseOptions())
      ..httpClientAdapter = (_FakeServer()..validToken = 'still-wrong');
    final interceptor = AuthInterceptor(storage, refreshDio: refreshDio);
    final client = Dio(DioClient.baseOptions())..httpClientAdapter = server;
    interceptor.attach(client);
    client.interceptors.add(interceptor);

    await expectLater(client.get<dynamic>('/items'), throwsA(isA<DioException>()));
    // Appel initial + un seul nouvel essai.
    expect(server.dataCalls, 2);
  });

  test('sans jeton de rafraîchissement, la session expire sans appel', () async {
    storage.values.remove('refresh');

    await expectLater(dio.get<dynamic>('/items'), throwsA(isA<DioException>()));
    expect(server.refreshCalls, 0);
    expect(expiredSignals, 1);
  });

  test('un 401 sur la vérification du code ne lance pas de rafraîchissement', () async {
    await expectLater(
      dio.post<dynamic>('/auth/whatsapp/verify-otp', data: {'code': '000000'}),
      throwsA(isA<DioException>()),
    );
    expect(server.refreshCalls, 0);
    expect(expiredSignals, 0);
  });
}
