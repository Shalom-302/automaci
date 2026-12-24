/// Normalisation des numéros de téléphone, MIROIR de la règle du backend
/// (`backend/utils/phone.py`) : on obtient les chiffres au format
/// international, sans `+` (ex. `2250788016204`).
///
/// - `07 88 01 62 04`      → `2250788016204` (numéro ivoirien, indicatif ajouté)
/// - `+33 6 12 34 56 78`   → `33612345678`   (diaspora)
/// - `0033 6 12 34 56 78`  → `33612345678`
///
/// Renvoie `null` si le numéro n'est pas plausible (8 à 15 chiffres).
String? normalizePhone(String input, {String defaultCountryCode = '225'}) {
  final trimmed = input.trim();
  final hasPlus = trimmed.startsWith('+');
  var digits = trimmed.replaceAll(RegExp(r'[^0-9]'), '');

  if (!hasPlus) {
    if (digits.startsWith('00')) {
      digits = digits.substring(2);
    } else if (digits.startsWith('0')) {
      digits = '$defaultCountryCode$digits';
    }
  }

  if (digits.length < 8 || digits.length > 15) return null;
  return digits;
}

/// Affichage lisible d'un numéro normalisé : `2250788016204` →
/// `+225 07 88 01 62 04`. Les numéros étrangers sont simplement préfixés `+`.
String formatPhone(String? phone) {
  if (phone == null || phone.trim().isEmpty) return '';
  final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.startsWith('225') && digits.length == 13) {
    final local = digits.substring(3);
    final pairs = [
      for (var i = 0; i < local.length; i += 2) local.substring(i, i + 2),
    ];
    return '+225 ${pairs.join(' ')}';
  }
  return '+$digits';
}
