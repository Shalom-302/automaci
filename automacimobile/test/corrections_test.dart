import 'package:automaci/core/domain/geo_position.dart';
import 'package:automaci/core/error/exceptions.dart';
import 'package:automaci/core/error/failures.dart';
import 'package:automaci/core/location/location_service.dart';
import 'package:automaci/core/network/error_mapper.dart';
import 'package:automaci/features/auth/data/datasources/auth_remote_data_source_mock.dart';
import 'package:automaci/features/collaborator/data/datasources/collaborator_mock_data_source.dart';
import 'package:automaci/features/collaborator/data/datasources/vehicle_draft_local_data_source.dart';
import 'package:automaci/features/collaborator/data/models/collaborator_model.dart';
import 'package:automaci/features/collaborator/data/repositories/collaborator_repository_impl.dart';
import 'package:automaci/features/collaborator/domain/entities/collaborator.dart';
import 'package:automaci/features/collaborator/presentation/controllers/collaborator_controllers.dart';
import 'package:automaci/features/collaborator/presentation/providers/collaborator_providers.dart';
import 'package:automaci/features/inspections/domain/entities/inspection.dart';
import 'package:automaci/features/sales/domain/entities/sale.dart';
import 'package:automaci/features/sales/domain/usecases/sale_usecases.dart';
import 'package:automaci/features/vehicles/data/datasources/vehicle_mock_data_source.dart';
import 'package:automaci/features/vehicles/data/models/vehicle_model.dart';
import 'package:automaci/features/vehicles/domain/entities/market.dart';
import 'package:automaci/features/vehicles/domain/entities/vehicle.dart';
import 'package:automaci/features/vehicles/domain/entities/vehicle_filter.dart';
import 'package:automaci/features/vehicles/domain/repositories/vehicle_repository.dart';
import 'package:automaci/features/vehicles/presentation/controllers/vehicle_controllers.dart';
import 'package:automaci/features/vehicles/presentation/providers/vehicle_providers.dart';
import 'package:automaci/shared/mock/mock_store.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';

import 'support/throwing_repositories.dart';

Vehicle _vehicle(int id) => Vehicle(
      id: id,
      ownerId: 3,
      brand: 'Toyota',
      model: 'RAV4',
      year: 2019,
      fuel: FuelType.essence,
      transmission: Transmission.automatique,
      mileageKm: 60000,
      price: 10000000 + id,
      commune: 'Cocody',
      status: VehicleStatus.publie,
    );

/// Catalogue de 45 véhicules servi par pages ; peut tomber en panne.
class _PagedRepository implements VehicleRepository {
  final List<int> pagesAsked = [];
  bool offline = false;

  @override
  Future<Either<Failure, VehiclePage>> getVehicles(
    VehicleFilter filter, {
    int page = 1,
    int size = VehicleFilter.pageSize,
  }) async {
    pagesAsked.add(page);
    if (offline) return const Left(NetworkFailure());
    final all = [for (var i = 1; i <= 45; i++) _vehicle(i)];
    return Right(
      VehiclePage(
        items: all.skip((page - 1) * size).take(size).toList(),
        total: all.length,
        page: page,
        size: size,
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('Appel inattendu : ${invocation.memberName}');
}

/// Brouillon gardé en mémoire, à la place du stockage de l'appareil.
class _MemoryDrafts implements VehicleDraftLocalDataSource {
  VehicleDraft? draft;

  @override
  Future<VehicleDraft?> read() async => draft;

  @override
  Future<void> save(VehicleDraft value) async => draft = value;

  @override
  Future<void> clear() async => draft = null;
}

class _NoLocation implements LocationService {
  @override
  Future<GeoPosition?> current() async => null;
}

/// Source distante qui échoue faute de réseau, puis se rétablit.
class _FlakyCollaboratorSource extends CollaboratorMockDataSource {
  bool offline = true;
  int creations = 0;

  @override
  Future<Vehicle> createVehicle(VehicleInput input) {
    if (offline) throw const NetworkException();
    creations++;
    return super.createVehicle(input);
  }
}

DioException _http(int status, Object? body) => DioException(
      requestOptions: RequestOptions(path: '/x'),
      type: DioExceptionType.badResponse,
      response: Response(
        requestOptions: RequestOptions(path: '/x'),
        statusCode: status,
        data: body,
      ),
    );

const _fields = {
  'brand': 'Toyota',
  'model': 'RAV4',
  'year': '2019',
  'mileage_km': '62 000',
  'price': '14500000',
  'commune': 'Cocody',
  'fuel': 'essence',
  'transmission': 'automatique',
  'origin': 'importe',
  'video_url': '',
};

void main() {
  group('Filtres d\'Explorer', () {
    test('modèle, années et kilométrage partent aux noms du contrat', () {
      const filter = VehicleFilter(
        brand: 'Toyota',
        model: 'RAV4',
        yearMin: 2015,
        yearMax: 2020,
        mileageMax: 100000,
        inspectedOnly: true,
      );
      final query = filter.toQueryParameters(page: 3);
      expect(query['model'], 'RAV4');
      expect(query['year_min'], 2015);
      expect(query['year_max'], 2020);
      expect(query['mileage_max'], 100000);
      expect(query['page'], 3);
      expect(query['size'], VehicleFilter.pageSize);
      expect(filter.activeCount, 6);
    });

    test('copyWith pose et efface le modèle', () {
      const empty = VehicleFilter(brand: 'Toyota');
      final withModel = empty.copyWith(model: ' RAV4 ');
      expect(withModel.model, 'RAV4');
      expect(withModel.brand, 'Toyota');
      expect(withModel.copyWith(sort: VehicleSort.priceAsc).model, 'RAV4');
      expect(withModel.copyWith(model: null).model, isNull);
      expect(withModel.copyWith(model: '  ').model, isNull);
      expect(withModel.copyWith(yearMin: 2015).copyWith(yearMin: null).yearMin, isNull);
    });

    test('les nouveaux critères filtrent le catalogue de démonstration', () async {
      MockStore.instance.currentUser = null;
      final source = VehicleMockDataSource();
      final rav4 = await source.getVehicles(
        const VehicleFilter(brand: 'Toyota', model: 'rav4', inspectedOnly: true),
      );
      expect(rav4.items.map((v) => v.id), [1]);
      expect(rav4.total, 1);

      final all = (await source.getVehicles(const VehicleFilter())).items;
      final recent = await source.getVehicles(const VehicleFilter(yearMin: 2019));
      expect(recent.items, isNotEmpty);
      expect(recent.items.every((v) => v.year >= 2019), isTrue);
      expect(recent.total, all.where((v) => v.year >= 2019).length);

      final lowKm = await source.getVehicles(const VehicleFilter(mileageMax: 70000));
      expect(lowKm.items.every((v) => v.mileageKm <= 70000), isTrue);
      expect(lowKm.total, all.where((v) => v.mileageKm <= 70000).length);
    });

    test('l\'alerte « Toyota RAV4, inspectés seulement » se décrit et se sérialise', () {
      const filter =
          VehicleFilter(brand: 'Toyota', model: 'RAV4', inspectedOnly: true);
      final alert = SearchAlert(
        id: 0,
        brand: filter.brand,
        model: filter.model,
        inspectedOnly: filter.inspectedOnly,
      );
      expect(alert.describe((p) => '$p'), 'Toyota RAV4 · inspectés seulement');
      final json = VehicleModel.alertToJson(alert);
      expect(json['brand'], 'Toyota');
      expect(json['model'], 'RAV4');
      expect(json['inspected_only'], isTrue);
    });
  });

  group('Catalogue paginé', () {
    test('la source de démonstration découpe en pages et annonce le total', () async {
      MockStore.instance.currentUser = null;
      final source = VehicleMockDataSource();
      final first = await source.getVehicles(const VehicleFilter(), size: 4);
      final second = await source.getVehicles(const VehicleFilter(), page: 2, size: 4);
      expect(first.items.map((v) => v.id), [1, 2, 3, 4]);
      expect(second.items.map((v) => v.id), [5, 6]);
      expect(first.total, 6);
      expect(second.total, 6);
    });

    test('la page `{items, total, page, size}` du contrat est lue', () {
      final page = VehicleModel.pageFromJson({
        'items': [
          {'id': 7, 'brand': 'Kia', 'model': 'Rio', 'year': 2018},
        ],
        'total': 41,
        'page': 2,
        'size': 20,
      });
      expect(page.items.single.id, 7);
      expect(page.total, 41);
      expect(page.page, 2);
      // Liste nue, sans total : la longueur reçue fait foi.
      expect(VehicleModel.pageFromJson([{'id': 1}, {'id': 2}]).total, 2);
    });

    test('le défilement charge les pages suivantes jusqu\'au total', () async {
      final repository = _PagedRepository();
      final container = ProviderContainer(
        overrides: [vehicleRepositoryProvider.overrideWithValue(repository)],
      );
      addTearDown(container.dispose);

      var catalog = await container.read(vehicleListProvider.future);
      expect(catalog.items.length, 20);
      expect(catalog.total, 45);
      expect(catalog.hasMore, isTrue);

      final controller = container.read(vehicleListProvider.notifier);
      await controller.loadMore();
      await controller.loadMore();
      catalog = container.read(vehicleListProvider).requireValue;
      expect(catalog.items.map((v) => v.id), [for (var i = 1; i <= 45; i++) i]);
      expect(catalog.hasMore, isFalse);

      // Plus rien à charger : aucun appel supplémentaire.
      await controller.loadMore();
      expect(repository.pagesAsked, [1, 2, 3]);
    });

    test('une page en échec garde la liste et permet de reprendre', () async {
      final repository = _PagedRepository();
      final container = ProviderContainer(
        overrides: [vehicleRepositoryProvider.overrideWithValue(repository)],
      );
      addTearDown(container.dispose);
      await container.read(vehicleListProvider.future);
      final controller = container.read(vehicleListProvider.notifier);

      repository.offline = true;
      await controller.loadMore();
      var catalog = container.read(vehicleListProvider).requireValue;
      expect(catalog.items.length, 20);
      expect(catalog.loadMoreError, isNotNull);
      expect(catalog.hasMore, isTrue);

      repository.offline = false;
      await controller.loadMore();
      catalog = container.read(vehicleListProvider).requireValue;
      expect(catalog.items.length, 40);
      expect(catalog.loadMoreError, isNull);
    });

    test('un favori se reflète sans recharger la liste', () async {
      final repository = _PagedRepository();
      final container = ProviderContainer(
        overrides: [vehicleRepositoryProvider.overrideWithValue(repository)],
      );
      addTearDown(container.dispose);
      await container.read(vehicleListProvider.future);
      container
          .read(vehicleListProvider.notifier)
          .setFavoriteLocally(2, favorite: true);
      final catalog = container.read(vehicleListProvider).requireValue;
      expect(catalog.items.firstWhere((v) => v.id == 2).isFavorite, isTrue);
      expect(repository.pagesAsked, [1]);
    });
  });

  group('Erreurs 422', () {
    test('le message anglais du socle devient un message français', () {
      for (final body in [
        {'code': 422, 'msg': 'Illegal request parameters', 'data': null},
        {'code': 422, 'msg': 'Illegal request parameters: year', 'data': null},
        null,
      ]) {
        final error = mapDioError(_http(422, body)) as ServerException;
        expect(
          error.message,
          'Certaines informations sont invalides. Vérifiez le formulaire.',
        );
        expect(error.statusCode, 422);
      }
    });

    test('un 422 expliqué en français est gardé tel quel, les autres codes aussi', () {
      final explained = mapDioError(
        _http(422, {'msg': 'Le VIN compte 17 caractères.'}),
      ) as ServerException;
      expect(explained.message, 'Le VIN compte 17 caractères.');
      final business = mapDioError(
        _http(400, {'msg': 'Ce véhicule n\'est plus disponible.'}),
      ) as ServerException;
      expect(business.message, 'Ce véhicule n\'est plus disponible.');
    });
  });

  group('Bornes des formulaires alignées sur le serveur', () {
    VehicleInput input({String brand = 'Toyota', String model = 'RAV4', String? video}) =>
        VehicleInput(
          brand: brand,
          model: model,
          year: 2019,
          fuel: FuelType.essence,
          transmission: Transmission.automatique,
          mileageKm: 62000,
          price: 14500000,
          commune: 'Cocody',
          origin: VehicleOrigin.importe,
          videoUrl: video,
        );

    test('marque et modèle : 2 caractères au minimum', () {
      expect(input().validate(), isNull);
      expect(input(model: 'X').validate(), isNotNull);
      expect(input(brand: 'K ').validate(), isNotNull);
      expect(input(model: 'X5').validate(), isNull);
    });

    test('le lien vidéo commence par http', () {
      expect(input(video: 'youtu.be/abc').validate(), isNotNull);
      expect(input(video: 'ftp://exemple.ci/v.mp4').validate(), isNotNull);
      expect(input(video: 'https://youtu.be/abc').validate(), isNull);
      expect(input(video: '  ').validate(), isNull);
    });

    test('numéro de pièce d\'identité : 3 caractères au minimum', () async {
      final open = OpenSaleUseCase(ThrowingSaleRepository());
      final refused = await open((
        vehicleId: 5,
        agreedPrice: 3900000,
        paymentMethod: PaymentMethod.virement,
        buyerFullName: 'Awa Koné',
        buyerIdNumber: 'C1',
      ));
      expect(refused.getLeft().toNullable()?.message, SaleRules.idNumberMessage);

      final conclude = ConcludeSaleUseCase(ThrowingSaleRepository());
      final short = await conclude((
        id: 1,
        sellerFullName: 'Parc Auto Riviera',
        sellerIdNumber: ' 12 ',
      ));
      expect(short.getLeft().toNullable(), isA<ValidationFailure>());
    });
  });

  group('Position jointe aux preuves', () {
    test('le mode démonstration donne un point fixe à Abidjan', () async {
      final position = await const DemoLocationService().current();
      expect(position, DemoLocationService.abidjan);
      expect(position!.latitude, closeTo(5.36, 0.2));
      expect(position.longitude, closeTo(-4.0, 0.2));
    });

    test('la fiche envoie latitude et longitude, et les omet sans position', () {
      final input = VehicleDraft(fields: _fields, savedAt: DateTime(2026)).toInput();
      expect(CollaboratorModel.inputToJson(input).containsKey('latitude'), isFalse);
      expect(input.withPosition(null), input);
      final located = input.withPosition(DemoLocationService.abidjan);
      final json = CollaboratorModel.inputToJson(located);
      expect(json['latitude'], 5.36);
      expect(json['longitude'], -4.0083);
      expect(json['mileage_km'], 62000);
      expect(json['origin'], 'importe');
    });
  });

  group('Brouillon hors ligne', () {
    setUp(() {
      MockStore.instance.currentUser = AuthRemoteDataSourceMock.demoAccounts
          .firstWhere((u) => u.phone == '2250700000003');
    });

    ({ProviderContainer container, _MemoryDrafts drafts, _FlakyCollaboratorSource source})
        harness({LocationService? location}) {
      final drafts = _MemoryDrafts();
      final source = _FlakyCollaboratorSource();
      final container = ProviderContainer(
        overrides: [
          collaboratorRepositoryProvider
              .overrideWithValue(CollaboratorRepositoryImpl(source, drafts)),
          if (location != null) locationServiceProvider.overrideWithValue(location),
        ],
      );
      addTearDown(container.dispose);
      return (container: container, drafts: drafts, source: source);
    }

    test('sans brouillon en attente, rien n\'est envoyé', () async {
      final h = harness();
      h.source.offline = false;
      final actions = h.container.read(collaboratorActionsProvider);
      expect(await actions.resendPendingDraft(), isNull);
      h.drafts.draft = VehicleDraft(fields: _fields, savedAt: DateTime(2026));
      expect(await actions.resendPendingDraft(), isNull);
      expect(h.source.creations, 0);
      expect(h.drafts.draft, isNotNull);
    });

    test('toujours hors réseau : le brouillon reste à envoyer', () async {
      final h = harness();
      h.drafts.draft =
          VehicleDraft(fields: _fields, savedAt: DateTime(2026), pendingSync: true);
      final actions = h.container.read(collaboratorActionsProvider);
      expect(await actions.resendPendingDraft(), isNull);
      expect(h.drafts.draft!.pendingSync, isTrue);
    });

    test('réseau revenu : envoyé une seule fois, avec la position, puis effacé', () async {
      final h = harness();
      h.drafts.draft =
          VehicleDraft(fields: _fields, savedAt: DateTime(2026), pendingSync: true);
      h.source.offline = false;
      final actions = h.container.read(collaboratorActionsProvider);
      // Espace collaborateur et formulaire ouverts coup sur coup.
      final results = await Future.wait([
        actions.resendPendingDraft(),
        actions.resendPendingDraft(),
      ]);
      expect(h.source.creations, 1);
      expect(results[0], isNotNull);
      expect(results[1]!.id, results[0]!.id);
      expect(results[0]!.model, 'RAV4');
      expect(results[0]!.latitude, DemoLocationService.abidjan.latitude);
      expect(h.drafts.draft, isNull);
    });

    test('position refusée : le véhicule part quand même, sans position', () async {
      final h = harness(location: _NoLocation());
      h.drafts.draft =
          VehicleDraft(fields: _fields, savedAt: DateTime(2026), pendingSync: true);
      h.source.offline = false;
      final sent =
          await h.container.read(collaboratorActionsProvider).resendPendingDraft();
      expect(sent, isNotNull);
      expect(sent!.latitude, isNull);
    });

    test('saisie refusée par une règle : elle redevient un brouillon à corriger', () async {
      final h = harness();
      h.drafts.draft = VehicleDraft(
        fields: {..._fields, 'model': 'X'},
        savedAt: DateTime(2026),
        pendingSync: true,
      );
      h.source.offline = false;
      final actions = h.container.read(collaboratorActionsProvider);
      expect(await actions.resendPendingDraft(), isNull);
      expect(h.drafts.draft!.pendingSync, isFalse);
      expect(h.source.creations, 0);
    });
  });

  test('le rapport ne s\'ouvre pour l\'acheteur qu\'une fois l\'inspection certifiée', () {
    Inspection at(InspectionStatus status) => MockStore.instance.inspections.first
        .copyWith(status: status, hasReport: true);
    expect(at(InspectionStatus.rapportDepose).reportAvailable, isTrue);
    expect(at(InspectionStatus.rapportDepose).reportReadableByBuyer, isFalse);
    expect(at(InspectionStatus.certifiee).reportReadableByBuyer, isTrue);
  });
}
