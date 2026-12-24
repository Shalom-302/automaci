import '../../../../core/error/exceptions.dart';
import '../../../../shared/mock/mock_store.dart';
import '../models/otp_models.dart';
import '../models/user_model.dart';
import 'auth_remote_data_source.dart';

/// Implémentation SIMULÉE de [AuthRemoteDataSource] (aucun backend requis).
///
/// - N'importe quel code à 6 chiffres est accepté (l'écran suggère `123456`).
/// - Les numéros de démonstration ouvrent chacun un rôle différent
///   (voir [demoAccounts]). Tout autre numéro crée un NOUVEAU compte
///   sans nom : on passe alors par l'étape « Votre nom complet ».
class AuthRemoteDataSourceMock implements AuthRemoteDataSource {
  /// Code suggéré à l'écran en mode démonstration.
  static const demoCode = '123456';

  /// Comptes de démonstration : numéro à saisir → utilisateur.
  static const demoAccounts = <UserModel>[
    UserModel(
      id: 1,
      phone: '2250700000001',
      fullName: 'Équipe AutomaCI',
      roles: ['admin'],
    ),
    UserModel(
      id: 2,
      phone: '2250700000002',
      fullName: 'Awa Koné',
      roles: ['user'],
    ),
    UserModel(
      id: 3,
      phone: '2250700000003',
      fullName: 'Parc Auto Riviera',
      roles: ['user', 'collaborator'],
    ),
    UserModel(
      id: 4,
      phone: '2250700000004',
      fullName: 'Koffi Yao',
      roles: ['user'],
    ),
    UserModel(
      id: 5,
      phone: '2250700000005',
      fullName: 'Garage Expert Marcory',
      roles: ['user', 'garage'],
    ),
    UserModel(
      id: 6,
      phone: '2250700000006',
      fullName: 'Centre Diag Cocody',
      roles: ['user', 'garage'],
    ),
  ];

  final MockStore _store = MockStore.instance;

  @override
  Future<OtpChallengeModel> requestOtp(String phone) async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    return OtpChallengeModel(phone: phone, expiresIn: 600, resendIn: 30);
  }

  @override
  Future<OtpSessionModel> verifyOtp({
    required String phone,
    required String code,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      throw const ServerException(
        message: 'Code incorrect. Vérifiez le message reçu sur WhatsApp.',
        statusCode: 400,
      );
    }
    final user = demoAccounts.where((u) => u.phone == phone).firstOrNull ??
        UserModel(id: 100, phone: phone, roles: const ['user']);
    _store.currentUser = user;
    return OtpSessionModel(
      accessToken: 'mock-access-token',
      refreshToken: 'mock-refresh-token',
      user: user,
    );
  }

  @override
  Future<UserModel> getCurrentUser() async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final user = _store.currentUser;
    // Après un redémarrage, le magasin en mémoire est vide : l'app garde
    // alors l'utilisateur enregistré sur l'appareil.
    if (user == null) throw const UnauthorizedException();
    return UserModel.fromEntity(user);
  }

  @override
  Future<void> updateFullName(String fullName) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    final user = _store.currentUser;
    if (user == null) throw const UnauthorizedException();
    _store.currentUser = user.copyWith(fullName: fullName);
  }

  @override
  Future<void> logout() async {
    _store.currentUser = null;
  }
}
