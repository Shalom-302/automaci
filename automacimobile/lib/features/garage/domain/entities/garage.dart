import 'package:equatable/equatable.dart';

/// Garage partenaire agréé : seul acteur habilité à produire un score.
class Garage extends Equatable {
  const Garage({
    required this.id,
    required this.name,
    required this.commune,
    this.address,
    this.phone,
    this.isActive = true,
  });

  final int id;
  final String name;
  final String commune;
  final String? address;
  final String? phone;
  final bool isActive;

  @override
  List<Object?> get props => [id, name, commune, address, phone, isActive];
}
