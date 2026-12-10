import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Web: se descarga con un enlace temporal, sin subir el archivo a ningún sitio.
Future<bool> guardarArchivoTexto(String nombre, String contenido) async {
  final blob = web.Blob([contenido.toJS].toJS, web.BlobPropertyBag(type: 'application/json'));
  final url = web.URL.createObjectURL(blob);
  final enlace = web.HTMLAnchorElement()
    ..href = url
    ..download = nombre;
  web.document.body?.append(enlace);
  enlace.click();
  enlace.remove();
  web.URL.revokeObjectURL(url);
  return true;
}
