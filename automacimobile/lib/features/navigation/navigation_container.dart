import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/domain/user_roles.dart';
import '../activity/presentation/screens/activity_screen.dart';
import '../auth/presentation/controllers/auth_controller.dart';
import '../collaborator/presentation/screens/collaborator_screen.dart';
import '../garage/presentation/screens/garage_screen.dart';
import '../profile/presentation/screens/profile_screen.dart';
import '../vehicles/presentation/screens/explorer_screen.dart';

/// Coquille de l'application : les onglets et leur barre de navigation.
///
/// Onglets : Explorer, Mes démarches, [Collaborateur si rôle], [Garage si
/// rôle], Profil. Les rôles `collaborator` et `garage` ne se cumulent pas
/// dans l'interface : l'onglet du premier trouvé (contrat, hypothèse 9).
/// Un visiteur sans compte voit les mêmes onglets de base ; chacun l'invite
/// à se connecter là où un compte est nécessaire.
class NavigationContainer extends ConsumerStatefulWidget {
  const NavigationContainer({super.key});

  @override
  ConsumerState<NavigationContainer> createState() =>
      _NavigationContainerState();
}

class _NavigationContainerState extends ConsumerState<NavigationContainer> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    // Lu ici pour que les onglets suivent un changement de rôle.
    final user = ref.watch(authControllerProvider.select((s) => s.user));
    final isCollaborator = user?.isCollaborator ?? false;
    final isGarage = !isCollaborator && (user?.isGarage ?? false);

    final screens = <Widget>[
      const ExplorerScreen(),
      const ActivityScreen(),
      if (isCollaborator) const CollaboratorScreen(),
      if (isGarage) const GarageScreen(),
      const ProfileScreen(),
    ];

    // Le nombre d'onglets peut changer avec le rôle : on reste dans les bornes.
    final selectedIndex =
        _selectedIndex < screens.length ? _selectedIndex : screens.length - 1;

    return Scaffold(
      // IndexedStack préserve l'état (position de scroll, filtres) de
      // chaque onglet quand on passe de l'un à l'autre.
      body: IndexedStack(index: selectedIndex, children: screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore_rounded),
            label: 'Explorer',
          ),
          const NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment_rounded),
            label: 'Démarches',
            tooltip: 'Mes démarches',
          ),
          if (isCollaborator)
            const NavigationDestination(
              icon: Icon(Icons.storefront_outlined),
              selectedIcon: Icon(Icons.storefront_rounded),
              label: 'Collaborateur',
            ),
          if (isGarage)
            const NavigationDestination(
              icon: Icon(Icons.garage_outlined),
              selectedIcon: Icon(Icons.garage_rounded),
              label: 'Garage',
            ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}
