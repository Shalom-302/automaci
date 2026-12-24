import 'package:flutter/material.dart';

import '../../core/config/app_theme.dart';
import '../../core/constants/app_constants.dart';

/// Logo de l'application : une pastille à la couleur principale portant une
/// icône, suivie du nom de la marque.
///
/// AgentSys remplace l'icône par celle qui évoque le produit (ou par un
/// `Image.asset` si le cahier des charges fournit un logo).
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 56, this.showName = true});

  /// Côté de la pastille, en pixels logiques.
  final double size;

  /// Affiche le nom de la marque sous la pastille.
  final bool showName;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(size * 0.28),
          ),
          child: Icon(
            Icons.directions_car_filled_rounded,
            color: AppColors.accentLight,
            size: size * 0.56,
          ),
        ),
        if (showName) ...[
          const SizedBox(height: 10),
          Text(
            AppConstants.appName,
            style: AppTheme.display(size: size * 0.42, weight: FontWeight.w700),
          ),
        ],
      ],
    );
  }
}
