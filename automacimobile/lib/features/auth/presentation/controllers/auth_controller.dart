import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/core_providers.dart';
import '../../../../core/usecase/usecase.dart';
import '../../domain/entities/otp_challenge.dart';
import '../../domain/usecases/otp_usecases.dart';
import '../providers/auth_providers.dart';
import 'auth_state.dart';

/// Contrôleur de session = le « ViewModel » de l'authentification.
///
/// Un [Notifier] Riverpod expose un état immuable ([AuthState]) et le
/// remplace via `state = ...`. Tout widget qui « écoute » ce provider se
/// reconstruit automatiquement à chaque changement d'état.
///
/// Le contrôleur ne fait JAMAIS d'appel réseau directement : il délègue
/// aux Use Cases. Il ne fait que convertir des actions de l'UI en
/// changements d'état.
class AuthController extends Notifier<AuthState> {
  /// Appelé une seule fois, à la création du provider.
  @override
  AuthState build() {
    // La couche réseau signale ici qu'une session ne peut plus être
    // prolongée : on bascule vers l'écran de connexion.
    ref.listen<int>(sessionExpiredSignalProvider, (_, __) {
      if (state.status == AuthStatus.authenticated) {
        state = const AuthState(
          status: AuthStatus.unauthenticated,
          errorMessage: 'Votre session a expiré. Reconnectez-vous.',
        );
      }
    });

    // Au démarrage, on tente de restaurer une éventuelle session sauvegardée.
    _loadSession();
    return const AuthState();
  }

  /// Vérifie s'il existe une session locale valide (appelé au démarrage).
  Future<void> _loadSession() async {
    final result =
        await ref.read(getCurrentUserUseCaseProvider).call(const NoParams());

    state = result.match(
      // Left : un échec → on considère l'utilisateur déconnecté.
      (failure) => state.copyWith(status: AuthStatus.unauthenticated),
      // Right : succès → un user (connecté) ou null (déconnecté).
      (user) => user != null
          ? state.copyWith(status: AuthStatus.authenticated, user: user)
          : state.copyWith(status: AuthStatus.unauthenticated),
    );

    // L'utilisateur en cache peut dater : on relit ses rôles en arrière-plan.
    if (state.status == AuthStatus.authenticated) refreshUser();
  }

  /// Étape 1 : demande l'envoi d'un code sur WhatsApp.
  /// Renvoie l'accusé d'envoi, ou `null` en cas d'échec (message dans l'état).
  Future<OtpChallenge?> requestOtp(String phone) async {
    state = state.copyWith(isSubmitting: true, clearError: true);

    final result = await ref.read(requestOtpUseCaseProvider).call(phone);

    return result.match(
      (failure) {
        state = state.copyWith(
          isSubmitting: false,
          errorMessage: failure.message,
        );
        return null;
      },
      (challenge) {
        state = state.copyWith(isSubmitting: false);
        return challenge;
      },
    );
  }

  /// Étape 2 : vérifie le code. En cas de succès, la session est ouverte
  /// (le routeur redirige de lui-même). Renvoie `true` si le code est bon.
  Future<bool> verifyOtp({required String phone, required String code}) async {
    state = state.copyWith(isSubmitting: true, clearError: true);

    final result = await ref
        .read(verifyOtpUseCaseProvider)
        .call(VerifyOtpParams(phone: phone, code: code));

    state = result.match(
      (failure) => state.copyWith(
        isSubmitting: false,
        errorMessage: failure.message,
      ),
      (user) => state.copyWith(
        isSubmitting: false,
        status: AuthStatus.authenticated,
        user: user,
      ),
    );
    return result.isRight();
  }

  /// Étape 3 (première connexion) : enregistre le nom complet.
  Future<bool> completeProfile(String fullName) async {
    state = state.copyWith(isSubmitting: true, clearError: true);

    final result =
        await ref.read(updateFullNameUseCaseProvider).call(fullName);

    state = result.match(
      (failure) => state.copyWith(
        isSubmitting: false,
        errorMessage: failure.message,
      ),
      (user) => state.copyWith(isSubmitting: false, user: user),
    );
    return result.isRight();
  }

  /// Relit l'utilisateur sur le serveur. Un échec est silencieux : on garde
  /// l'utilisateur déjà connu (une vraie fin de session est signalée par la
  /// couche réseau, voir [build]).
  Future<void> refreshUser() async {
    final result =
        await ref.read(refreshUserUseCaseProvider).call(const NoParams());
    result.match((_) {}, (user) {
      if (state.status == AuthStatus.authenticated) {
        state = state.copyWith(user: user);
      }
    });
  }

  /// Applique tout de suite les rôles renvoyés par le serveur (ex. après
  /// l'ouverture de l'espace pro), les enregistre, puis relit le profil.
  Future<void> applyRoles(List<String> roles) async {
    final user = state.user;
    if (user == null || roles.isEmpty) return refreshUser();
    final updated = user.copyWith(roles: roles);
    state = state.copyWith(user: updated);
    await ref.read(cacheUserUseCaseProvider).call(updated);
    await refreshUser();
  }

  /// Efface le message d'erreur (ex. quand l'utilisateur corrige sa saisie).
  void clearError() {
    if (state.errorMessage != null) state = state.copyWith(clearError: true);
  }

  /// Déconnecte l'utilisateur et réinitialise l'état.
  Future<void> logout() async {
    await ref.read(logoutUseCaseProvider).call(const NoParams());
    state = const AuthState(status: AuthStatus.unauthenticated);
  }
}

/// Provider du contrôleur de session, observé dans toute l'application
/// (écrans d'auth, routeur, en-tête de profil...).
final authControllerProvider =
    NotifierProvider<AuthController, AuthState>(AuthController.new);
