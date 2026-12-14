import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

/// HU 41: archivo elegido por el alumno antes de subirlo a la galería.
class ArchivoFoto {
  const ArchivoFoto({required this.nombre, required this.bytes});

  final String nombre;
  final Uint8List bytes;
}

/// HU 41: una foto de la galería (colección `fotosGaleria`).
///
/// - Sin etiquetas es **privada**: solo la ve quien la subió.
/// - Con etiquetas es **compartida**: la ve quien la subió y los alumnos
///   etiquetados, y nadie más.
class FotoGaleria {
  const FotoGaleria({
    required this.id,
    required this.propietarioId,
    required this.propietarioNombre,
    required this.url,
    required this.fecha,
    this.tareaId = '',
    this.tareaNombre = '',
    this.etiquetadosIds = const [],
    this.etiquetadosNombres = const {},
  });

  final String id;
  final String propietarioId;
  final String propietarioNombre;
  final String url;
  final DateTime fecha;

  /// Plan de tiempo libre tras el que se subió la foto (puede estar vacío).
  final String tareaId;
  final String tareaNombre;

  final List<String> etiquetadosIds;

  /// Nombre de cada etiquetado, por id (para enseñarlo sin más consultas).
  final Map<String, String> etiquetadosNombres;

  bool get esCompartida => etiquetadosIds.isNotEmpty;
  bool get esPrivada => !esCompartida;

  bool esDe(String usuarioId) => propietarioId == usuarioId;
  bool estaEtiquetado(String usuarioId) => etiquetadosIds.contains(usuarioId);

  /// Solo la ven quien la subió y los etiquetados.
  bool puedeVer(String usuarioId) => esDe(usuarioId) || estaEtiquetado(usuarioId);

  FotoGaleria copyWith({
    List<String>? etiquetadosIds,
    Map<String, String>? etiquetadosNombres,
  }) {
    return FotoGaleria(
      id: id,
      propietarioId: propietarioId,
      propietarioNombre: propietarioNombre,
      url: url,
      fecha: fecha,
      tareaId: tareaId,
      tareaNombre: tareaNombre,
      etiquetadosIds: etiquetadosIds ?? this.etiquetadosIds,
      etiquetadosNombres: etiquetadosNombres ?? this.etiquetadosNombres,
    );
  }

  factory FotoGaleria.fromMap(String id, Map<String, dynamic> m) {
    final fecha = m['fecha'];
    final nombres = m['etiquetadosNombres'];
    return FotoGaleria(
      id: id,
      propietarioId: (m['propietarioId'] ?? '') as String,
      propietarioNombre: (m['propietarioNombre'] ?? '') as String,
      url: (m['url'] ?? '') as String,
      fecha: fecha is Timestamp
          ? fecha.toDate()
          : fecha is DateTime
          ? fecha
          : DateTime.fromMillisecondsSinceEpoch(0),
      tareaId: (m['tareaId'] ?? '') as String,
      tareaNombre: (m['tareaNombre'] ?? '') as String,
      etiquetadosIds: List<String>.from(m['etiquetadosIds'] ?? const []),
      etiquetadosNombres: nombres is Map
          ? {for (final e in nombres.entries) e.key.toString(): e.value.toString()}
          : const {},
    );
  }

  Map<String, dynamic> toMap() => {
    'propietarioId': propietarioId,
    'propietarioNombre': propietarioNombre,
    'url': url,
    'fecha': Timestamp.fromDate(fecha),
    'tareaId': tareaId,
    'tareaNombre': tareaNombre,
    'etiquetadosIds': etiquetadosIds,
    'etiquetadosNombres': etiquetadosNombres,
  };
}
