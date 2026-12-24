import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/app_theme.dart';
import '../../core/routing/app_routes.dart';
import '../../features/auth/presentation/controllers/auth_controller.dart';
import '../../features/auth/presentation/controllers/auth_state.dart';

/// Ton d'une pastille de statut.
enum Tone { success, info, pending, danger, neutral }

/// Pastille de statut (libellé court sur fond teinté).
class StatusPill extends StatelessWidget {
  const StatusPill(this.label, {super.key, this.tone = Tone.info, this.icon});

  final String label;
  final Tone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      Tone.success => (AppColors.successBg, AppColors.successFg),
      Tone.info => (AppColors.infoBg, AppColors.infoFg),
      Tone.pending => (AppColors.pendingBg, AppColors.pendingFg),
      Tone.danger => (AppColors.error.withValues(alpha: 0.1), AppColors.error),
      Tone.neutral => (AppColors.border, AppColors.textSecondary),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

/// Carte blanche à bord fin, le conteneur de base des écrans.
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.child, this.padding, this.color});

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color ?? AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}

/// Titre de section dans une liste.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 20, 0, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.titleMedium),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Encadré d'information (règle métier expliquée à l'utilisateur).
class InfoBanner extends StatelessWidget {
  const InfoBanner(this.text, {super.key, this.tone = Tone.info, this.icon});

  final String text;
  final Tone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      Tone.success => (AppColors.successBg, AppColors.successFg),
      Tone.pending => (AppColors.pendingBg, AppColors.pendingFg),
      Tone.danger => (AppColors.error.withValues(alpha: 0.08), AppColors.error),
      _ => (AppColors.infoBg, AppColors.infoFg),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon ?? Icons.info_outline_rounded, size: 18, color: fg),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: TextStyle(color: fg, fontSize: 13, height: 1.35)),
          ),
        ],
      ),
    );
  }
}

/// Message bref en bas d'écran.
void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// Vrai si un utilisateur est connecté. Sinon, explique pourquoi et propose
/// la connexion : Explorer et la fiche se consultent sans compte, toute
/// action demande de se connecter.
bool ensureSignedIn(BuildContext context, WidgetRef ref, String reason) {
  if (ref.read(authControllerProvider).status == AuthStatus.authenticated) {
    return true;
  }
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Connectez-vous pour continuer',
              style: Theme.of(sheetContext).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(reason, style: Theme.of(sheetContext).textTheme.bodyMedium),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () {
                Navigator.of(sheetContext).pop();
                context.push(AppRoutes.welcome);
              },
              child: const Text('Se connecter'),
            ),
          ],
        ),
      ),
    ),
  );
  return false;
}

/// Demande de confirmation avant une action qui engage.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirmer',
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Retour'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// Empreinte SHA-256 abrégée pour l'affichage : `3fa9c1d2…8b7e0a14`.
String abbreviateHash(String? hash) {
  if (hash == null || hash.isEmpty) return '—';
  if (hash.length <= 20) return hash;
  return '${hash.substring(0, 10)}…${hash.substring(hash.length - 8)}';
}
