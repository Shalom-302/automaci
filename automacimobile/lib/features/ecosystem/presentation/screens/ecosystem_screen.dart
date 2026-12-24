import 'package:flutter/material.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../shared/widgets/ui_kit.dart';

/// M14 — Écosystème : aperçu statique des prochains services (hors
/// périmètre de cette version).
class EcosystemScreen extends StatelessWidget {
  const EcosystemScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Écosystème AutomaCI')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Text(
            'Aujourd\'hui : acheter, vendre et faire inspecter. Demain, tout '
            'ce qui entoure la vie d\'un véhicule.',
            style: textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          const _Module(
            icon: Icons.storefront_outlined,
            title: 'Automa Market',
            text: 'Annonces de collaborateurs vérifiés, essais et dossiers de '
                'cession sans intermédiaire financier.',
            available: true,
          ),
          const _Module(
            icon: Icons.fact_check_outlined,
            title: 'Automa Check & Cote',
            text: 'Inspection en 120 points par un garage agréé, rapport '
                'archivé, et cote calculée sur les ventes réelles.',
            available: true,
          ),
          const _Module(
            icon: Icons.car_rental_outlined,
            title: 'Automa Rent & VTC',
            text: 'Location de véhicules inspectés, à la journée ou pour les '
                'chauffeurs VTC.',
          ),
          const _Module(
            icon: Icons.build_circle_outlined,
            title: 'Automa Care & Fin',
            text: 'Entretien chez les garages partenaires, carnet numérique '
                'et solutions de financement.',
          ),
        ],
      ),
    );
  }
}

class _Module extends StatelessWidget {
  const _Module({
    required this.icon,
    required this.title,
    required this.text,
    this.available = false,
  });

  final IconData icon;
  final String title;
  final String text;
  final bool available;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SectionCard(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.infoBg,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Icon(icon, color: AppColors.primary),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(title, style: textTheme.titleSmall)),
                      StatusPill(
                        available ? 'Disponible' : 'Bientôt',
                        tone: available ? Tone.success : Tone.pending,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    text,
                    style: textTheme.bodyMedium
                        ?.copyWith(color: AppColors.textSecondary),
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
