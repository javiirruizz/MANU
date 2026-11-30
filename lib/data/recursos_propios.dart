import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

/// Pictogramas propios del colegio: los que se suben a la biblioteca de
/// pictogramas (HU 05). Se cargan una vez y se buscan por su nombre.
///
/// Los pictogramas ya no se eligen a mano: para un texto ("Comedor",
/// "Lentejas"...) se usa primero el propio del colegio con ese nombre y,
/// si no hay, el mejor de ARASAAC.
class RecursosPropios {
  RecursosPropios._();

  static final instance = RecursosPropios._();

  Future<Map<String, String>>? _porNombre;

  /// Si hay Firebase (en la app siempre; en los tests no).
  bool get disponible => Firebase.apps.isNotEmpty;

  /// URL del pictograma propio cuyo nombre coincide con [texto], o null.
  Future<String?> buscarUrl(String texto) async {
    final mapa = await (_porNombre ??= _cargar());
    return mapa[normalizar(texto)];
  }

  /// Vuelve a leer la biblioteca (por ejemplo, después de subir uno nuevo).
  void recargar() => _porNombre = null;

  /// Minúsculas, sin tildes y sin espacios sobrantes.
  static String normalizar(String texto) {
    const conTilde = 'áéíóúüàèìòù';
    const sinTilde = 'aeiouuaeiou';
    final buffer = StringBuffer();
    for (final c in texto.trim().toLowerCase().split('')) {
      final i = conTilde.indexOf(c);
      buffer.write(i == -1 ? c : sinTilde[i]);
    }
    return buffer.toString().replaceAll(RegExp(r'\s+'), ' ');
  }

  Future<Map<String, String>> _cargar() async {
    if (Firebase.apps.isEmpty) return const {};
    try {
      final snap = await FirebaseFirestore.instance
          .collection('pictogramas')
          .where('esDeArasaac', isEqualTo: false)
          .get();
      final mapa = <String, String>{};
      for (final d in snap.docs) {
        final nombre = (d.data()['nombre'] ?? '').toString();
        final url = (d.data()['imagenUrl'] ?? '').toString();
        // Solo imágenes que se puedan mostrar desde la red
        if (nombre.trim().isEmpty || !url.startsWith('http')) continue;
        mapa[normalizar(nombre)] = url;
      }
      return mapa;
    } catch (_) {
      // Sin permiso o sin conexión: se usa solo ARASAAC
      _porNombre = null;
      return const {};
    }
  }
}
