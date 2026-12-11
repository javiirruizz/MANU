import 'dart:convert';

import 'package:file_picker/file_picker.dart';

/// HU 47: abre el selector de archivos y devuelve el texto del .json elegido
/// (null si se cancela). Sirve igual en web, escritorio y tablet.
Future<String?> elegirArchivoCopia() async {
  final resultado = await FilePicker.platform.pickFiles(
    dialogTitle: 'Elegir copia de seguridad',
    type: FileType.custom,
    allowedExtensions: const ['json'],
    withData: true,
  );
  final bytes = resultado?.files.single.bytes;
  if (bytes == null) {
    return null;
  }
  return utf8.decode(bytes);
}
