import 'package:flutter/material.dart';

import '../../core/config/app_environment.dart';
import '../../core/config/app_theme.dart';

/// Photo d'un véhicule à partir de sa clé publique, ou vignette neutre.
///
/// Jamais d'image cassée : clé absente, mode démonstration ou échec de
/// chargement donnent tous la même vignette (icône voiture).
class VehiclePhoto extends StatelessWidget {
  const VehiclePhoto({super.key, this.photoKey, this.iconSize = 44});

  final String? photoKey;
  final double iconSize;

  /// URL complète d'une clé de photo : relayée par `/media/...`.
  static String urlOf(String key) {
    if (key.startsWith('http://') || key.startsWith('https://')) return key;
    if (key.startsWith('/')) return AppEnvironment.mediaUrl(key);
    return '${AppEnvironment.apiBaseUrl}/media/$key';
  }

  @override
  Widget build(BuildContext context) {
    final key = photoKey;
    final placeholder = ColoredBox(
      color: AppColors.infoBg,
      child: Center(
        child: Icon(
          Icons.directions_car_filled_rounded,
          size: iconSize,
          color: AppColors.textSecondary.withValues(alpha: 0.55),
        ),
      ),
    );
    if (key == null || key.isEmpty || AppEnvironment.useMockData) {
      return placeholder;
    }
    return Image.network(
      urlOf(key),
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => placeholder,
      loadingBuilder: (context, child, progress) =>
          progress == null ? child : placeholder,
    );
  }
}
