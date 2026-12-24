import 'package:equatable/equatable.dart';

/// Représente un échec « métier », manipulé dans le DOMAINE et la PRÉSENTATION.
///
/// Différence clé avec une [Exception] :
/// - une `Exception` casse le flux d'exécution (il faut un try/catch) ;
/// - un [Failure] est une **valeur de retour normale** transportée par
///   `Either<Failure, T>`. Le code appelant DOIT le gérer explicitement,
///   ce qui rend la gestion d'erreur visible et impossible à oublier.
///
/// `sealed` (Dart 3) : la liste des sous-types est fermée. Un `switch`
/// sur un `Failure` peut donc être exhaustif et vérifié à la compilation.
sealed class Failure extends Equatable {
  const Failure(this.message);

  /// Message lisible, affichable directement à l'utilisateur.
  final String message;

  @override
  List<Object?> get props => [message];
}

/// Le serveur a répondu par une erreur (4xx / 5xx).
class ServerFailure extends Failure {
  const ServerFailure([super.message = 'Une erreur serveur est survenue.']);
}

/// Pas de connexion internet.
class NetworkFailure extends Failure {
  const NetworkFailure([
    super.message = 'Connexion impossible. Vérifiez votre réseau, puis réessayez.',
  ]);
}

/// Échec d'authentification (session absente ou expirée).
class AuthFailure extends Failure {
  const AuthFailure([
    super.message = 'Votre session a expiré. Reconnectez-vous.',
  ]);
}

/// Échec de lecture / écriture du stockage local.
class CacheFailure extends Failure {
  const CacheFailure([super.message = 'Erreur de stockage local.']);
}

/// Données saisies invalides (validation côté domaine).
class ValidationFailure extends Failure {
  const ValidationFailure([super.message = 'Données invalides.']);
}

/// Erreur non prévue : filet de sécurité.
class UnknownFailure extends Failure {
  const UnknownFailure([super.message = 'Une erreur inattendue est survenue.']);
}
