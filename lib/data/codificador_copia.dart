import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';

import '../models/contenido_copia.dart';

/// HU 47: convierte los datos de Firestore en el JSON de la copia (y al
/// revés, para restaurarla), calcula su huella (SHA-256) y lo trocea para
/// guardarlo. No toca la red.
class CodificadorCopia {
  const CodificadorCopia._();

  static const version = 1;

  /// Firestore limita cada documento a 1 MiB; 300.000 caracteres caben aunque
  /// todos ocupen 3 bytes.
  static const tamanoParte = 300000;

  /// [colecciones]: nombre de colección -> ruta del documento -> datos.
  static String aJson(
    Map<String, Map<String, Map<String, dynamic>>> colecciones,
    DateTime fecha,
  ) {
    return jsonEncode({
      'version': version,
      'creada': fecha.toIso8601String(),
      'colecciones': _convertir(colecciones),
    });
  }

  static int contarDocumentos(String json) {
    final datos = jsonDecode(json) as Map<String, dynamic>;
    final colecciones = datos['colecciones'] as Map<String, dynamic>;
    return colecciones.values.fold(
      0,
      (total, docs) => total + (docs as Map).length,
    );
  }

  static String huella(String json) {
    return sha256.convert(utf8.encode(json)).toString();
  }

  static List<String> trocear(String json) {
    return [
      for (var i = 0; i < json.length; i += tamanoParte)
        json.substring(i, (i + tamanoParte).clamp(0, json.length)),
    ];
  }

  /// Lee el JSON de una copia y devuelve los datos con sus tipos de Firestore
  /// (fechas, coordenadas y referencias). Lanza [FormatException] si el
  /// archivo no es una copia de MANU.
  /// [referencia]: crea la referencia a partir de su ruta (sin Firebase, null).
  static ContenidoCopia desdeJson(
    String json, {
    DocumentReference Function(String ruta)? referencia,
  }) {
    final Object? datos;
    try {
      datos = jsonDecode(json);
    } on FormatException {
      throw const FormatException(
        'El archivo no es una copia de seguridad de MANU.',
      );
    }
    if (datos is! Map ||
        datos['colecciones'] is! Map ||
        datos['version'] is! int) {
      throw const FormatException(
        'El archivo no es una copia de seguridad de MANU.',
      );
    }
    if ((datos['version'] as int) > version) {
      throw const FormatException(
        'La copia es de una versión más nueva de la aplicación.',
      );
    }

    final colecciones = <String, Map<String, Map<String, dynamic>>>{};
    for (final coleccion in (datos['colecciones'] as Map).entries) {
      final documentos = coleccion.value;
      if (documentos is! Map) {
        throw FormatException('La colección ${coleccion.key} está dañada.');
      }
      colecciones[coleccion.key.toString()] = {
        for (final doc in documentos.entries)
          doc.key.toString(): Map<String, dynamic>.from(
            _restaurar(doc.value, referencia) as Map,
          ),
      };
    }
    return ContenidoCopia(
      creada:
          DateTime.tryParse(datos['creada']?.toString() ?? '') ??
          DateTime.now(),
      colecciones: colecciones,
    );
  }

  static Object? _restaurar(
    Object? valor,
    DocumentReference Function(String ruta)? referencia,
  ) {
    if (valor is List) {
      return valor.map((v) => _restaurar(v, referencia)).toList();
    }
    if (valor is! Map) {
      return valor;
    }
    final tipo = valor['__tipo'];
    if (tipo == 'timestamp') {
      return Timestamp.fromDate(DateTime.parse(valor['valor'] as String));
    }
    if (tipo == 'geopoint') {
      return GeoPoint(
        (valor['latitud'] as num).toDouble(),
        (valor['longitud'] as num).toDouble(),
      );
    }
    if (tipo == 'referencia') {
      final ruta = valor['ruta'] as String;
      return referencia == null ? ruta : referencia(ruta);
    }
    return {
      for (final e in valor.entries)
        e.key.toString(): _restaurar(e.value, referencia),
    };
  }

  /// Los tipos propios de Firestore se guardan marcados para poder restaurarlos.
  static Object? _convertir(Object? valor) {
    if (valor is Timestamp) {
      return {
        '__tipo': 'timestamp',
        'valor': valor.toDate().toUtc().toIso8601String(),
      };
    }
    if (valor is DateTime) {
      return {'__tipo': 'timestamp', 'valor': valor.toUtc().toIso8601String()};
    }
    if (valor is GeoPoint) {
      return {
        '__tipo': 'geopoint',
        'latitud': valor.latitude,
        'longitud': valor.longitude,
      };
    }
    if (valor is DocumentReference) {
      return {'__tipo': 'referencia', 'ruta': valor.path};
    }
    if (valor is Map) {
      return {
        for (final e in valor.entries) e.key.toString(): _convertir(e.value),
      };
    }
    if (valor is Iterable) {
      return valor.map(_convertir).toList();
    }
    return valor;
  }
}
