/// Constantes « produit » globales et stables de l'application.
///
/// Le constructeur privé `._()` empêche d'instancier la classe : on
/// l'utilise uniquement comme conteneur de constantes statiques.
class AppConstants {
  const AppConstants._();

  static const String appName = 'AutomaCI';
  static const String appTagline = 'Achetez, vendez et faites inspecter votre véhicule en confiance.';

  /// Clés utilisées pour le stockage sécurisé (flutter_secure_storage).
  static const String accessTokenKey = 'automaci_access_token';
  static const String refreshTokenKey = 'automaci_refresh_token';
  static const String cachedUserKey = 'automaci_cached_user';

  /// Nom du cookie dans lequel le backend lit le jeton de rafraîchissement.
  static const String refreshCookieName = 'automaci_refresh_token';

  /// Indicatif appliqué aux numéros saisis sans indicatif (Côte d'Ivoire).
  static const String defaultCountryCode = '225';

  /// Nombre de chiffres du code reçu sur WhatsApp.
  static const int otpLength = 6;

  /// Taille de page par défaut pour les listes paginées.
  static const int defaultPageSize = 20;

  // --- Listes fermées du domaine ---
  static const List<String> communes = [
    'Cocody', 'Marcory', 'Yopougon', 'Koumassi', 'Plateau', 'Treichville',
    'Abobo', 'Adjamé', 'Port-Bouët', 'Bingerville', 'Bouaké', 'Yamoussoukro',
    'San-Pédro',
  ];

  static const List<String> brands = [
    'Toyota', 'Hyundai', 'Kia', 'Mercedes', 'Peugeot', 'Suzuki', 'Nissan',
    'Honda', 'Renault', 'Ford', 'BMW', 'Volkswagen', 'Mitsubishi', 'Mazda',
  ];

  /// Au-delà de ce prix convenu, le compte séquestre est obligatoire.
  static const int escrowThreshold = 5000000;

  /// Bornes des photos d'un véhicule.
  static const int minVehiclePhotos = 4;
  static const int maxVehiclePhotos = 12;

  /// Nombre maximal d'alertes d'arrivage par utilisateur.
  static const int maxAlerts = 5;

  /// Clé du brouillon local du formulaire d'ajout de véhicule.
  static const String vehicleDraftKey = 'automaci_vehicle_draft';
}
