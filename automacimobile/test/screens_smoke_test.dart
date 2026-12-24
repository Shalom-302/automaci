import 'package:automaci/app.dart';
import 'package:automaci/core/routing/app_router.dart';
import 'package:automaci/core/routing/app_routes.dart';
import 'package:automaci/features/auth/presentation/controllers/auth_controller.dart';
import 'package:automaci/features/auth/presentation/controllers/auth_state.dart';
import 'package:automaci/features/vehicles/domain/entities/vehicle_filter.dart';
import 'package:automaci/features/vehicles/presentation/controllers/vehicle_controllers.dart';
import 'package:automaci/shared/mock/mock_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';

/// Parcourt les écrans en mode démonstration, pour chaque profil, et vérifie
/// qu'aucun ne lève d'exception à l'affichage (débordement, état nul…).
void main() {
  setUpAll(() async {
    // Pas de téléchargement de polices pendant les tests.
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting('fr_FR');
  });

  Future<ProviderContainer> start(WidgetTester tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    // La police de test (Ahem) est plus large que les vraies : on prend un
    // écran un peu plus grand qu'un téléphone courant pour compenser.
    tester.view.physicalSize = const Size(960, 2000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const AutomaciApp()),
    );
    await settle(tester);
    return container;
  }

  Future<void> signIn(WidgetTester tester, ProviderContainer c, String phone) async {
    final done = c
        .read(authControllerProvider.notifier)
        .verifyOtp(phone: phone, code: '123456');
    await settle(tester);
    expect(await done, isTrue);
    await settle(tester);
    expect(c.read(authControllerProvider).status, AuthStatus.authenticated);
  }

  Future<void> visit(
    WidgetTester tester,
    ProviderContainer c,
    String route,
    String expectedText,
  ) async {
    c.read(appRouterProvider).push(route);
    await settle(tester);
    expect(tester.takeException(), isNull, reason: route);
    expect(find.textContaining(expectedText), findsWidgets, reason: route);
    c.read(appRouterProvider).pop();
    await settle(tester);
  }

  testWidgets('visiteur sans compte : Explorer, fiche, cote, écosystème', (tester) async {
    final c = await start(tester);
    expect(c.read(authControllerProvider).status, AuthStatus.unauthenticated);
    // Explorer s'ouvre sans compte, avec le catalogue de démonstration.
    expect(find.text('Toyota RAV4 2019'), findsOneWidget);
    expect(find.textContaining('Inspecté 92/100'), findsOneWidget);
    expect(find.text('Connexion'), findsOneWidget);
    expect(find.text('6 véhicules'), findsOneWidget);

    // Filtres : modèle, années et kilométrage, puis retour au catalogue filtré.
    await tester.tap(find.byTooltip('Filtres'));
    await settle(tester);
    expect(find.text('Année min.'), findsOneWidget);
    expect(find.text('Année max.'), findsOneWidget);
    expect(find.text('Kilométrage maximal'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Modèle'), 'rav4');
    await tester.ensureVisible(find.text('Voir les véhicules'));
    await tester.tap(find.text('Voir les véhicules'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(c.read(vehicleFilterProvider).model, 'rav4');
    expect(find.text('1 véhicule'), findsOneWidget);
    expect(find.text('Toyota RAV4 2019'), findsOneWidget);
    c.read(vehicleFilterProvider.notifier).state = const VehicleFilter();
    await settle(tester);

    await visit(tester, c, AppRoutes.vehicleDetailOf(1), 'Inspecté par Garage Expert Marcory');
    await visit(tester, c, AppRoutes.vehicleDetailOf(3), 'pas encore été inspecté');

    // La vidéo du moteur n'est proposée que si le lien est renseigné.
    c.read(appRouterProvider).push(AppRoutes.vehicleDetailOf(3));
    await settle(tester);
    expect(find.text('Voir la vidéo du moteur'), findsNothing);
    c.read(appRouterProvider).pop();
    await settle(tester);
    final store = MockStore.instance;
    final corolla = store.vehicleById(3)!;
    store.replaceVehicle(corolla.copyWith(videoUrl: 'https://exemple.ci/moteur'));
    await visit(tester, c, AppRoutes.vehicleDetailOf(3), 'Voir la vidéo du moteur');
    store.replaceVehicle(corolla);
    await visit(tester, c, AppRoutes.cote, 'Estimer la cote');
    await visit(tester, c, AppRoutes.ecosystem, 'Bientôt');

    // Une route réservée renvoie vers la connexion.
    c.read(appRouterProvider).push(AppRoutes.alerts);
    await settle(tester);
    expect(find.textContaining('WhatsApp'), findsWidgets);
    expect(find.text('Mes alertes'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('acheteuse : démarches, suivi d\'inspection, cession, alertes', (tester) async {
    final c = await start(tester);
    await signIn(tester, c, '2250700000002');
    expect(find.text('Collaborateur'), findsNothing);
    expect(find.text('Garage'), findsNothing);

    await tester.tap(find.text('Démarches'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Toyota Corolla 2016'), findsOneWidget);
    expect(find.text('Au garage'), findsOneWidget);

    await visit(tester, c, AppRoutes.inspectionDetailOf(1), 'Automa Check · forfait');
    await visit(tester, c, AppRoutes.inspectionDetailOf(2), 'Suivi en direct');
    await visit(tester, c, AppRoutes.saleDetailOf(1), 'ne reçoit jamais le prix');
    await visit(tester, c, AppRoutes.saleNewFor(1), 'compte séquestre');
    await visit(tester, c, AppRoutes.alerts, 'inspectés seulement');
    await visit(tester, c, AppRoutes.collaboratorApply, 'Devenir collaborateur');

    await tester.tap(find.text('Profil'));
    await settle(tester);
    expect(find.text('Acheteur'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Filtres d'Explorer, puis feuille de demande d'essai depuis une fiche.
    await tester.tap(find.text('Explorer'));
    await settle(tester);
    await tester.tap(find.byTooltip('Filtres'));
    await settle(tester);
    expect(find.text('Budget maximal'), findsOneWidget);
    Navigator.of(tester.element(find.text('Budget maximal'))).pop();
    await settle(tester);

    c.read(appRouterProvider).push(AppRoutes.vehicleDetailOf(6));
    await settle(tester);
    await tester.scrollUntilVisible(
      find.text('Essai ou visite vidéo'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(find.text('Essai ou visite vidéo'));
    await settle(tester);
    await tester.tap(find.text('Essai ou visite vidéo'));
    await settle(tester);
    expect(find.text('Envoyer la demande'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('collaborateur : tableau de bord et formulaire véhicule', (tester) async {
    final c = await start(tester);
    await signIn(tester, c, '2250700000003');
    await tester.tap(find.text('Collaborateur'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Commissions'), findsOneWidget);

    await visit(tester, c, AppRoutes.collaboratorVehicleNew, 'Nouveau véhicule');
    await visit(tester, c, AppRoutes.collaboratorVehicleEditOf(8), 'Toyota Hilux 2017');
    await visit(tester, c, AppRoutes.collaboratorVehicleEditOf(7), 'modifiable');

    // Les trois étapes du formulaire sur le brouillon (Hilux, n° 8).
    c.read(appRouterProvider).push(AppRoutes.collaboratorVehicleEditOf(8));
    await settle(tester);
    await tester.tap(find.text('2. Photos'));
    await settle(tester);
    expect(find.text('Aucune photo'), findsOneWidget);
    await tester.tap(find.text('3. Pièces'));
    await settle(tester);
    expect(find.text('Manquant'), findsNWidgets(4));
    expect(find.textContaining('Déclaration en douane'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('garage : missions et grille de contrôle', (tester) async {
    final c = await start(tester);
    await signIn(tester, c, '2250700000006');
    await tester.tap(find.text('Garage'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.textContaining('Kia Sportage 2018'), findsWidgets);

    await visit(tester, c, AppRoutes.garageMissionOf(2), 'à vérifier sur 120');

    // Ouverture d'une rubrique de la grille.
    c.read(appRouterProvider).push(AppRoutes.garageMissionOf(2));
    await settle(tester);
    await tester.tap(find.text('Peinture'));
    await settle(tester);
    expect(find.text('Tout conforme'), findsOneWidget);
    expect(find.text('Peinture · point 1'), findsOneWidget);
    await tester.tap(find.text('Tout conforme'));
    await settle(tester);
    expect(find.textContaining('90 point(s) à vérifier'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

/// Laisse passer les délais simulés des datasources de démonstration.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 400));
  }
}
