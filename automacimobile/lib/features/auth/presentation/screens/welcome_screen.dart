import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../shared/widgets/app_logo.dart';

/// Écran d'accueil des visiteurs non connectés : la promesse en trois
/// points, puis une seule porte d'entrée : le numéro WhatsApp (le compte
/// est créé à la première connexion).
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: AppLogo(size: 52, showName: false),
              ),
              const SizedBox(height: 24),
              Text(
                AppConstants.appTagline,
                style: textTheme.headlineMedium,
              ),
              const SizedBox(height: 28),
              // Les trois promesses du produit : à réécrire par AgentSys
              // d'après le cahier des charges (bénéfices, pas fonctionnalités).
              const _Promise(
                icon: Icons.bolt_outlined,
                title: 'Inspecté par un garage agréé',
                text: 'Diagnostic en 120 points, rapport signé et daté par le garage.',
              ),
              const _Promise(
                icon: Icons.lock_outline_rounded,
                title: 'Preuves archivées',
                text: 'Carte grise, douane, numéro de châssis : chaque pièce est conservée avec son empreinte.',
              ),
              const _Promise(
                icon: Icons.support_agent_outlined,
                title: 'Paiement direct, sans intermédiaire',
                text: 'AutomaCI ne reçoit jamais le prix du véhicule : vous payez le vendeur par votre banque.',
              ),
              const Spacer(),
              FilledButton(
                onPressed: () => context.push(AppRoutes.login),
                child: const Text('Continuer avec mon numéro WhatsApp'),
              ),
              const SizedBox(height: 10),
              Text(
                'Connexion ou création de compte en une minute, sans mot '
                'de passe.',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Une ligne de la promesse : icône + titre + phrase.
class _Promise extends StatelessWidget {
  const _Promise({required this.icon, required this.title, required this.text});

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.successBg,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Icon(icon, color: AppColors.primary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: textTheme.titleMedium),
                const SizedBox(height: 2),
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
    );
  }
}
