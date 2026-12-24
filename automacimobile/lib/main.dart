import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app.dart';

/// Point d'entrée de l'application.
///
/// [ProviderScope] est la racine de l'arbre Riverpod : c'est lui qui stocke
/// l'état de tous les providers. Aucun provider ne peut fonctionner en
/// dehors de ce scope — il doit donc envelopper toute l'application.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Charge les noms de jours et de mois en français pour `intl`
  // (utilisé par `Formatters.date`).
  await initializeDateFormatting('fr_FR');

  runApp(
    const ProviderScope(
      child: AutomaciApp(),
    ),
  );
}
