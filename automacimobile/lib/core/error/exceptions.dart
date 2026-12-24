/// Exceptions techniques levées dans la couche DATA (les *datasources*).
///
/// Règle d'or : une [Exception] ne doit JAMAIS remonter telle quelle
/// jusqu'à l'interface utilisateur. C'est le `RepositoryImpl` qui les
/// attrape et les traduit en [Failure] (voir `failures.dart`).
library;

/// Erreur renvoyée par le serveur (statuts HTTP 4xx / 5xx).
class ServerException implements Exception {
  const ServerException({this.message = 'Erreur serveur', this.statusCode});

  final String message;
  final int? statusCode;
}

/// Absence de connexion internet ou délai d'attente dépassé.
class NetworkException implements Exception {
  const NetworkException({this.message = 'Pas de connexion internet'});

  final String message;
}

/// Session absente ou jeton (token) expiré — HTTP 401.
class UnauthorizedException implements Exception {
  const UnauthorizedException({this.message = 'Non autorisé'});

  final String message;
}

/// Erreur de lecture / écriture du stockage local de l'appareil.
class CacheException implements Exception {
  const CacheException({this.message = 'Erreur de stockage local'});

  final String message;
}
