import '../../../../core/utils/api_date.dart';
import '../../../../core/utils/json_read.dart';
import '../../../vehicles/data/models/vehicle_model.dart';
import '../../domain/entities/sale.dart';

abstract final class SaleModel {
  static Sale fromJson(Map<String, dynamic> json) => Sale(
        id: asInt(json['id']),
        vehicleId: asInt(json['vehicle_id']),
        buyerId: asInt(json['buyer_id']),
        collaboratorId: asInt(json['collaborator_id']),
        agreedPrice: asInt(json['agreed_price']),
        paymentMethod: PaymentMethod.fromApi(json['payment_method'] as String?),
        buyerFullName: asString(json['buyer_full_name']),
        buyerIdNumber: asString(json['buyer_id_number']),
        status: SaleStatus.fromApi(json['status'] as String?),
        vehicle: VehicleModel.briefFromJson(json['vehicle']),
        sellerFullName: asStringOrNull(json['seller_full_name']),
        sellerIdNumber: asStringOrNull(json['seller_id_number']),
        concludedAt: parseApiDate(json['concluded_at']),
        deedSha256: asStringOrNull(json['deed_sha256']),
        commissionRate: asDoubleOrNull(json['commission_rate']) ?? 0,
        commissionAmount: asInt(json['commission_amount']),
        commissionStatus:
            CommissionStatus.fromApi(json['commission_status'] as String?),
        createdAt: parseApiDate(json['created_time']),
      );

  static List<Sale> listFromJson(dynamic data) =>
      [for (final item in asMapList(data)) fromJson(item)];
}
