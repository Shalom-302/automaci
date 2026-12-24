import '../../../../core/constants/app_constants.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/storage/secure_storage_service.dart';
import '../../domain/entities/collaborator.dart';
import '../models/collaborator_model.dart';

/// Brouillon local du formulaire d'ajout de véhicule : conservé sur
/// l'appareil (stockage chiffré), repris à la réouverture, même hors réseau.
abstract interface class VehicleDraftLocalDataSource {
  Future<VehicleDraft?> read();
  Future<void> save(VehicleDraft draft);
  Future<void> clear();
}

class VehicleDraftLocalDataSourceImpl implements VehicleDraftLocalDataSource {
  VehicleDraftLocalDataSourceImpl(this._storage);

  final SecureStorageService _storage;

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } catch (_) {
      throw const CacheException(
        message: 'Le brouillon n\'a pas pu être enregistré sur l\'appareil.',
      );
    }
  }

  @override
  Future<VehicleDraft?> read() => _guard(() async =>
      CollaboratorModel.draftFromJson(await _storage.read(AppConstants.vehicleDraftKey)));

  @override
  Future<void> save(VehicleDraft draft) => _guard(
        () => _storage.write(
          AppConstants.vehicleDraftKey,
          CollaboratorModel.draftToJson(draft),
        ),
      );

  @override
  Future<void> clear() => _guard(() => _storage.delete(AppConstants.vehicleDraftKey));
}
