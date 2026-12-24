import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/auth_user.dart';
import '../repositories/auth_repository.dart';

/// Use Case : récupérer l'utilisateur de la session en cours.
///
/// Appelé au démarrage de l'application pour décider si l'on affiche
/// l'écran d'accueil (non connecté) ou directement le contenu (connecté).
class GetCurrentUserUseCase implements UseCase<AuthUser?, NoParams> {
  const GetCurrentUserUseCase(this._repository);

  final AuthRepository _repository;

  @override
  Future<Either<Failure, AuthUser?>> call(NoParams params) {
    return _repository.getCurrentUser();
  }
}
