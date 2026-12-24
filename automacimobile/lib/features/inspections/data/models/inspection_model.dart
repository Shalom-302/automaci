import '../../../../core/utils/api_date.dart';
import '../../../../core/utils/json_read.dart';
import '../../../vehicles/data/models/vehicle_model.dart';
import '../../../vehicles/domain/entities/vehicle.dart';
import '../../../vehicles/domain/entities/vehicle_document.dart';
import '../../domain/entities/inspection.dart';

abstract final class InspectionModel {
  static Inspection fromJson(Map<String, dynamic> json) {
    final garage = asMapOrNull(json['garage']);
    final vehicle = asMapOrNull(json['vehicle']);
    return Inspection(
      id: asInt(json['id']),
      vehicleId: asInt(json['vehicle_id'] ?? vehicle?['id']),
      buyerId: asInt(json['buyer_id']),
      price: asInt(json['price']),
      status: InspectionStatus.fromApi(json['status'] as String?),
      vehicle: VehicleModel.briefFromJson(vehicle),
      garageId: asIntOrNull(json['garage_id'] ?? garage?['id']),
      garageName:
          asStringOrNull(json['garage_name']) ?? asStringOrNull(garage?['name']),
      paymentReference: asStringOrNull(json['payment_reference']),
      paidAt: parseApiDate(json['paid_at']),
      assignedAt: parseApiDate(json['assigned_at']),
      startedAt: parseApiDate(json['started_at']),
      reportAt: parseApiDate(json['report_at']),
      certifiedAt: parseApiDate(json['certified_at']),
      grid: gridFromJson(json['grid']),
      score: asIntOrNull(json['score']),
      obdCodes: asStringList(json['obd_codes']),
      realMileageKm: asIntOrNull(json['real_mileage_km']),
      vinVerified: asBool(json['vin_verified']),
      customsVerified: asBool(json['customs_verified']),
      summary: asStringOrNull(json['summary']),
      reportSha256: asStringOrNull(json['report_sha256']),
      hasReport: asBool(json['has_report']) ||
          asStringOrNull(json['report_sha256']) != null,
      sections: [
        for (final s in asMapList(json['sections']))
          SectionScore(
            key: asString(s['key']),
            label: asString(s['label']),
            score: asInt(s['score']),
          ),
      ],
      timeline: [
        for (final s in asMapList(json['timeline']))
          TimelineStep(
            key: asString(s['key']),
            label: asString(s['label']),
            done: asBool(s['done']),
            at: parseApiDate(s['at']),
          ),
      ],
      documents: [
        for (final d in asMapList(json['documents'] ?? vehicle?['documents']))
          if (VehicleDocumentKind.fromApi(d['kind'] as String?) case final kind?)
            MissionDocument(id: asInt(d['id']), kind: kind),
      ],
      createdAt: parseApiDate(json['created_time']),
    );
  }

  static List<Inspection> listFromJson(dynamic data) =>
      [for (final item in asMapList(data)) fromJson(item)];

  static Map<String, PointEntry> gridFromJson(dynamic data) {
    if (data is! Map) return const {};
    return {
      for (final entry in data.entries)
        if (entry.value is Map)
          '${entry.key}': PointEntry(
            result: PointResult.fromApi((entry.value as Map)['result'] as String?),
            note: asStringOrNull((entry.value as Map)['note']),
          ),
    };
  }

  static Map<String, dynamic> gridToJson(Map<String, PointEntry> grid) => {
        for (final entry in grid.entries)
          entry.key: {
            'result': entry.value.result.apiValue,
            if (entry.value.note?.trim().isNotEmpty ?? false)
              'note': entry.value.note!.trim(),
          },
      };

  static Map<String, dynamic> submissionToJson(GridSubmission s) => {
        'grid': gridToJson(s.grid),
        'obd_codes': s.obdCodes,
        'real_mileage_km': s.realMileageKm,
        'vin_verified': s.vinVerified,
        'customs_verified': s.customsVerified,
        'summary': s.summary,
      };

  static List<GridSection> templateFromJson(dynamic data) => [
        for (final s in asMapList(data))
          GridSection(
            key: asString(s['key']),
            label: asString(s['label']),
            points: [
              for (final p in asMapList(s['points']))
                GridPoint(code: asString(p['code']), label: asString(p['label'])),
            ],
          ),
      ];
}
