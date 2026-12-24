/// Lecture tolérante des valeurs JSON renvoyées par l'API.
library;

int asInt(dynamic v, [int fallback = 0]) =>
    v is num ? v.round() : int.tryParse('$v') ?? fallback;

int? asIntOrNull(dynamic v) =>
    v == null ? null : (v is num ? v.round() : int.tryParse('$v'));

double? asDoubleOrNull(dynamic v) =>
    v == null ? null : (v is num ? v.toDouble() : double.tryParse('$v'));

String asString(dynamic v, [String fallback = '']) =>
    v == null ? fallback : '$v';

String? asStringOrNull(dynamic v) {
  if (v == null) return null;
  final text = '$v'.trim();
  return text.isEmpty ? null : text;
}

bool asBool(dynamic v) => v == true || v == 1 || v == 'true';

Map<String, dynamic>? asMapOrNull(dynamic v) =>
    v is Map ? v.cast<String, dynamic>() : null;

/// Liste d'objets, que la réponse soit une liste nue ou une page `{items}`.
List<Map<String, dynamic>> asMapList(dynamic v) {
  final list = v is Map ? v['items'] : v;
  if (list is! List) return const [];
  return [
    for (final item in list)
      if (item is Map) item.cast<String, dynamic>(),
  ];
}

List<String> asStringList(dynamic v) =>
    v is List ? [for (final item in v) '$item'] : const [];
