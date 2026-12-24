import '../../../../core/utils/api_date.dart';
import '../../../../core/utils/json_read.dart';
import '../../../vehicles/data/models/vehicle_model.dart';
import '../../domain/entities/test_drive.dart';

abstract final class TestDriveModel {
  static TestDrive fromJson(Map<String, dynamic> json) {
    final buyer = asMapOrNull(json['buyer']);
    return TestDrive(
      id: asInt(json['id']),
      vehicleId: asInt(json['vehicle_id']),
      buyerId: asInt(json['buyer_id']),
      kind: TestDriveKind.fromApi(json['kind'] as String?),
      scheduledAt: parseApiDate(json['scheduled_at']) ?? DateTime.now(),
      status: TestDriveStatus.fromApi(json['status'] as String?),
      vehicle: VehicleModel.briefFromJson(json['vehicle']),
      note: asStringOrNull(json['note']),
      cancelReason: asStringOrNull(json['cancel_reason']),
      buyerName: asStringOrNull(buyer?['full_name']),
      buyerPhone: asStringOrNull(buyer?['phone']),
    );
  }

  static List<TestDrive> listFromJson(dynamic data) =>
      [for (final item in asMapList(data)) fromJson(item)];
}
