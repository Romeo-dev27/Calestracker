import 'dart:io' show File;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

/// Enregistre un fichier : téléchargement sur le Web, sélecteur d'emplacement
/// sur mobile et ordinateur. Renvoie false si l'utilisateur annule.
Future<bool> saveBytes({
  required String fileName,
  required Uint8List bytes,
  required String extension,
  String dialogTitle = 'Enregistrer le fichier',
}) async {
  final path = await FilePicker.saveFile(
    dialogTitle: dialogTitle,
    fileName: fileName,
    type: FileType.custom,
    allowedExtensions: [extension],
    bytes: bytes,
  );
  if (kIsWeb) return true; // le navigateur télécharge directement
  final desktop = const {
    TargetPlatform.linux,
    TargetPlatform.windows,
    TargetPlatform.macOS,
  }.contains(defaultTargetPlatform);
  // Sur ordinateur, le sélecteur renvoie un chemin sans écrire le fichier.
  if (desktop && path != null) await File(path).writeAsBytes(bytes);
  return path != null;
}
