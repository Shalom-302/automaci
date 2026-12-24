import 'package:equatable/equatable.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../../core/utils/phone.dart';
import '../entities/auth_user.dart';
import '../entities/otp_challenge.dart';
import '../repositories/auth_repository.dart';

/// Use Case : demander un code de connexion sur WhatsApp.
///
/// Règle métier portée par le domaine : le numéro est normalisé AVANT
/// l'appel réseau. Un numéro ivoirien saisi sans indicatif reçoit `225` ;
/// un numéro international (`+33…`) est accepté tel quel pour la diaspora.
class RequestOtpUseCase implements UseCase<OtpChallenge, String> {
  const RequestOtpUseCase(this._repository);

  final AuthRepository _repository;

  @override
  Future<Either<Failure, OtpChallenge>> call(String params) async {
    final phone = normalizePhone(
      params,
      defaultCountryCode: AppConstants.defaultCountryCode,
    );
    if (phone == null) {
      return const Left(
        ValidationFailure(
          'Numéro invalide. Exemple : 07 00 00 00 00, ou +33 6 12 34 56 78 '
          'depuis l\'étranger.',
        ),
      );
    }
    return _repository.requestOtp(phone);
  }
}

/// Use Case : vérifier le code reçu et ouvrir la session.
class VerifyOtpUseCase implements UseCase<AuthUser, VerifyOtpParams> {
  const VerifyOtpUseCase(this._repository);

  final AuthRepository _repository;

  @override
  Future<Either<Failure, AuthUser>> call(VerifyOtpParams params) async {
    final code = params.code.replaceAll(RegExp(r'\s'), '');
    if (!RegExp('^\\d{${AppConstants.otpLength}}\$').hasMatch(code)) {
      return const Left(
        ValidationFailure(
          'Saisissez les ${AppConstants.otpLength} chiffres du code reçu.',
        ),
      );
    }
    return _repository.verifyOtp(phone: params.phone, code: code);
  }
}

class VerifyOtpParams extends Equatable {
  const VerifyOtpParams({required this.phone, required this.code});

  /// Numéro normalisé (celui renvoyé par la demande de code).
  final String phone;
  final String code;

  @override
  List<Object?> get props => [phone, code];
}

/// Use Case : enregistrer le nom complet (première connexion).
class UpdateFullNameUseCase implements UseCase<AuthUser, String> {
  const UpdateFullNameUseCase(this._repository);

  final AuthRepository _repository;

  @override
  Future<Either<Failure, AuthUser>> call(String params) async {
    // Espaces multiples réduits à un seul.
    final name = params.trim().split(RegExp(r'\s+')).join(' ');
    if (name.length < 2) {
      return const Left(ValidationFailure('Indiquez votre nom complet.'));
    }
    if (name.length > 120) {
      return const Left(
        ValidationFailure('Ce nom est trop long (120 caractères maximum).'),
      );
    }
    return _repository.updateFullName(name);
  }
}

/// Use Case : relire l'utilisateur sur le serveur (rôles à jour).
class RefreshUserUseCase implements UseCase<AuthUser, NoParams> {
  const RefreshUserUseCase(this._repository);

  final AuthRepository _repository;

  @override
  Future<Either<Failure, AuthUser>> call(NoParams params) {
    return _repository.refreshUser();
  }
}

/// Use Case : remplacer l'utilisateur mis en cache sur l'appareil.
class CacheUserUseCase implements UseCase<Unit, AuthUser> {
  const CacheUserUseCase(this._repository);

  final AuthRepository _repository;

  @override
  Future<Either<Failure, Unit>> call(AuthUser params) {
    return _repository.cacheUser(params);
  }
}
