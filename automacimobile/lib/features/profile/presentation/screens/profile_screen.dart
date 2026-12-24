import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_environment.dart';
import '../../../../core/config/app_theme.dart';
import '../../../../core/domain/user_roles.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/utils/phone.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../collaborator/presentation/controllers/collaborator_controllers.dart';
import '../../../garage/presentation/controllers/garage_controllers.dart';
import '../../../inspections/presentation/controllers/inspection_controllers.dart';
import '../../../sales/presentation/controllers/sale_controllers.dart';
import '../../../test_drives/presentation/controllers/test_drive_controllers.dart';
import '../../../vehicles/presentation/controllers/vehicle_controllers.dart';

/// Onglet « Profil » : identité, rôle, raccourcis et déconnexion.
///
/// Pas de couche data/domain propre : l'écran lit simplement l'utilisateur
/// déjà chargé par la feature `auth`.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  /// Les listes en cache appartiennent à l'ancien utilisateur : le prochain
  /// compte repart de zéro.
  static void _resetCaches(WidgetRef ref) {
    ref.invalidate(vehicleListProvider);
    ref.invalidate(favoritesProvider);
    ref.invalidate(alertsProvider);
    ref.invalidate(myTestDrivesProvider);
    ref.invalidate(receivedTestDrivesProvider);
    ref.invalidate(myInspectionsProvider);
    ref.invalidate(mySalesProvider);
    ref.invalidate(collaboratorSalesProvider);
    ref.invalidate(collaboratorProfileProvider);
    ref.invalidate(collaboratorDashboardProvider);
    ref.invalidate(myVehiclesProvider);
    ref.invalidate(myGarageProvider);
    ref.invalidate(missionsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).user;
    final textTheme = Theme.of(context).textTheme;

    Widget link(IconData icon, String title, String subtitle, String route) => Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: Icon(icon, color: AppColors.accent),
            title: Text(title),
            subtitle: Text(subtitle),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => context.push(route),
          ),
        );

    final publicLinks = [
      link(Icons.price_check_rounded, 'Cote AutomaCI',
          'Estimer le juste prix d\'un véhicule', AppRoutes.cote),
      link(Icons.hub_outlined, 'Écosystème',
          'Location et entretien, bientôt', AppRoutes.ecosystem),
    ];

    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Profil')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            EmptyState(
              icon: Icons.person_outline_rounded,
              title: 'Vous consultez sans compte',
              message: 'Connectez-vous avec votre numéro WhatsApp pour demander '
                  'un essai, commander une inspection ou ouvrir un dossier de '
                  'cession.',
              actionLabel: 'Se connecter',
              onAction: () => context.push(AppRoutes.welcome),
            ),
            ...publicLinks,
          ],
        ),
      );
    }

    final initials = user.displayName
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .map((p) => p.isEmpty ? '' : p[0].toUpperCase())
        .join();
    final staff = user.isAdmin || user.isCollaborator || user.isGarage;

    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: AppColors.primary,
                  child: Text(
                    initials,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 18,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user.displayName, style: textTheme.titleLarge),
                      const SizedBox(height: 2),
                      Text(formatPhone(user.phone), style: textTheme.bodySmall),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: staff ? AppColors.infoBg : AppColors.successBg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          user.domainRoleLabel,
                          style: TextStyle(
                            color: staff ? AppColors.infoFg : AppColors.successFg,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (AppEnvironment.useMockData) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.pendingBg,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Text(
                'Mode démonstration : les données affichées sont des exemples '
                'enregistrés dans l\'application.',
                style: textTheme.bodySmall
                    ?.copyWith(color: AppColors.pendingFg, fontSize: 13),
              ),
            ),
          ],
          const SizedBox(height: 16),
          link(Icons.notifications_none_rounded, 'Alertes et favoris',
              'Arrivages suivis et véhicules enregistrés', AppRoutes.alerts),
          if (!user.isCollaborator && !user.isGarage)
            link(Icons.storefront_outlined, 'Devenir collaborateur',
                'Publier des véhicules et toucher une commission',
                AppRoutes.collaboratorApply),
          ...publicLinks,
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () async {
              await ref.read(authControllerProvider.notifier).logout();
              _resetCaches(ref);
            },
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Se déconnecter'),
          ),
        ],
      ),
    );
  }
}
