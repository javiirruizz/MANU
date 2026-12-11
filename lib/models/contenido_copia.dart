/// HU 47: lo que hay dentro de una copia de seguridad, listo para volver a
/// guardarlo en Firestore.
class ContenidoCopia {
  const ContenidoCopia({required this.creada, required this.colecciones});

  /// Cuándo se hizo la copia.
  final DateTime creada;

  /// Nombre de colección -> id del documento -> datos.
  final Map<String, Map<String, Map<String, dynamic>>> colecciones;

  int get documentos => colecciones.values.fold(0, (total, docs) => total + docs.length);
}
