import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/config/app_theme.dart';
import 'core/constants/app_constants.dart';
import 'core/routing/app_router.dart';

/// Widget racine de l'application AutomaCI.
///
/// [ConsumerWidget] est un widget capable de lire des providers Riverpod :
/// la méthode `build` reçoit un [WidgetRef] en plus du [BuildContext].
///
/// On utilise `MaterialApp.router` (et non `MaterialApp` classique) car la
/// navigation est pilotée par GoRouter.
class AutomaciApp extends ConsumerWidget {
  const AutomaciApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: AppConstants.appName,
      theme: AppTheme.lightTheme,
      debugShowCheckedModeBanner: false,
      routerConfig: router,
    );
  }
}
