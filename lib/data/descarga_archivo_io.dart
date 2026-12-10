import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';

/// Móvil: el sistema guarda los bytes. Escritorio: solo devuelve la ruta
/// elegida y el archivo se escribe aquí.
Future<bool> guardarArchivoTexto(String nombre, String contenido) async {
  final bytes = utf8.encode(contenido);
  final ruta = await FilePicker.platform.saveFile(dialogTitle: 'Guardar copia de seguridad', fileName: nombre, type: FileType.custom, allowedExtensions: const ['json'], bytes: bytes);
  if (ruta == null) {
    return false;
  }

  if (!Platform.isAndroid && !Platform.isIOS) {
    await File(ruta).writeAsBytes(bytes);
  }
  return true;
}
