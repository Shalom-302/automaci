import 'package:equatable/equatable.dart';

/// Position de l'appareil au moment d'une saisie : chaque preuve (fiche,
/// pièce) porte la sienne quand l'utilisateur l'autorise.
class GeoPosition extends Equatable {
  const GeoPosition({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;

  @override
  List<Object?> get props => [latitude, longitude];
}
