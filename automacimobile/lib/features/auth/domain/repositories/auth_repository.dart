import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../entities/auth_user.dart';
import '../entities/otp_challenge.dart';

/// Contrat du dépôt d'authentification — couche DOMAIN.
///
/// Point central de la Clean Architecture : c'est le DOMAINE qui définit
/// CE DONT il a besoin (cette interface). La couche DATA fournira ensuite
/// une implémentation concrète (`AuthRepositoryImpl`).
///
/// C'est l'**inversion de dépendance** : le domaine ne connaît ni Dio, ni
/// le JSON, ni le stockage. Il ne dépend que de cette abstraction.
///
/// La connexion est SANS mot de passe : un numéro WhatsApp, puis un code
/// à usage unique reçu sur WhatsApp. Le compte est créé au premier passage.
abstract interface class AuthRepository {
  /// Demande l'envoi d'un code sur WhatsApp au numéro [phone].
  Future<Either<Failure, OtpChallenge>> requestOtp(String phone);

  /// Vérifie le [code] : ouvre la session et la persiste sur l'appareil.
  Future<Either<Failure, AuthUser>> verifyOtp({
    required String phone,
    required String code,
  });

  /// Enregistre le nom complet, puis renvoie l'utilisateur à jour.
  Future<Either<Failure, AuthUser>> updateFullName(String fullName);

  /// Relit l'utilisateur sur le serveur (`/auth/me`) : utile quand ses
  /// rôles ont changé (ex. il vient d'ouvrir son espace pro).
  Future<Either<Failure, AuthUser>> refreshUser();

  /// Remplace l'utilisateur mis en cache (ex. rôles reçus du serveur).
  Future<Either<Failure, Unit>> cacheUser(AuthUser user);

  /// Déconnecte l'utilisateur et efface la session locale.
  ///
  /// `Unit` (de fpdart) est l'équivalent fonctionnel de `void` : il permet
  /// d'avoir un `Either<Failure, Unit>` quand il n'y a rien à renvoyer.
  Future<Either<Failure, Unit>> logout();

  /// Renvoie l'utilisateur de la session enregistrée sur l'appareil.
  /// `Right(null)` signifie « aucune session » (l'utilisateur est déconnecté).
  Future<Either<Failure, AuthUser?>> getCurrentUser();
}
