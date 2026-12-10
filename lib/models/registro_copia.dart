import 'package:cloud_firestore/cloud_firestore.dart';

import 'tipo_copia.dart';

/// HU 47: apunte del registro de copias de seguridad (el "log"): cuándo se
/// hizo, cómo, cuántos documentos guarda y si se comprobó que está bien.
class RegistroCopia {
  const RegistroCopia({required this.id, required this.fecha, required this.tipo, required this.correcta, this.documentos = 0, this.bytes = 0, this.checksum = '', this.partes = 0, this.error, this.porId = ''});

  final String id;
  final DateTime fecha;
  final TipoCopia tipo;
  final bool correcta;
  final int documentos;
  final int bytes;
  final String checksum; // SHA-256 del contenido, para comprobar que no se corrompe
  final int partes; // trozos en los que se guarda en Firestore
  final String? error;
  final String porId;

  String get nombreArchivo {
    String dos(int n) => n.toString().padLeft(2, '0');
    return 'copia_manu_${fecha.year}-${dos(fecha.month)}-${dos(fecha.day)}_${dos(fecha.hour)}${dos(fecha.minute)}.json';
  }

  factory RegistroCopia.fromMap(String id, Map<String, dynamic> m) {
    final fecha = m['fecha'];
    return RegistroCopia(
      id: id,
      fecha: fecha is Timestamp ? fecha.toDate() : DateTime.now(),
      tipo: TipoCopia.values.asNameMap()[m['tipo']] ?? TipoCopia.manual,
      correcta: m['correcta'] == true,
      documentos: (m['documentos'] as num?)?.toInt() ?? 0,
      bytes: (m['bytes'] as num?)?.toInt() ?? 0,
      checksum: m['checksum']?.toString() ?? '',
      partes: (m['partes'] as num?)?.toInt() ?? 0,
      error: m['error'] as String?,
      porId: m['porId']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toMap() => {
    'fecha': Timestamp.fromDate(fecha),
    'tipo': tipo.name,
    'correcta': correcta,
    'documentos': documentos,
    'bytes': bytes,
    'checksum': checksum,
    'partes': partes,
    'error': error,
    'porId': porId,
  };
}
