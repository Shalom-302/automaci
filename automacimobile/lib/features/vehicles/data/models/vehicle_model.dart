import '../../../../core/utils/api_date.dart';
import '../../../../core/utils/json_read.dart';
import '../../domain/entities/market.dart';
import '../../domain/entities/vehicle.dart';
import '../../domain/entities/vehicle_document.dart';
import '../../domain/entities/vehicle_filter.dart';

/// Conversions JSON ↔ entités du catalogue (noms de champs du contrat).
abstract final class VehicleModel {
  static Vehicle fromJson(Map<String, dynamic> json) {
    final owner = asMapOrNull(json['owner']);
    final inspection = asMapOrNull(json['inspection']);
    return Vehicle(
      id: asInt(json['id']),
      ownerId: asInt(json['owner_id'] ?? owner?['id']),
      brand: asString(json['brand']),
      model: asString(json['model']),
      year: asInt(json['year']),
      fuel: FuelType.fromApi(json['fuel'] as String?),
      transmission: Transmission.fromApi(json['transmission'] as String?),
      mileageKm: asInt(json['mileage_km']),
      price: asInt(json['price']),
      commune: asString(json['commune']),
      quartier: asStringOrNull(json['quartier']),
      origin: VehicleOrigin.fromApi(json['origin'] as String?),
      color: asStringOrNull(json['color']),
      description: asStringOrNull(json['description']),
      vin: asStringOrNull(json['vin']),
      photos: asStringList(json['photos']),
      videoUrl: asStringOrNull(json['video_url']),
      latitude: asDoubleOrNull(json['latitude']),
      longitude: asDoubleOrNull(json['longitude']),
      status: VehicleStatus.fromApi(json['status'] as String?),
      reviewNote: asStringOrNull(json['review_note']),
      publishedAt: parseApiDate(json['published_at']),
      isFeatured: asBool(json['is_featured']),
      inspectionScore: asIntOrNull(json['inspection_score']),
      inspectedBy: asStringOrNull(json['inspected_by']),
      inspectedAt: parseApiDate(json['inspected_at']),
      vinVerified: asBool(json['vin_verified']),
      customsVerified: asBool(json['customs_verified']),
      owner: owner == null
          ? null
          : VehicleOwner(
              id: asInt(owner['id']),
              fullName: asString(owner['full_name']),
              businessName: asStringOrNull(owner['business_name']),
              whatsapp: asStringOrNull(owner['whatsapp']),
              kycStatus: asString(owner['kyc_status'], 'en_attente'),
            ),
      isFavorite: asBool(json['is_favorite']),
      inspection: inspection == null
          ? null
          : InspectionSummary(
              score: asInt(inspection['score']),
              garage: asString(inspection['garage']),
              date: parseApiDate(inspection['date']),
              vinVerified: asBool(inspection['vin_verified']),
              customsVerified: asBool(inspection['customs_verified']),
              reportSha256: asStringOrNull(inspection['report_sha256']),
              sections: [
                for (final s in asMapList(inspection['sections']))
                  SectionScore(
                    key: asString(s['key']),
                    label: asString(s['label']),
                    score: asInt(s['score']),
                  ),
              ],
            ),
    );
  }

  static List<Vehicle> listFromJson(dynamic data) =>
      [for (final item in asMapList(data)) fromJson(item)];

  /// Page `{items, total, page, size}` ; `total` absent = longueur reçue.
  static VehiclePage pageFromJson(dynamic data, {int page = 1, int size = 20}) {
    final items = listFromJson(data);
    final json = asMapOrNull(data);
    return VehiclePage(
      items: items,
      total: asInt(json?['total'], items.length),
      page: asInt(json?['page'], page),
      size: asInt(json?['size'], size),
    );
  }

  /// Véhicule « résumé » joint à un essai, une inspection ou une vente.
  static VehicleBrief? briefFromJson(dynamic data) {
    final json = asMapOrNull(data);
    if (json == null) return null;
    final title = asStringOrNull(json['title']) ??
        [json['brand'], json['model'], json['year']]
            .where((p) => p != null)
            .join(' ');
    return VehicleBrief(
      id: asInt(json['id']),
      title: title,
      commune: asString(json['commune']),
      price: asIntOrNull(json['price']),
      photo: asStringList(json['photos']).firstOrNull ??
          asStringOrNull(json['photo']),
      vin: asStringOrNull(json['vin']),
    );
  }

  static VehicleDocument? documentFromJson(Map<String, dynamic> json) {
    final kind = VehicleDocumentKind.fromApi(json['kind'] as String?);
    if (kind == null) return null;
    return VehicleDocument(
      id: asInt(json['id']),
      kind: kind,
      sha256: asString(json['sha256']),
      uploadedAt: parseApiDate(json['uploaded_at']),
      latitude: asDoubleOrNull(json['latitude']),
      longitude: asDoubleOrNull(json['longitude']),
    );
  }

  static VehicleDocuments documentsFromJson(dynamic data) {
    final json = asMapOrNull(data) ?? const {};
    return VehicleDocuments(
      documents: [
        for (final d in asMapList(json['documents']))
          if (documentFromJson(d) case final doc?) doc,
      ],
      missing: [
        for (final k in asStringList(json['missing']))
          if (VehicleDocumentKind.fromApi(k) case final kind?) kind,
      ],
    );
  }

  static Cote coteFromJson(dynamic data) {
    final json = asMapOrNull(data) ?? const {};
    return Cote(
      count: asInt(json['count']),
      low: asIntOrNull(json['low']),
      median: asIntOrNull(json['median']),
      high: asIntOrNull(json['high']),
    );
  }

  static SearchAlert alertFromJson(Map<String, dynamic> json) => SearchAlert(
        id: asInt(json['id']),
        brand: asStringOrNull(json['brand']),
        model: asStringOrNull(json['model']),
        maxPrice: asIntOrNull(json['max_price']),
        commune: asStringOrNull(json['commune']),
        inspectedOnly: asBool(json['inspected_only']),
        isActive: json['is_active'] == null || asBool(json['is_active']),
      );

  static Map<String, dynamic> alertToJson(SearchAlert alert) => {
        if (alert.brand != null) 'brand': alert.brand,
        if (alert.model != null) 'model': alert.model,
        if (alert.maxPrice != null) 'max_price': alert.maxPrice,
        if (alert.commune != null) 'commune': alert.commune,
        'inspected_only': alert.inspectedOnly,
        'is_active': true,
      };
}
