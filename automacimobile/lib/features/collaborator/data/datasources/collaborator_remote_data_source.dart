import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/data/datasources/file_transfer.dart';
import '../../../../core/domain/upload_file.dart';
import '../../../../core/network/error_mapper.dart';
import '../../../vehicles/data/models/vehicle_model.dart';
import '../../../vehicles/domain/entities/vehicle.dart';
import '../../../vehicles/domain/entities/vehicle_document.dart';
import '../../domain/entities/collaborator.dart';
import '../models/collaborator_model.dart';

abstract interface class CollaboratorRemoteDataSource {
  Future<CollaboratorProfile?> getProfile();
  Future<CollaboratorProfile> apply({
    required CollaboratorKind kind,
    String? businessName,
    String? zone,
    String? whatsapp,
  });
  Future<void> uploadKycDocument(KycDocumentKind kind, UploadFile file);
  Future<CollaboratorDashboard> getDashboard();
  Future<List<Vehicle>> getVehicles({VehicleStatus? status});
  Future<Vehicle> createVehicle(VehicleInput input);
  Future<Vehicle> updateVehicle(int id, VehicleInput input);
  Future<Vehicle> addPhoto(int id, UploadFile file);
  Future<Vehicle> removePhoto(int id, String key);
  Future<VehicleDocuments> getDocuments(int id);
  Future<void> uploadDocument(
    int id,
    VehicleDocumentKind kind,
    UploadFile file, {
    double? latitude,
    double? longitude,
  });
  Future<Vehicle> submit(int id);
}

class CollaboratorRemoteDataSourceImpl implements CollaboratorRemoteDataSource {
  CollaboratorRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  Vehicle _vehicle(Response<dynamic> response) =>
      VehicleModel.fromJson((response.data as Map).cast<String, dynamic>());

  @override
  Future<CollaboratorProfile?> getProfile() => _guard(() async =>
      CollaboratorModel.profileFromJson(
        (await _dio.get(ApiEndpoints.collaboratorProfile)).data,
      ));

  @override
  Future<CollaboratorProfile> apply({
    required CollaboratorKind kind,
    String? businessName,
    String? zone,
    String? whatsapp,
  }) =>
      _guard(() async {
        String? clean(String? v) =>
            (v == null || v.trim().isEmpty) ? null : v.trim();
        final response = await _dio.post(
          ApiEndpoints.collaboratorApply,
          data: {
            'kind': kind.apiValue,
            if (clean(businessName) != null) 'business_name': clean(businessName),
            if (clean(zone) != null) 'zone': clean(zone),
            if (clean(whatsapp) != null) 'whatsapp': clean(whatsapp),
            'accept_charter': true,
          },
        );
        return CollaboratorModel.profileFromJson(response.data)!;
      });

  @override
  Future<void> uploadKycDocument(KycDocumentKind kind, UploadFile file) =>
      _guard(() async {
        await _dio.post(
          ApiEndpoints.collaboratorKycDocuments,
          data: multipartOf(file, {'kind': kind.apiValue}),
          options: uploadOptions,
        );
      });

  @override
  Future<CollaboratorDashboard> getDashboard() => _guard(() async =>
      CollaboratorModel.dashboardFromJson(
        (await _dio.get(ApiEndpoints.collaboratorDashboard)).data,
      ));

  @override
  Future<List<Vehicle>> getVehicles({VehicleStatus? status}) =>
      _guard(() async => VehicleModel.listFromJson(
            (await _dio.get(
              ApiEndpoints.collaboratorVehicles,
              queryParameters: {if (status != null) 'status': status.apiValue},
            ))
                .data,
          ));

  @override
  Future<Vehicle> createVehicle(VehicleInput input) => _guard(() async => _vehicle(
        await _dio.post(
          ApiEndpoints.collaboratorVehicles,
          data: CollaboratorModel.inputToJson(input),
        ),
      ));

  @override
  Future<Vehicle> updateVehicle(int id, VehicleInput input) =>
      _guard(() async => _vehicle(
            await _dio.put(
              ApiEndpoints.collaboratorVehicle(id),
              data: CollaboratorModel.inputToJson(input),
            ),
          ));

  @override
  Future<Vehicle> addPhoto(int id, UploadFile file) => _guard(() async => _vehicle(
        await _dio.post(
          ApiEndpoints.collaboratorVehiclePhotos(id),
          data: multipartOf(file),
          options: uploadOptions,
        ),
      ));

  @override
  Future<Vehicle> removePhoto(int id, String key) => _guard(() async => _vehicle(
        await _dio.delete(
          ApiEndpoints.collaboratorVehiclePhotos(id),
          queryParameters: {'key': key},
        ),
      ));

  @override
  Future<VehicleDocuments> getDocuments(int id) => _guard(() async =>
      VehicleModel.documentsFromJson(
        (await _dio.get(ApiEndpoints.collaboratorVehicleDocuments(id))).data,
      ));

  @override
  Future<void> uploadDocument(
    int id,
    VehicleDocumentKind kind,
    UploadFile file, {
    double? latitude,
    double? longitude,
  }) =>
      _guard(() async {
        await _dio.post(
          ApiEndpoints.collaboratorVehicleDocuments(id),
          data: multipartOf(file, {
            'kind': kind.apiValue,
            if (latitude != null) 'latitude': latitude,
            if (longitude != null) 'longitude': longitude,
          }),
          options: uploadOptions,
        );
      });

  @override
  Future<Vehicle> submit(int id) => _guard(() async =>
      _vehicle(await _dio.post(ApiEndpoints.collaboratorVehicleSubmit(id))));
}
