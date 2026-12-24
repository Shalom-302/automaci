/// Toutes les réponses JSON du backend sont emballées dans une ENVELOPPE :
///
/// ```json
/// {"code": 200, "msg": "Succès", "data": { ... }}
/// ```
///
/// Ce fichier regroupe les deux fonctions (pures, donc faciles à tester) qui
/// la manipulent. L'intercepteur Dio les applique à chaque réponse : le reste
/// de l'app reçoit directement le contenu de `data`.
library;

/// Vrai si [body] a la forme de l'enveloppe du backend.
bool isEnvelope(dynamic body) =>
    body is Map && body.containsKey('code') && body.containsKey('msg');

/// Renvoie le contenu utile d'une réponse : `data` si [body] est une
/// enveloppe, sinon [body] inchangé (fichier, réponse déjà déballée…).
dynamic unwrapEnvelope(dynamic body) => isEnvelope(body) ? body['data'] : body;

/// Extrait le message d'erreur destiné à l'utilisateur.
///
/// Le backend met un message en français dans `msg`. On garde `detail`
/// (format FastAPI brut) en secours. Renvoie `null` si rien d'exploitable.
String? envelopeMessage(dynamic body) {
  if (body is! Map) return null;
  final msg = body['msg'];
  if (msg is String && msg.trim().isNotEmpty) return msg.trim();
  final detail = body['detail'];
  if (detail is String && detail.trim().isNotEmpty) return detail.trim();
  return null;
}
