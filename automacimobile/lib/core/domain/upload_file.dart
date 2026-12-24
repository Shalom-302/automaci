import 'dart:typed_data';

/// Fichier choisi sur l'appareil, prêt à être téléversé (photo, pièce, PDF).
class UploadFile {
  const UploadFile({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;

  /// Extension en minuscules, sans le point (`jpg`, `pdf`…).
  String get extension {
    final dot = name.lastIndexOf('.');
    return dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  }

  bool get isPdf => extension == 'pdf';

  /// Formats acceptés pour une pièce privée.
  static const documentExtensions = ['jpg', 'jpeg', 'png', 'webp', 'pdf'];

  /// Taille maximale d'une pièce (10 Mo).
  static const int maxBytes = 10485760;
}

/// Fichier privé téléchargé avec la session de l'utilisateur.
class PrivateFile {
  const PrivateFile({
    required this.bytes,
    required this.contentType,
    required this.fileName,
  });

  final Uint8List bytes;
  final String contentType;
  final String fileName;

  bool get isImage => contentType.startsWith('image/');
}
