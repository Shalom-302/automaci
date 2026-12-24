import 'package:automaci/features/collaborator/domain/repositories/collaborator_repository.dart';
import 'package:automaci/features/garage/domain/repositories/garage_repository.dart';
import 'package:automaci/features/sales/domain/repositories/sale_repository.dart';
import 'package:automaci/features/test_drives/domain/repositories/test_drive_repository.dart';

/// Dépôts qui échouent au moindre appel : ils prouvent qu'une règle du
/// domaine a arrêté l'action AVANT tout appel réseau.
Never _unexpected(Invocation invocation) =>
    throw StateError('Appel inattendu au dépôt : ${invocation.memberName}');

class ThrowingSaleRepository implements SaleRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => _unexpected(invocation);
}

class ThrowingGarageRepository implements GarageRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => _unexpected(invocation);
}

class ThrowingCollaboratorRepository implements CollaboratorRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => _unexpected(invocation);
}

class ThrowingTestDriveRepository implements TestDriveRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => _unexpected(invocation);
}
