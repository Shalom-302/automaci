import 'package:flutter/material.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/ui_kit.dart';
import '../../../../shared/widgets/vehicle_photo.dart';
import '../../domain/entities/vehicle.dart';

/// Badge « Inspecté » : vert émeraude, réservé aux véhicules passés par un
/// garage agréé.
class InspectedBadge extends StatelessWidget {
  const InspectedBadge({super.key, required this.score});

  final int score;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.emerald,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.verified_rounded, size: 14, color: Colors.white),
          const SizedBox(width: 4),
          Text(
            'Inspecté $score/100',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Ligne de caractéristiques : `62 000 km · Essence · Automatique`.
String vehicleSpecs(Vehicle v) =>
    '${Formatters.thousands(v.mileageKm)} km · ${v.fuel.label} · ${v.transmission.label}';

/// Carte d'un véhicule dans une liste.
class VehicleCard extends StatelessWidget {
  const VehicleCard({
    super.key,
    required this.vehicle,
    required this.onTap,
    this.onFavorite,
    this.showStatus = false,
  });

  final Vehicle vehicle;
  final VoidCallback onTap;
  final VoidCallback? onFavorite;

  /// Affiche le statut (espace collaborateur) au lieu du favori.
  final bool showStatus;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final score = vehicle.inspectionScore;
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  VehiclePhoto(photoKey: vehicle.firstPhoto),
                  Positioned(
                    left: 10,
                    top: 10,
                    child: Wrap(
                      spacing: 6,
                      children: [
                        if (score != null) InspectedBadge(score: score),
                        if (vehicle.isFeatured)
                          const StatusPill(
                            'Top Parc',
                            tone: Tone.pending,
                            icon: Icons.star_rounded,
                          ),
                      ],
                    ),
                  ),
                  if (onFavorite != null)
                    Positioned(
                      right: 6,
                      top: 6,
                      child: IconButton.filledTonal(
                        tooltip: vehicle.isFavorite
                            ? 'Retirer des favoris'
                            : 'Ajouter aux favoris',
                        onPressed: onFavorite,
                        icon: Icon(
                          vehicle.isFavorite
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          color: vehicle.isFavorite
                              ? AppColors.accent
                              : AppColors.ink,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          vehicle.title,
                          style: textTheme.titleMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (showStatus)
                        StatusPill(
                          vehicle.status.label,
                          tone: vehicleStatusTone(vehicle.status),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    Formatters.fcfa(vehicle.price),
                    style: AppTheme.display(size: 17, color: AppColors.accentText),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${vehicle.place} · ${vehicleSpecs(vehicle)}',
                    style: textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Tone vehicleStatusTone(VehicleStatus status) => switch (status) {
      VehicleStatus.publie => Tone.success,
      VehicleStatus.complet || VehicleStatus.soumis => Tone.info,
      VehicleStatus.rejete => Tone.danger,
      VehicleStatus.brouillon => Tone.pending,
      VehicleStatus.vendu => Tone.neutral,
    };
