import 'package:cloud_firestore/cloud_firestore.dart';

import 'tipo_comida.dart';

enum EstadoAsistencia { presente, ausente }

String claveDia(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

class RegistroAsistencia {
  const RegistroAsistencia({
    required this.alumnoId,
    required this.alumnoNombre,
    required this.dia,
    required this.estado,
    this.aula = '',
    this.registradoPor = '',
    this.registradoPorNombre = '',
    this.registradoEn,
    this.tipoComida,
  });

  final String alumnoId;
  final String alumnoNombre;
  final String dia; // yyyy-MM-dd
  final EstadoAsistencia estado;
  final String aula;
  final String registradoPor;
  final String registradoPorNombre;
  final DateTime? registradoEn;

  /// Menú elegido hoy (null = el de siempre del alumno).
  final TipoComida? tipoComida;

  /// Un solo documento por alumno y día.
  static String idDoc(String dia, String alumnoId) => '${dia}_$alumnoId';

  factory RegistroAsistencia.fromMap(Map<String, dynamic> m) =>
      RegistroAsistencia(
        alumnoId: m['alumnoId'] ?? '',
        alumnoNombre: m['alumnoNombre'] ?? '',
        dia: m['dia'] ?? '',
        estado:
            EstadoAsistencia.values.asNameMap()[m['estado']] ??
            EstadoAsistencia.presente,
        aula: m['aula'] ?? '',
        registradoPor: m['registradoPor'] ?? '',
        registradoPorNombre: m['registradoPorNombre'] ?? '',
        // Hasta que el servidor confirma el sello de tiempo llega null
        registradoEn: m['registradoEn'] is Timestamp
            ? (m['registradoEn'] as Timestamp).toDate()
            : null,
        tipoComida: m['tipoComida'] == null
            ? null
            : TipoComida.desde(m['tipoComida']),
      );
}
