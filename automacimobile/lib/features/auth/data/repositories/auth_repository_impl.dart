import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/network/error_mapper.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/entities/otp_challenge.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_local_data_source.dart';
import '../datasources/auth_remote_data_source.dart';
import '../models/user_model.dart';

/// Implémentation concrète du contrat [AuthRepository] — couche DATA.
///
/// Deux responsabilités :
/// 1. ORCHESTRER les sources de données (distante + locale). Exemple : à
///    la vérification du code, on appelle le serveur PUIS on met la session
///    en cache.
/// 2. TRADUIRE les exceptions techniques en [Failure] métier, via
///    `guardRepository` : c'est la frontière entre le monde « technique »
///    et le domaine « pur ».
class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl({
    required AuthRemoteDataSource remote,
    required AuthLocalDataSource local,
  })  : _remote = remote,
        _local = local;

  final AuthRemoteDataSource _remote;
  final AuthLocalDataSource _local;

  @override
  Future<Either<Failure, OtpChallenge>> requestOtp(String phone) {
    return guardRepository(() => _remote.requestOtp(phone));
  }

  @override
  Future<Either<Failure, AuthUser>> verifyOtp({
    required String phone,
    required String code,
  }) {
    return guardRepository(() async {
      final session = await _remote.verifyOtp(phone: phone, code: code);
      await _local.cacheSession(
        accessToken: session.accessToken,
        refreshToken: session.refreshToken,
        user: session.user,
      );
      return session.user;
    });
  }

  @override
  Future<Either<Failure, AuthUser>> updateFullName(String fullName) {
    return guardRepository(() async {
      await _remote.updateFullName(fullName);
      // On relit le profil : le serveur fait foi (nom, rôles).
      final user = await _remote.getCurrentUser();
      await _local.cacheUser(user);
      return user;
    });
  }

  @override
  Future<Either<Failure, AuthUser>> refreshUser() {
    return guardRepository(() async {
      final user = await _remote.getCurrentUser();
      await _local.cacheUser(user);
      return user;
    });
  }

  @override
  Future<Either<Failure, Unit>> cacheUser(AuthUser user) {
    return guardRepository(() async {
      await _local.cacheUser(UserModel.fromEntity(user));
      return unit;
    });
  }

  /// La déconnexion réussit TOUJOURS côté appareil : on prévient le serveur
  /// si possible (pour invalider le jeton), mais une coupure réseau ne doit
  /// pas empêcher l'utilisateur de se déconnecter.
  @override
  Future<Either<Failure, Unit>> logout() async {
    try {
      await _remote.logout();
    } catch (_) {
      // Sans réseau, on efface quand même la session locale.
    }
    try {
      await _local.clearSession();
      return const Right(unit);
    } catch (_) {
      return const Left(CacheFailure());
    }
  }

  @override
  Future<Either<Failure, AuthUser?>> getCurrentUser() {
    return guardRepository(() async {
      final hasSession = await _local.hasValidSession();
      if (!hasSession) return null;
      return _local.getCachedUser();
    });
  }
}
