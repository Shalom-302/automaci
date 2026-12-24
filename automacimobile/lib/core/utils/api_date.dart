/// Lecture des dates renvoyées par l'API.
///
/// Le backend peut renvoyer deux formats :
/// - ISO 8601 : `2026-01-15T14:30:00Z` ou `2026-01-15T14:30:00+00:00` ;
/// - « simple » : `2026-01-15 14:30:00` (sans fuseau), exprimé à l'heure
///   d'Abidjan, qui est en UTC toute l'année.
///
/// Dans les deux cas on renvoie une date à l'heure LOCALE du téléphone.
/// Renvoie `null` si la valeur est absente ou illisible.
DateTime? parseApiDate(dynamic value) {
  if (value is! String) return null;
  final raw = value.trim();
  if (raw.isEmpty) return null;

  // Un fuseau explicite (Z, +hh:mm, -hh:mm) est présent à la fin ?
  final hasZone = RegExp(r'(Z|[+-]\d{2}:?\d{2})$').hasMatch(raw);
  final iso = raw.contains('T') ? raw : raw.replaceFirst(' ', 'T');
  final parsed = DateTime.tryParse(hasZone ? iso : '${iso}Z');
  return parsed?.toLocal();
}
