import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:fpdart/fpdart.dart';

import '../../core/domain/upload_file.dart';
import '../../core/error/failures.dart';
import 'ui_kit.dart';

/// Ouvre le sélecteur de fichiers de l'appareil. Renvoie `null` si
/// l'utilisateur annule.
Future<UploadFile?> pickUpload({required List<String> extensions}) async {
  final result = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: extensions,
    withData: true,
  );
  final file = result?.files.firstOrNull;
  final bytes = file?.bytes;
  if (file == null || bytes == null) return null;
  return UploadFile(name: file.name, bytes: bytes);
}

const imageExtensions = ['jpg', 'jpeg', 'png', 'webp'];

/// Télécharge un fichier privé avec la session, puis le remet à
/// l'utilisateur : une image s'affiche, un PDF s'enregistre à l'emplacement
/// de son choix (il l'ouvre ensuite avec son lecteur habituel).
Future<void> openPrivateFile(
  BuildContext context,
  Future<Either<Failure, PrivateFile>> Function() load,
) async {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const Center(child: CircularProgressIndicator()),
  );
  final result = await load();
  if (!context.mounted) return;
  Navigator.of(context, rootNavigator: true).pop();

  final file = result.toNullable();
  if (file == null) {
    showMessage(context, result.getLeft().toNullable()?.message ?? 'Échec.');
    return;
  }
  if (file.isImage) {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: InteractiveViewer(child: Image.memory(file.bytes)),
      ),
    );
    return;
  }
  try {
    final path = await FilePicker.saveFile(
      dialogTitle: 'Enregistrer le document',
      fileName: file.fileName,
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
      bytes: file.bytes,
    );
    if (!context.mounted) return;
    showMessage(
      context,
      path == null
          ? 'Enregistrement annulé.'
          : 'Document enregistré : ouvrez-le depuis vos fichiers.',
    );
  } catch (_) {
    if (!context.mounted) return;
    showMessage(context, 'Le document n\'a pas pu être enregistré sur l\'appareil.');
  }
}
