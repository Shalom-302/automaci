import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../config/app_environment.dart';
import '../../domain/upload_file.dart';
import '../../error/exceptions.dart';

/// Outils de transfert de fichiers partagés par les *datasources* distantes.

const _mimeByExtension = {
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
  'webp': 'image/webp',
  'pdf': 'application/pdf',
};

/// Corps `multipart/form-data` : le fichier sous la clé `file`, plus [fields].
FormData multipartOf(UploadFile file, [Map<String, dynamic> fields = const {}]) {
  final mime = _mimeByExtension[file.extension] ?? 'application/octet-stream';
  return FormData.fromMap({
    ...fields,
    'file': MultipartFile.fromBytes(
      file.bytes,
      filename: file.name,
      contentType: DioMediaType.parse(mime),
    ),
  });
}

/// Délais élargis pour un envoi de fichier (réseau mobile parfois lent).
Options get uploadOptions => Options(
      sendTimeout: AppEnvironment.uploadTimeout,
      receiveTimeout: AppEnvironment.uploadTimeout,
    );

/// Télécharge un fichier privé avec la session courante (flux binaire, sans
/// enveloppe). Les erreurs Dio sont laissées à l'appelant (`mapDioError`).
Future<PrivateFile> downloadPrivateFile(
  Dio dio,
  String path, {
  required String fileName,
}) async {
  final response = await dio.get<List<int>>(
    path,
    options: Options(
      responseType: ResponseType.bytes,
      receiveTimeout: AppEnvironment.uploadTimeout,
    ),
  );
  final bytes = response.data;
  if (bytes == null || bytes.isEmpty) {
    throw const ServerException(message: 'Le fichier reçu est vide.');
  }
  final type = response.headers.value(Headers.contentTypeHeader) ??
      'application/octet-stream';
  return PrivateFile(
    bytes: Uint8List.fromList(bytes),
    contentType: type.split(';').first.trim(),
    fileName: fileName,
  );
}

/// PDF minimal d'une page, pour les fichiers privés du mode démonstration.
PrivateFile demoPdf(String fileName, String title) {
  final content = 'BT /F1 16 Tf 60 760 Td (${title.replaceAll(RegExp(r'[()\\]'), '')}) Tj '
      '0 -28 Td /F1 11 Tf (Document de demonstration AutomaCI) Tj ET';
  final objects = [
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Contents 4 0 R '
        '/Resources << /Font << /F1 5 0 R >> >> >>',
    '<< /Length ${content.length} >>\nstream\n$content\nendstream',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
  ];
  final buffer = StringBuffer('%PDF-1.4\n');
  final offsets = <int>[];
  for (var i = 0; i < objects.length; i++) {
    offsets.add(buffer.length);
    buffer.write('${i + 1} 0 obj\n${objects[i]}\nendobj\n');
  }
  final xref = buffer.length;
  buffer.write('xref\n0 ${objects.length + 1}\n0000000000 65535 f \n');
  for (final offset in offsets) {
    buffer.write('${offset.toString().padLeft(10, '0')} 00000 n \n');
  }
  buffer.write(
    'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\n'
    'startxref\n$xref\n%%EOF\n',
  );
  return PrivateFile(
    bytes: Uint8List.fromList(buffer.toString().codeUnits),
    contentType: 'application/pdf',
    fileName: fileName,
  );
}
