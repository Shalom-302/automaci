/// Chemins relatifs des endpoints du backend AutomaCI (FastAPI).
///
/// Ces chemins ne contiennent PAS l'URL de base : celle-ci est ajoutée
/// automatiquement par Dio via `AppEnvironment.apiBaseUrl` (qui inclut déjà
/// le préfixe `/api/v1`). Tous les identifiants sont des ENTIERS.
class ApiEndpoints {
  const ApiEndpoints._();

  // --- Authentification : numéro WhatsApp + code à usage unique ---
  static const String requestOtp = '/auth/whatsapp/request-otp';
  static const String verifyOtp = '/auth/whatsapp/verify-otp';
  static const String refreshToken = '/auth/refresh';
  static const String currentUser = '/auth/me';
  static const String logout = '/auth/logout';

  // --- Véhicules (catalogue public, favoris, cote) ---
  static const String vehicles = '/vehicles';
  static const String vehicleBrands = '/vehicles/brands';
  static const String vehicleCote = '/vehicles/cote';
  static const String vehicleFavorites = '/vehicles/favorites';
  static String vehicle(int id) => '/vehicles/$id';
  static String vehicleFavorite(int id) => '/vehicles/$id/favorite';

  // --- Alertes d'arrivage ---
  static const String alerts = '/alerts';
  static String alert(int id) => '/alerts/$id';

  // --- Essais ---
  static const String testDrives = '/test-drives';
  static const String myTestDrives = '/test-drives/mine';
  static String testDriveCancel(int id) => '/test-drives/$id/cancel';

  // --- Inspections Automa Check ---
  static const String inspections = '/inspections';
  static const String inspectionGridTemplate = '/inspections/grid-template';
  static const String myInspections = '/inspections/mine';
  static String inspection(int id) => '/inspections/$id';
  static String inspectionCancel(int id) => '/inspections/$id/cancel';
  static String inspectionReport(int id) => '/inspections/$id/report';

  // --- Ventes (dossiers de cession) ---
  static const String sales = '/sales';
  static const String mySales = '/sales/mine';
  static String sale(int id) => '/sales/$id';
  static String saleCancel(int id) => '/sales/$id/cancel';
  static String saleDeed(int id) => '/sales/$id/deed';

  // --- Espace collaborateur ---
  static const String collaboratorProfile = '/collaborator/profile';
  static const String collaboratorApply = '/collaborator/apply';
  static const String collaboratorKycDocuments = '/collaborator/kyc-documents';
  static const String collaboratorDashboard = '/collaborator/dashboard';
  static const String collaboratorVehicles = '/collaborator/vehicles';
  static String collaboratorVehicle(int id) => '/collaborator/vehicles/$id';
  static String collaboratorVehiclePhotos(int id) =>
      '/collaborator/vehicles/$id/photos';
  static String collaboratorVehicleDocuments(int id) =>
      '/collaborator/vehicles/$id/documents';
  static String collaboratorVehicleSubmit(int id) =>
      '/collaborator/vehicles/$id/submit';
  static const String collaboratorTestDrives = '/collaborator/test-drives';
  static String collaboratorTestDriveStatus(int id) =>
      '/collaborator/test-drives/$id/status';
  static const String collaboratorSales = '/collaborator/sales';
  static String collaboratorSaleConclude(int id) =>
      '/collaborator/sales/$id/conclude';

  // --- Espace garage ---
  static const String garageMe = '/garage/me';
  static const String garageMissions = '/garage/missions';
  static String garageMissionDocument(int id, int docId) =>
      '/garage/missions/$id/documents/$docId';
  static String garageMissionStart(int id) => '/garage/missions/$id/start';
  static String garageMissionGrid(int id) => '/garage/missions/$id/grid';
  static String garageMissionReport(int id) => '/garage/missions/$id/report';
  static String garageMissionCertify(int id) => '/garage/missions/$id/certify';
}
