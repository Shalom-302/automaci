import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/data/datasources/file_transfer.dart';
import '../../../../core/domain/upload_file.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/network/error_mapper.dart';
import '../../../../core/utils/json_read.dart';
import '../../../../shared/mock/mock_store.dart';
import '../../../inspections/data/models/inspection_model.dart';
import '../../../inspections/domain/entities/grid_rules.dart';
import '../../../inspections/domain/entities/inspection.dart';
import '../../../vehicles/domain/entities/vehicle.dart';
import '../../domain/entities/garage.dart';

abstract interface class GarageRemoteDataSource {
  Future<Garage> getMe();
  Future<List<Inspection>> getMissions({InspectionStatus? status});
  Future<PrivateFile> downloadDocument(int missionId, int docId);
  Future<Inspection> start(int missionId);
  Future<Inspection> saveGrid(int missionId, GridSubmission grid);
  Future<Inspection> uploadReport(int missionId, UploadFile file);
  Future<Inspection> certify(int missionId);
}

class GarageRemoteDataSourceImpl implements GarageRemoteDataSource {
  GarageRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  Inspection _one(Response<dynamic> response) =>
      InspectionModel.fromJson((response.data as Map).cast<String, dynamic>());

  @override
  Future<Garage> getMe() => _guard(() async {
        final json =
            ((await _dio.get(ApiEndpoints.garageMe)).data as Map).cast<String, dynamic>();
        return Garage(
          id: asInt(json['id']),
          name: asString(json['name']),
          commune: asString(json['commune']),
          address: asStringOrNull(json['address']),
          phone: asStringOrNull(json['phone']),
          isActive: json['is_active'] == null || asBool(json['is_active']),
        );
      });

  @override
  Future<List<Inspection>> getMissions({InspectionStatus? status}) =>
      _guard(() async => InspectionModel.listFromJson(
            (await _dio.get(
              ApiEndpoints.garageMissions,
              queryParameters: {if (status != null) 'status': status.apiValue},
            ))
                .data,
          ));

  @override
  Future<PrivateFile> downloadDocument(int missionId, int docId) => _guard(
        () => downloadPrivateFile(
          _dio,
          ApiEndpoints.garageMissionDocument(missionId, docId),
          fileName: 'piece-$docId',
        ),
      );

  @override
  Future<Inspection> start(int missionId) => _guard(
      () async => _one(await _dio.put(ApiEndpoints.garageMissionStart(missionId))));

  @override
  Future<Inspection> saveGrid(int missionId, GridSubmission grid) =>
      _guard(() async => _one(
            await _dio.put(
              ApiEndpoints.garageMissionGrid(missionId),
              data: InspectionModel.submissionToJson(grid),
            ),
          ));

  @override
  Future<Inspection> uploadReport(int missionId, UploadFile file) =>
      _guard(() async => _one(
            await _dio.post(
              ApiEndpoints.garageMissionReport(missionId),
              data: multipartOf(file),
              options: uploadOptions,
            ),
          ));

  @override
  Future<Inspection> certify(int missionId) => _guard(
      () async => _one(await _dio.put(ApiEndpoints.garageMissionCertify(missionId))));
}

/// Implémentation SIMULÉE : lit et alimente le [MockStore].
class GarageMockDataSource implements GarageRemoteDataSource {
  final MockStore _store = MockStore.instance;

  Future<void> _wait([int ms = 300]) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  Garage get _garage {
    final garage = _store.garageOfUser(_store.userId);
    if (garage == null) {
      throw const ServerException(
        message: 'Espace réservé aux garages agréés.',
        statusCode: 403,
      );
    }
    return garage;
  }

  Inspection _mission(int id) {
    final garage = _garage;
    return _store.inspections.firstWhere(
      (i) => i.id == id && i.garageId == garage.id,
      orElse: () => throw const ServerException(
        message: 'Mission introuvable.',
        statusCode: 404,
      ),
    );
  }

  Inspection _save(Inspection old, Inspection updated) {
    _store.inspections[_store.inspections.indexOf(old)] = updated;
    return _view(updated);
  }

  Inspection _view(Inspection i) => i.copyWith(
        timeline: _store.timelineOf(i),
        documents: [
          for (final d in _store.vehicleDocuments[i.vehicleId] ?? const [])
            MissionDocument(id: d.id, kind: d.kind),
        ],
      );

  @override
  Future<Garage> getMe() async {
    await _wait(150);
    return _garage;
  }

  @override
  Future<List<Inspection>> getMissions({InspectionStatus? status}) async {
    await _wait();
    final garage = _garage;
    return [
      for (final i in _store.inspections.reversed)
        if (i.garageId == garage.id && (status == null || i.status == status))
          _view(i),
    ];
  }

  @override
  Future<PrivateFile> downloadDocument(int missionId, int docId) async {
    await _wait(400);
    final mission = _mission(missionId);
    final exists = (_store.vehicleDocuments[mission.vehicleId] ?? const [])
        .any((d) => d.id == docId);
    if (!exists) {
      throw const ServerException(message: 'Pièce introuvable.', statusCode: 404);
    }
    return demoPdf('piece-$docId.pdf', 'Piece du vehicule - ${mission.vehicleTitle}');
  }

  @override
  Future<Inspection> start(int missionId) async {
    await _wait(400);
    final old = _mission(missionId);
    if (old.status != InspectionStatus.assignee) {
      throw const ServerException(
        message: 'Cette mission ne peut pas être démarrée.',
        statusCode: 400,
      );
    }
    return _save(
      old,
      old.copyWith(status: InspectionStatus.enCours, startedAt: DateTime.now()),
    );
  }

  @override
  Future<Inspection> saveGrid(int missionId, GridSubmission grid) async {
    await _wait(400);
    final old = _mission(missionId);
    if (!old.gridEditable) {
      throw const ServerException(
        message: 'La grille n\'est plus modifiable.',
        statusCode: 400,
      );
    }
    return _save(
      old,
      old.copyWith(
        grid: grid.grid,
        obdCodes: grid.obdCodes,
        realMileageKm: grid.realMileageKm,
        vinVerified: grid.vinVerified,
        customsVerified: grid.customsVerified,
        summary: grid.summary,
      ),
    );
  }

  @override
  Future<Inspection> uploadReport(int missionId, UploadFile file) async {
    await _wait(700);
    final old = _mission(missionId);
    if (!old.gridEditable) {
      throw const ServerException(
        message: 'Le rapport ne peut pas être déposé à cette étape.',
        statusCode: 400,
      );
    }
    return _save(
      old,
      old.copyWith(
        status: InspectionStatus.rapportDepose,
        reportAt: DateTime.now(),
        reportSha256: _store.fakeSha256(_store.nextId()),
        hasReport: true,
      ),
    );
  }

  @override
  Future<Inspection> certify(int missionId) async {
    await _wait(600);
    final old = _mission(missionId);
    final template = _store.gridTemplate;
    if (old.status != InspectionStatus.rapportDepose ||
        !GridRules.isComplete(template, old.grid)) {
      throw const ServerException(
        message: 'Signature impossible : rapport déposé et grille sans point '
            '« non vérifié » sont requis.',
        statusCode: 400,
      );
    }
    final now = DateTime.now();
    final score = GridRules.score(old.grid.values);
    final garage = _garage;
    // Report du résultat sur le véhicule (champs dénormalisés).
    final vehicle = _store.vehicleById(old.vehicleId);
    if (vehicle != null) {
      _store.replaceVehicle(
        vehicle.copyWith(
          inspectionScore: score,
          inspectedBy: garage.name,
          inspectedAt: now,
          vinVerified: old.vinVerified,
          customsVerified: old.customsVerified,
          inspection: InspectionSummary(
            score: score,
            garage: garage.name,
            date: now,
            vinVerified: old.vinVerified,
            customsVerified: old.customsVerified,
            reportSha256: old.reportSha256,
            sections: GridRules.sectionScores(template, old.grid),
          ),
        ),
      );
    }
    return _save(
      old,
      old.copyWith(
        status: InspectionStatus.certifiee,
        certifiedAt: now,
        score: score,
      ),
    );
  }
}
