# Conventions mobile (héritées d'EstoraCI)

Dossier : `<slug>mobile/`. Flutter, Clean Architecture par fonctionnalité, Riverpod 2, Dio, fpdart, go_router.
Exemples complets : `D:/agentsys/references/estora-mobile/lib/features/` (visits, properties, admin).

## Une fonctionnalité = `lib/features/<nom>/`

```
domain/entities/         objets métier purs (aucun import Flutter, Dio ou JSON)
domain/repositories/     contrat abstrait : Future<Either<Failure, T>>
domain/usecases/         une classe par action, méthode call()
data/models/             fromJson / toJson / toEntity
data/datasources/        <nom>_remote_datasource.dart (abstrait + Impl Dio) et <nom>_mock_datasource.dart
data/repositories/       implémentation : guardRepository(() => datasource...)
presentation/providers/  fournisseurs Riverpod (choix mock / réel selon AppEnvironment.useMockData)
presentation/controllers/ état des écrans (AsyncNotifier)
presentation/screens/    écrans
presentation/widgets/    composants propres à la fonctionnalité
```

## Règles

- Dépendances vers l'intérieur : presentation → domain ← data. Un écran n'importe jamais `data/`.
- Chemins d'API : uniquement dans `lib/core/constants/api_endpoints.dart` (c'est ce fichier que `agentsys check --smoke` compare à l'API).
- Routes : `lib/core/routing/app_routes.dart` + `app_router.dart`. Onglets : `features/navigation/navigation_container.dart`.
- Énumérations : `apiValue`, `label` (français), `fromApi` ; mêmes valeurs que le backend.
- Mode démonstration obligatoire : chaque datasource a son jumeau Mock alimenté par `shared/mock/mock_store.dart`. L'APK de démonstration doit dérouler tout le parcours sans réseau.
- Trois états sur chaque écran de données : chargement, erreur avec « Réessayer », vide (`shared/widgets/state_views.dart`).
- Couleurs et textes : `AppColors` et le thème (`core/config/app_theme.dart`), jamais de valeur en dur. Interface en français.
- Erreurs : `Failure.message` affiché tel quel (le backend parle français).
- Un test par règle métier non triviale dans `test/`.

## Interdits

- `Dio` ou `http` appelés hors de `data/datasources/`.
- Modifier `core/network/` (intercepteurs, rafraîchissement de session) ou `features/auth/`.
- Ajouter un paquet pour ce que le SDK ou un paquet déjà présent sait faire.
