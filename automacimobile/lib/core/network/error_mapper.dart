import 'package:dio/dio.dart';
import 'package:fpdart/fpdart.dart';

import '../error/exceptions.dart';
import '../error/failures.dart';
import 'api_envelope.dart';

/// Traduit une [DioException] en exception technique de la couche DATA.
///
/// Toutes les *datasources* distantes partagent cette fonction : la règle
/// de traduction n'est ainsi écrite qu'une fois.
///
/// Le backend renvoie toujours `{"code", "msg", "data"}` : `msg` est un
/// message en français destiné à l'utilisateur, on l'affiche tel quel.
/// - 401 : session absente ou expirée → [UnauthorizedException] ;
/// - 422 au message générique anglais → message français ;
/// - 403 et autres : refus « métier » (rôle, quota, règle) → on garde le
///   message du serveur dans une [ServerException].
Exception mapDioError(DioException e) {
  switch (e.type) {
    case DioExceptionType.connectionError:
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.sendTimeout:
      return const NetworkException();
    default:
      final status = e.response?.statusCode;
      final message = envelopeMessage(e.response?.data);
      if (status == 401) {
        return UnauthorizedException(
          message: message ?? 'Votre session a expiré. Reconnectez-vous.',
        );
      }
      if (status == 429) {
        return ServerException(
          message: message ??
              'Trop de tentatives. Patientez quelques minutes, puis réessayez.',
          statusCode: status,
        );
      }
      if (status == 422 && _isRawValidationMessage(message)) {
        // Le rejet de validation du socle arrive en anglais : on ne le montre pas.
        return ServerException(
          message: 'Certaines informations sont invalides. Vérifiez le formulaire.',
          statusCode: status,
        );
      }
      if (status == 413) {
        return ServerException(
          message: message ?? 'Fichier trop volumineux (10 Mo maximum).',
          statusCode: status,
        );
      }
      return ServerException(
        message: message ??
            (status != null && status >= 500
                ? 'Le service est momentanément indisponible. Réessayez.'
                : 'La demande n\'a pas pu aboutir. Réessayez.'),
        statusCode: status,
      );
  }
}

/// Vrai si un 422 n'apporte aucun message exploitable : absent, ou le
/// texte anglais générique du socle (`Illegal request parameters`).
bool _isRawValidationMessage(String? message) =>
    message == null ||
    message.trim().isEmpty ||
    message.toLowerCase().contains('illegal request');

/// Exécute [action] et convertit toute exception de la couche DATA en
/// [Failure] : c'est le « filet » commun à tous les `RepositoryImpl`.
///
/// [unauthorizedMessage] personnalise le message affiché sur un 401
/// (ex. « Connectez-vous pour enregistrer un favori »).
Future<Either<Failure, T>> guardRepository<T>(
  Future<T> Function() action, {
  String? unauthorizedMessage,
}) async {
  try {
    return Right(await action());
  } on UnauthorizedException catch (e) {
    return Left(AuthFailure(unauthorizedMessage ?? e.message));
  } on NetworkException {
    return const Left(NetworkFailure());
  } on ServerException catch (e) {
    return Left(ServerFailure(e.message));
  } on CacheException catch (e) {
    return Left(CacheFailure(e.message));
  } catch (_) {
    return const Left(UnknownFailure());
  }
}
