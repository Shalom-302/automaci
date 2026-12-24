import '../../domain/entities/auth_user.dart';

/// *Model* (DTO) de l'utilisateur.
///
/// Il étend l'entity [AuthUser] et ajoute la (dé)sérialisation JSON. Toute
/// la connaissance du format renvoyé par le backend reste confinée ici.
class UserModel extends AuthUser {
  const UserModel({
    required super.id,
    required super.phone,
    super.fullName,
    super.pseudo,
    super.roles,
  });

  factory UserModel.fromEntity(AuthUser user) => UserModel(
        id: user.id,
        phone: user.phone,
        fullName: user.fullName,
        pseudo: user.pseudo,
        roles: user.roles,
      );

  /// Construit un [UserModel] depuis le JSON de `/auth/me` ou de
  /// `verify-otp` (`user`).
  ///
  /// Le backend renvoie `full_name` (parfois seulement `firstname` /
  /// `lastname`) et les rôles sous la forme `roles: [{"name": "…"}]`.
  factory UserModel.fromJson(Map<String, dynamic> json) {
    var fullName = (json['full_name'] as String?)?.trim() ?? '';
    if (fullName.isEmpty) {
      final first = (json['firstname'] as String?)?.trim() ?? '';
      final last = (json['lastname'] as String?)?.trim() ?? '';
      fullName = '$first $last'.trim();
    }

    final rawId = json['id'];
    return UserModel(
      id: rawId is num ? rawId.toInt() : int.tryParse('$rawId') ?? 0,
      phone: (json['phone'] ?? '').toString(),
      fullName: fullName,
      pseudo: json['pseudo'] as String?,
      roles: parseRoles(json['roles']),
    );
  }

  /// Lit la liste des rôles, tolérante sur la forme : `[{"name": "admin"}]`
  /// (forme normale) ou `["admin"]`. Les noms sont mis en minuscules, les
  /// valeurs vides et les doublons sont écartés.
  static List<String> parseRoles(dynamic raw) {
    if (raw is! List) return const [];
    final roles = <String>[];
    for (final item in raw) {
      final name = item is Map ? item['name'] : item;
      if (name is! String) continue;
      final clean = name.trim().toLowerCase();
      if (clean.isNotEmpty && !roles.contains(clean)) roles.add(clean);
    }
    return roles;
  }

  /// Sérialise l'utilisateur au MÊME format que l'API (utilisé pour le
  /// cache local : `fromJson(toJson())` redonne le même utilisateur).
  Map<String, dynamic> toJson() => {
        'id': id,
        'phone': phone,
        'full_name': fullName,
        'pseudo': pseudo,
        'roles': [
          for (final role in roles) {'name': role},
        ],
      };
}
