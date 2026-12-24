import 'package:fpdart/fpdart.dart';

import '../error/failures.dart';

/// Contrat commun à TOUS les Use Cases de la couche DOMAIN.
///
/// Un Use Case représente **une seule action métier** (ex : « se connecter »,
/// « passer une commande »). Il ne contient pas de logique d'UI ni de
/// logique réseau : il orchestre, point.
///
/// Paramètres de type :
/// - [Type]   : la donnée renvoyée en cas de succès.
/// - [Params] : les arguments d'entrée. Utiliser [NoParams] si aucun.
///
/// Le retour est un `Either` (fourni par le package `fpdart`) :
/// - `Left`  contient un [Failure] → l'opération a échoué ;
/// - `Right` contient la valeur [Type] → l'opération a réussi.
///
/// La méthode s'appelle `call`, ce qui permet d'invoquer un Use Case
/// comme une fonction : `await loginUseCase(params)`.
abstract interface class UseCase<Type, Params> {
  Future<Either<Failure, Type>> call(Params params);
}

/// Marqueur à passer en [Params] pour un Use Case sans argument d'entrée.
class NoParams {
  const NoParams();
}
