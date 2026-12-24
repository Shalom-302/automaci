/// Chemins (URL) centralisés de toutes les routes de l'application.
///
/// On évite d'écrire les chaînes de caractères « en dur » dans le code :
/// une faute de frappe dans une route deviendrait une erreur silencieuse.
class AppRoutes {
  const AppRoutes._();

  /// Écran de démarrage : le temps de vérifier si une session existe.
  static const String splash = '/splash';

  /// Écran d'accueil pour les visiteurs non connectés.
  static const String welcome = '/welcome';

  /// Connexion par numéro WhatsApp (numéro → code → nom).
  static const String login = '/login';

  /// Application principale (barre de navigation et ses onglets).
  static const String home = '/home';

  // --- Écrans du domaine ---
  static const String vehicleDetail = '/vehicles/:id';
  static String vehicleDetailOf(int id) => '/vehicles/$id';

  static const String inspectionDetail = '/inspections/:id';
  static String inspectionDetailOf(int id) => '/inspections/$id';

  static const String saleNew = '/sales/new';
  static String saleNewFor(int vehicleId) => '/sales/new?vehicle=$vehicleId';
  static const String saleDetail = '/sales/:id';
  static String saleDetailOf(int id) => '/sales/$id';

  static const String cote = '/cote';
  static const String alerts = '/alerts';
  static const String ecosystem = '/ecosystem';

  static const String collaboratorApply = '/collaborator/apply';
  static const String collaboratorVehicleNew = '/collaborator/vehicles/new';
  static const String collaboratorVehicleEdit = '/collaborator/vehicles/:id';
  static String collaboratorVehicleEditOf(int id) =>
      '/collaborator/vehicles/$id';

  static const String garageMission = '/garage/missions/:id';
  static String garageMissionOf(int id) => '/garage/missions/$id';

  /// Routes consultables sans compte (Explorer, fiche, cote, écosystème).
  static bool isPublic(String location) =>
      location == home ||
      location == cote ||
      location == ecosystem ||
      RegExp(r'^/vehicles/\d+$').hasMatch(location);
}
