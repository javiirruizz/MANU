import 'package:cloud_firestore/cloud_firestore.dart';

import 'tipo_consentimiento.dart';

/// HU 46: apunte del historial de consentimientos (quién dio o quitó qué y
/// cuándo). Sirve para demostrar el cumplimiento del RGPD.
class CambioConsentimiento {
  const CambioConsentimiento({required this.alumnoId, required this.tipo, required this.concedido, required this.porId, required this.porNombre, required this.fecha});

  final String alumnoId;
  final TipoConsentimiento tipo;
  final bool concedido;
  final String porId;
  final String porNombre;
  final DateTime fecha;

  factory CambioConsentimiento.fromMap(Map<String, dynamic> m) {
    final fecha = m['fecha'];
    return CambioConsentimiento(
      alumnoId: m['alumnoId']?.toString() ?? '',
      tipo: TipoConsentimiento.values.asNameMap()[m['tipo']] ?? TipoConsentimiento.redSocial,
      concedido: m['concedido'] == true,
      porId: m['porId']?.toString() ?? '',
      porNombre: m['porNombre']?.toString() ?? '',
      fecha: fecha is Timestamp ? fecha.toDate() : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
    'alumnoId': alumnoId,
    'tipo': tipo.name,
    'concedido': concedido,
    'porId': porId,
    'porNombre': porNombre,
    'fecha': Timestamp.fromDate(fecha),
  };
}
