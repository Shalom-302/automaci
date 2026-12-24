import 'package:equatable/equatable.dart';

import '../../domain/entities/auth_user.dart';

/// Statut global de la session d'authentification.
enum AuthStatus {
  /// État initial : on ne sait pas encore (vérification en cours).
  unknown,

  /// Un utilisateur est connecté.
  authenticated,

  /// Aucun utilisateur connecté.
  unauthenticated,
}

/// État observable de l'authentification.
///
/// C'est une classe **immuable** : on ne modifie jamais un `AuthState`
/// existant, on en crée un nouveau via [copyWith]. Cette immuabilité est ce
/// qui permet à Riverpod de comparer ancien/nouvel état et de ne reconstruire
/// l'UI que si quelque chose a réellement changé.
class AuthState extends Equatable {
  const AuthState({
    this.status = AuthStatus.unknown,
    this.user,
    this.isSubmitting = false,
    this.errorMessage,
  });

  /// Statut de la session.
  final AuthStatus status;

  /// L'utilisateur connecté (`null` si déconnecté).
  final AuthUser? user;

  /// `true` pendant un appel réseau (envoi du code, vérification, nom).
  final bool isSubmitting;

  /// Message d'erreur de la dernière tentative (`null` si aucune erreur).
  final String? errorMessage;

  /// Connecté, mais le nom complet manque encore (première connexion) :
  /// le routeur garde alors l'utilisateur sur l'étape « Votre nom complet ».
  bool get needsProfile =>
      status == AuthStatus.authenticated && (user?.needsProfile ?? false);

  /// Renvoie une COPIE de l'état avec uniquement les champs fournis modifiés.
  ///
  /// `clearError` force la remise à `null` du message d'erreur (impossible
  /// à exprimer autrement, car `errorMessage: null` est indistinguable
  /// de « ne pas changer ce champ »).
  AuthState copyWith({
    AuthStatus? status,
    AuthUser? user,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [status, user, isSubmitting, errorMessage];
}
