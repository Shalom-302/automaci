import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../config/app_environment.dart';
import '../domain/geo_position.dart';

/// Position courante de l'appareil, « au mieux » : `null` si l'utilisateur
/// refuse, si la localisation est coupée ou si aucun point n'arrive à temps.
/// L'appelant envoie alors sa preuve sans position.
abstract interface class LocationService {
  Future<GeoPosition?> current();
}

/// Mode démonstration : un point fixe à Abidjan, aucun appel au système.
class DemoLocationService implements LocationService {
  const DemoLocationService();

  static const abidjan = GeoPosition(latitude: 5.3600, longitude: -4.0083);

  @override
  Future<GeoPosition?> current() async => abidjan;
}

/// Appareil réel : la permission est demandée ici, au moment où une preuve
/// est enregistrée, jamais au lancement de l'application.
class DeviceLocationService implements LocationService {
  const DeviceLocationService();

  @override
  Future<GeoPosition?> current() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 8),
        ),
      );
      return GeoPosition(
        latitude: position.latitude,
        longitude: position.longitude,
      );
    } catch (_) {
      // Délai dépassé, service coupé en route, plateforme sans GPS : la
      // preuve part sans position plutôt que de bloquer la saisie.
      return null;
    }
  }
}

final locationServiceProvider = Provider<LocationService>(
  (ref) => AppEnvironment.useMockData
      ? const DemoLocationService()
      : const DeviceLocationService(),
);
