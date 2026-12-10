/// HU 47: guarda un archivo de texto en el dispositivo (descarga en la web,
/// diálogo de "Guardar como" en el resto). Devuelve false si se cancela.
library;

export 'descarga_archivo_io.dart' if (dart.library.js_interop) 'descarga_archivo_web.dart';
