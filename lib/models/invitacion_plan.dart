import 'package:cloud_firestore/cloud_firestore.dart';

/// HU 37.2: estado de la invitación de un alumno a un plan de tiempo libre.
enum EstadoInvitacionPlan {
  pendiente,
  aceptada,
  rechazada;

  static EstadoInvitacionPlan desdeTexto(Object? valor) =>
      EstadoInvitacionPlan.values.asNameMap()[valor?.toString()] ??
      EstadoInvitacionPlan.pendiente;
}

/// Invitación de un alumno (anfitrión) a un amigo para uno de sus planes de
/// tiempo libre. El id es `tareaId_invitadoId`: una sola invitación por amigo
/// y plan. Guarda una copia del nombre y la hora del plan para poder
/// enseñarla en los avisos sin leer la tarea.
class InvitacionPlan {
  const InvitacionPlan({
    required this.tareaId,
    required this.tareaNombre,
    required this.horaInicio,
    required this.horaFinal,
    required this.anfitrionId,
    required this.anfitrionNombre,
    required this.invitadoId,
    required this.invitadoNombre,
    required this.fecha,
    this.estado = EstadoInvitacionPlan.pendiente,
    this.fechaRespuesta,
  });

  final String tareaId;
  final String tareaNombre;
  final DateTime horaInicio;
  final DateTime horaFinal;
  final String anfitrionId;
  final String anfitrionNombre;
  final String invitadoId;
  final String invitadoNombre;
  final DateTime fecha; // cuándo se envió
  final EstadoInvitacionPlan estado;
  final DateTime? fechaRespuesta;

  String get id => idDe(tareaId, invitadoId);

  static String idDe(String tareaId, String invitadoId) =>
      '${tareaId}_$invitadoId';

  bool get estaPendiente => estado == EstadoInvitacionPlan.pendiente;
  bool get estaAceptada => estado == EstadoInvitacionPlan.aceptada;
  bool get estaRechazada => estado == EstadoInvitacionPlan.rechazada;

  /// Un plan que ya ha terminado no se puede aceptar.
  bool haCaducado(DateTime ahora) => !horaFinal.isAfter(ahora);

  InvitacionPlan copyWith({
    DateTime? fecha,
    EstadoInvitacionPlan? estado,
    DateTime? fechaRespuesta,
  }) {
    return InvitacionPlan(
      tareaId: tareaId,
      tareaNombre: tareaNombre,
      horaInicio: horaInicio,
      horaFinal: horaFinal,
      anfitrionId: anfitrionId,
      anfitrionNombre: anfitrionNombre,
      invitadoId: invitadoId,
      invitadoNombre: invitadoNombre,
      fecha: fecha ?? this.fecha,
      estado: estado ?? this.estado,
      fechaRespuesta: fechaRespuesta ?? this.fechaRespuesta,
    );
  }

  static DateTime? _fecha(dynamic v) {
    if (v is Timestamp) return v.toDate();
    if (v is DateTime) return v;
    return v == null ? null : DateTime.tryParse(v.toString());
  }

  factory InvitacionPlan.fromMap(Map<String, dynamic> m) {
    return InvitacionPlan(
      tareaId: (m['tareaId'] ?? '').toString(),
      tareaNombre: (m['tareaNombre'] ?? '').toString(),
      horaInicio: _fecha(m['horaInicio']) ?? DateTime.now(),
      horaFinal: _fecha(m['horaFinal']) ?? DateTime.now(),
      anfitrionId: (m['anfitrionId'] ?? '').toString(),
      anfitrionNombre: (m['anfitrionNombre'] ?? '').toString(),
      invitadoId: (m['invitadoId'] ?? '').toString(),
      invitadoNombre: (m['invitadoNombre'] ?? '').toString(),
      fecha: _fecha(m['fecha']) ?? DateTime.now(),
      estado: EstadoInvitacionPlan.desdeTexto(m['estado']),
      fechaRespuesta: _fecha(m['fechaRespuesta']),
    );
  }

  Map<String, dynamic> toMap() => {
    'tareaId': tareaId,
    'tareaNombre': tareaNombre,
    'horaInicio': Timestamp.fromDate(horaInicio),
    'horaFinal': Timestamp.fromDate(horaFinal),
    'anfitrionId': anfitrionId,
    'anfitrionNombre': anfitrionNombre,
    'invitadoId': invitadoId,
    'invitadoNombre': invitadoNombre,
    'estado': estado.name,
    'fecha': Timestamp.fromDate(fecha),
    if (fechaRespuesta != null)
      'fechaRespuesta': Timestamp.fromDate(fechaRespuesta!),
  };
}
