import 'package:cloud_firestore/cloud_firestore.dart';

/// HU 37.2: estado de la invitación de un alumno a un plan de tiempo libre.
/// HU 39: el invitado también puede proponer otra cosa ([contrapropuesta]) y
/// el anfitrión la acepta ([aceptada]) o dice "ahora no"
/// ([contrapropuestaRechazada]).
enum EstadoInvitacionPlan {
  pendiente,
  aceptada,
  rechazada,
  contrapropuesta,
  contrapropuestaRechazada;

  static EstadoInvitacionPlan desdeTexto(Object? valor) =>
      EstadoInvitacionPlan.values.asNameMap()[valor?.toString()] ??
      EstadoInvitacionPlan.pendiente;
}

/// Invitación de un alumno (anfitrión) a un amigo para uno de sus planes de
/// tiempo libre. El id es `tareaId_invitadoId`: una sola invitación por amigo
/// y plan. Guarda una copia del nombre y la hora del plan para poder
/// enseñarla en los avisos sin leer la tarea.
///
/// HU 39: el invitado puede contestar con una alternativa (otra actividad u
/// otro lugar). Lo propuesto va en [propuestaActividad] y [propuestaLugar];
/// `null` quiere decir "eso lo dejo como está".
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
    this.lugar = '',
    this.propuestaActividad,
    this.propuestaLugar,
    this.fechaPropuesta,
  });

  /// Más largo que esto no cabe en una tarjeta de la agenda.
  static const int maxTexto = 60;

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

  /// Dónde es el plan (vacío si el anfitrión no lo ha dicho).
  final String lugar;

  /// HU 39: otra actividad que propone el invitado, o null si no la cambia.
  final String? propuestaActividad;

  /// HU 39: otro lugar que propone el invitado, o null si no lo cambia.
  final String? propuestaLugar;

  /// HU 39: cuándo mandó el invitado su alternativa.
  final DateTime? fechaPropuesta;

  String get id => idDe(tareaId, invitadoId);

  static String idDe(String tareaId, String invitadoId) =>
      '${tareaId}_$invitadoId';

  bool get estaPendiente => estado == EstadoInvitacionPlan.pendiente;
  bool get estaAceptada => estado == EstadoInvitacionPlan.aceptada;
  bool get estaRechazada => estado == EstadoInvitacionPlan.rechazada;
  bool get estaContrapropuesta =>
      estado == EstadoInvitacionPlan.contrapropuesta;
  bool get estaContrapropuestaRechazada =>
      estado == EstadoInvitacionPlan.contrapropuestaRechazada;

  /// Tras un "ahora no" (del invitado o del anfitrión) se puede volver a invitar.
  bool get permiteReinvitar => estaRechazada || estaContrapropuestaRechazada;

  bool get cambiaActividad => propuestaActividad != null;
  bool get cambiaLugar => propuestaLugar != null;
  bool get tieneAlternativa => cambiaActividad || cambiaLugar;

  /// Cómo queda la actividad y el lugar si se acepta la alternativa.
  String get actividadFinal => propuestaActividad ?? tareaNombre;
  String get lugarFinal => propuestaLugar ?? lugar;

  /// "«Cine» en «Nervión»" (o solo "«Cine»" si no hay lugar).
  String get textoPlanFinal => lugarFinal.isEmpty
      ? '«$actividadFinal»'
      : '«$actividadFinal» en «$lugarFinal»';

  /// Limpia lo que escribe el invitado: sin espacios de más y, si no cambia
  /// nada respecto a [original] (da igual mayúsculas o minúsculas), null.
  static String? alternativaDe(String? escrito, String original) {
    final limpio = (escrito ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');
    if (limpio.isEmpty) return null;
    if (limpio.toLowerCase() == original.trim().toLowerCase()) return null;
    return limpio;
  }

  /// Un plan que ya ha terminado no se puede aceptar.
  bool haCaducado(DateTime ahora) => !horaFinal.isAfter(ahora);

  InvitacionPlan copyWith({
    String? tareaNombre,
    String? lugar,
    DateTime? fecha,
    EstadoInvitacionPlan? estado,
    DateTime? fechaRespuesta,
    String? propuestaActividad,
    String? propuestaLugar,
    DateTime? fechaPropuesta,
  }) {
    return InvitacionPlan(
      tareaId: tareaId,
      tareaNombre: tareaNombre ?? this.tareaNombre,
      horaInicio: horaInicio,
      horaFinal: horaFinal,
      anfitrionId: anfitrionId,
      anfitrionNombre: anfitrionNombre,
      invitadoId: invitadoId,
      invitadoNombre: invitadoNombre,
      fecha: fecha ?? this.fecha,
      estado: estado ?? this.estado,
      fechaRespuesta: fechaRespuesta ?? this.fechaRespuesta,
      lugar: lugar ?? this.lugar,
      propuestaActividad: propuestaActividad ?? this.propuestaActividad,
      propuestaLugar: propuestaLugar ?? this.propuestaLugar,
      fechaPropuesta: fechaPropuesta ?? this.fechaPropuesta,
    );
  }

  static String? _texto(dynamic v) {
    final t = v?.toString().trim() ?? '';
    return t.isEmpty ? null : t;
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
      lugar: (m['lugar'] ?? '').toString(),
      propuestaActividad: _texto(m['propuestaActividad']),
      propuestaLugar: _texto(m['propuestaLugar']),
      fechaPropuesta: _fecha(m['fechaPropuesta']),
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
    'lugar': lugar,
    if (propuestaActividad != null) 'propuestaActividad': propuestaActividad,
    if (propuestaLugar != null) 'propuestaLugar': propuestaLugar,
    if (fechaPropuesta != null)
      'fechaPropuesta': Timestamp.fromDate(fechaPropuesta!),
  };
}
