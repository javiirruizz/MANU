import 'package:cloud_firestore/cloud_firestore.dart';

import 'tipo_consentimiento.dart';

/// HU 44 y 46: consentimientos de un alumno (colección consentimientos,
/// un documento por alumno). Lo que no está concedido cuenta como denegado.
class ConsentimientosAlumno {
  const ConsentimientosAlumno({required this.alumnoId, this.concedidos = const {}, this.actualizadoPor, this.actualizadoEn});

  final String alumnoId;
  final Set<TipoConsentimiento> concedidos;
  final String? actualizadoPor;
  final DateTime? actualizadoEn;

  bool concedido(TipoConsentimiento tipo) {
    return concedidos.contains(tipo);
  }

  ConsentimientosAlumno cambiar(TipoConsentimiento tipo, bool conceder, {required String porId, DateTime? fecha}) {
    final nuevos = {...concedidos};
    if (conceder) {
      nuevos.add(tipo);
    } else {
      nuevos.remove(tipo);
    }
    return ConsentimientosAlumno(alumnoId: alumnoId, concedidos: nuevos, actualizadoPor: porId, actualizadoEn: fecha ?? DateTime.now());
  }

  factory ConsentimientosAlumno.fromMap(String alumnoId, Map<String, dynamic> m) {
    final permisos = m['permisos'] is Map ? Map<String, dynamic>.from(m['permisos'] as Map) : const <String, dynamic>{};
    final concedidos = TipoConsentimiento.values.where((t) => permisos[t.name] == true).toSet();
    final fecha = m['actualizadoEn'];
    return ConsentimientosAlumno(
      alumnoId: alumnoId,
      concedidos: concedidos,
      actualizadoPor: m['actualizadoPor'] as String?,
      actualizadoEn: fecha is Timestamp ? fecha.toDate() : null,
    );
  }

  Map<String, dynamic> toMap() => {
    'alumnoId': alumnoId,
    'permisos': {for (final t in TipoConsentimiento.values) t.name: concedido(t)},
    'actualizadoPor': actualizadoPor,
    'actualizadoEn': actualizadoEn == null ? FieldValue.serverTimestamp() : Timestamp.fromDate(actualizadoEn!),
  };
}
