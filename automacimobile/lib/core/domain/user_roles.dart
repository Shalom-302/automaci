import '../../features/auth/domain/entities/auth_user.dart';

/// Rôles du domaine AutomaCI, lus sur l'utilisateur connecté.
///
/// Extension (et non getters dans `AuthUser`) : la fonctionnalité `auth` est
/// héritée telle quelle du génome.
extension UserRoles on AuthUser {
  bool get isCollaborator => roles.contains('collaborator');

  bool get isGarage => roles.contains('garage');

  /// Libellé du rôle le plus parlant, affichable tel quel.
  String get domainRoleLabel {
    if (isAdmin) return 'Administrateur';
    if (isCollaborator) return 'Collaborateur';
    if (isGarage) return 'Garage agréé';
    return 'Acheteur';
  }
}
