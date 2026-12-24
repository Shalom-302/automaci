import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/controllers/auth_controller.dart';
import '../../features/auth/presentation/controllers/auth_state.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/splash_screen.dart';
import '../../features/auth/presentation/screens/welcome_screen.dart';
import '../../features/collaborator/presentation/screens/apply_screen.dart';
import '../../features/collaborator/presentation/screens/vehicle_form_screen.dart';
import '../../features/ecosystem/presentation/screens/ecosystem_screen.dart';
import '../../features/garage/presentation/screens/mission_screen.dart';
import '../../features/inspections/presentation/screens/inspection_screen.dart';
import '../../features/navigation/navigation_container.dart';
import '../../features/sales/presentation/screens/sale_screen.dart';
import '../../features/vehicles/presentation/screens/alerts_screen.dart';
import '../../features/vehicles/presentation/screens/cote_screen.dart';
import '../../features/vehicles/presentation/screens/vehicle_detail_screen.dart';
import '../../shared/mock/mock_store.dart';
import '../config/app_environment.dart';
import '../domain/user_roles.dart';
import 'app_routes.dart';

/// Pont entre Riverpod et GoRouter.
///
/// GoRouter sait se rafraîchir quand un [Listenable] le notifie. On écoute
/// donc l'état d'authentification : à chaque changement, on appelle
/// `notifyListeners()`, ce qui force GoRouter à ré-évaluer `redirect`
/// (par exemple juste après une connexion réussie).
class _AuthRefreshNotifier extends ChangeNotifier {
  _AuthRefreshNotifier(Ref ref) {
    ref.listen(
      authControllerProvider,
      (_, next) {
        // Mode démonstration : après un redémarrage, la session vient du
        // stockage de l'appareil ; le magasin simulé doit connaître
        // l'utilisateur pour filtrer « ses » données.
        if (AppEnvironment.useMockData && next.status != AuthStatus.unknown) {
          MockStore.instance.currentUser = next.user;
        }
        notifyListeners();
      },
      fireImmediately: true,
    );
  }
}

int _id(GoRouterState state) =>
    int.tryParse(state.pathParameters['id'] ?? '') ?? -1;

/// Le routeur de l'application, exposé comme un provider.
///
/// La fonction `redirect` est le véritable « portail » de l'app : elle est
/// rejouée à chaque navigation et décide, selon le statut d'authentification,
/// où l'utilisateur a le droit d'aller.
final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthRefreshNotifier(ref);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      final location = state.matchedLocation;

      final onSplash = location == AppRoutes.splash;
      final onAuthFlow =
          location == AppRoutes.welcome || location == AppRoutes.login;

      // Statut encore inconnu : on reste sur le splash le temps du contrôle.
      if (auth.status == AuthStatus.unknown) {
        return onSplash ? null : AppRoutes.splash;
      }

      // Non connecté : Explorer, la fiche véhicule, la cote et l'écosystème
      // se consultent sans compte ; le reste passe par la connexion.
      if (auth.status == AuthStatus.unauthenticated) {
        if (onSplash) return AppRoutes.home;
        if (onAuthFlow || AppRoutes.isPublic(location)) return null;
        return AppRoutes.welcome;
      }

      // Connecté mais profil incomplet (premier passage) : l'écran de
      // connexion affiche l'étape « Votre nom complet », on y reste.
      if (auth.needsProfile) {
        return location == AppRoutes.login ? null : AppRoutes.login;
      }

      // Connecté : on interdit le splash et le tunnel d'auth.
      if (onSplash || onAuthFlow) return AppRoutes.home;

      // Routes réservées à un rôle.
      final user = auth.user;
      if (location.startsWith('/collaborator/vehicles') &&
          !(user?.isCollaborator ?? false)) {
        return AppRoutes.home;
      }
      if (location.startsWith('/garage/') && !(user?.isGarage ?? false)) {
        return AppRoutes.home;
      }

      // `null` = aucune redirection, on laisse passer.
      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.welcome,
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => const NavigationContainer(),
      ),
      GoRoute(
        path: AppRoutes.vehicleDetail,
        builder: (context, state) => VehicleDetailScreen(vehicleId: _id(state)),
      ),
      GoRoute(
        path: AppRoutes.inspectionDetail,
        builder: (context, state) => InspectionScreen(inspectionId: _id(state)),
      ),
      // `/sales/new` est déclarée AVANT `/sales/:id` pour ne pas être lue
      // comme un identifiant.
      GoRoute(
        path: AppRoutes.saleNew,
        builder: (context, state) => NewSaleScreen(
          vehicleId:
              int.tryParse(state.uri.queryParameters['vehicle'] ?? '') ?? -1,
        ),
      ),
      GoRoute(
        path: AppRoutes.saleDetail,
        builder: (context, state) => SaleScreen(saleId: _id(state)),
      ),
      GoRoute(
        path: AppRoutes.cote,
        builder: (context, state) => const CoteScreen(),
      ),
      GoRoute(
        path: AppRoutes.alerts,
        builder: (context, state) => const AlertsScreen(),
      ),
      GoRoute(
        path: AppRoutes.ecosystem,
        builder: (context, state) => const EcosystemScreen(),
      ),
      GoRoute(
        path: AppRoutes.collaboratorApply,
        builder: (context, state) => const ApplyCollaboratorScreen(),
      ),
      GoRoute(
        path: AppRoutes.collaboratorVehicleNew,
        builder: (context, state) => const VehicleFormScreen(),
      ),
      GoRoute(
        path: AppRoutes.collaboratorVehicleEdit,
        builder: (context, state) => VehicleFormScreen(vehicleId: _id(state)),
      ),
      GoRoute(
        path: AppRoutes.garageMission,
        builder: (context, state) => MissionScreen(missionId: _id(state)),
      ),
    ],
  );
});
