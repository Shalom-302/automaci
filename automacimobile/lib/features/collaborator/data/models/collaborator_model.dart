import 'dart:convert';

import '../../../../core/utils/api_date.dart';
import '../../../../core/utils/json_read.dart';
import '../../../vehicles/domain/entities/vehicle.dart';
import '../../domain/entities/collaborator.dart';

abstract final class CollaboratorModel {
  static CollaboratorProfile? profileFromJson(dynamic data) {
    final json = asMapOrNull(data);
    if (json == null) return null;
    return CollaboratorProfile(
      id: asInt(json['id']),
      kind: CollaboratorKind.fromApi(json['kind'] as String?),
      businessName: asStringOrNull(json['business_name']),
      zone: asStringOrNull(json['zone']),
      whatsapp: asStringOrNull(json['whatsapp']),
      kycStatus: KycStatus.fromApi(json['kyc_status'] as String?),
      kycNote: asStringOrNull(json['kyc_note']),
      charterAcceptedAt: parseApiDate(json['charter_accepted_at']),
      documents: [
        for (final d in asMapList(json['documents']))
          if (KycDocumentKind.fromApi(d['kind'] as String?) case final kind?)
            KycDocument(
              kind: kind,
              uploadedAt: parseApiDate(d['uploaded_at']),
              sha256: asString(d['sha256']),
            ),
      ],
    );
  }

  static CollaboratorDashboard dashboardFromJson(dynamic data) {
    final json = asMapOrNull(data) ?? const {};
    final byStatus = asMapOrNull(json['vehicles_by_status']) ?? const {};
    final commissions = asMapOrNull(json['commissions']) ?? const {};
    return CollaboratorDashboard(
      vehiclesByStatus: {
        for (final status in VehicleStatus.values)
          if (byStatus[status.apiValue] != null)
            status: asInt(byStatus[status.apiValue]),
      },
      testDrivesPending: asInt(json['test_drives_pending']),
      salesOpen: asInt(json['sales_open']),
      commissionEstimee: asInt(commissions['estimee']),
      commissionValidee: asInt(commissions['validee']),
      commissionPayee: asInt(commissions['payee']),
    );
  }

  /// Corps de `POST/PUT /collaborator/vehicles` (champs Vehicle du contrat).
  static Map<String, dynamic> inputToJson(VehicleInput input) {
    String? clean(String? v) => (v == null || v.trim().isEmpty) ? null : v.trim();
    return {
      'brand': input.brand.trim(),
      'model': input.model.trim(),
      'year': input.year,
      'fuel': input.fuel.apiValue,
      'transmission': input.transmission.apiValue,
      'mileage_km': input.mileageKm,
      'price': input.price,
      'commune': input.commune.trim(),
      'quartier': clean(input.quartier),
      'origin': input.origin.apiValue,
      'color': clean(input.color),
      'description': clean(input.description),
      'vin': clean(input.vin)?.toUpperCase(),
      'video_url': clean(input.videoUrl),
      // Position absente : on ne l'envoie pas, pour ne pas effacer la précédente.
      if (input.latitude != null) 'latitude': input.latitude,
      if (input.longitude != null) 'longitude': input.longitude,
    };
  }

  static String draftToJson(VehicleDraft draft) => jsonEncode({
        'fields': draft.fields,
        'saved_at': draft.savedAt.toUtc().toIso8601String(),
        'pending_sync': draft.pendingSync,
      });

  static VehicleDraft? draftFromJson(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final json = asMapOrNull(jsonDecode(raw));
      final fields = asMapOrNull(json?['fields']);
      if (json == null || fields == null) return null;
      return VehicleDraft(
        fields: {for (final e in fields.entries) e.key: '${e.value}'},
        savedAt: parseApiDate(json['saved_at']) ?? DateTime.now(),
        pendingSync: asBool(json['pending_sync']),
      );
    } on FormatException {
      return null;
    }
  }
}
