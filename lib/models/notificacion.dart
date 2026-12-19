import 'package:cloud_firestore/cloud_firestore.dart';

class Notificacion {
  static const String tipoAviso = 'aviso';
  static const String tipoAutorizacionActividad = 'autorizacion_actividad';
  static const String tipoAutorizacionPermitida = 'autorizacion_permitida';
  static const String tipoSolicitudAmistad = 'solicitud_amistad';
  static const String tipoInvitacionPlan = 'invitacion_plan';
  static const String tipoRespuestaInvitacionOcio = 'respuesta_invitacion_ocio';

  /// HU 39: el invitado propone otra actividad u otro lugar; el anfitrión
  /// contesta con "Sí" o "Ahora no".
  static const String tipoContrapropuestaPlan = 'contrapropuesta_plan';

  /// HU 39: aviso solo informativo sobre un plan (te han aceptado o rechazado
  /// la alternativa, o el plan al que vas ha cambiado).
  static const String tipoAvisoPlan = 'aviso_plan';

  /// El profesor avisa a las familias de que ya está el menú del mes.
  static const String tipoMenuMensual = 'menu_mensual';

  String idNotificacion;
  String idTarea;
  List<String> idAlumnos; // Vector de alumnos a los que va dirigida
  List<String> idFamiliares; // Vector de familiares a los que va dirigida
  DateTime fecha;
  DateTime hora;
  String? periodicidad;
  int? numeroPeriodicidad;

  // Campos para notificaciones push personalizadas (HU 35 y HU 36)
  String titulo;
  String mensaje;
  String? pictogramaId;
  String? pictogramaUrl;
  String? emisorId;
  String? emisorNombre;
  bool urgente;
  List<String> leidaPor;

  // Campos para solicitudes de autorización familiar de actividades (HU 42)
  String tipo;
  String? alumnoObjetivoId;
  String? alumnoObjetivoNombre;
  String? estadoAutorizacion; // 'pendiente', 'permitido', 'denegado'
  String? autorizadoPorId;
  DateTime? fechaAutorizacion;

  String? referenciaId;

  Notificacion({
    required this.idNotificacion,
    this.idTarea = '',
    this.idAlumnos = const [],
    this.idFamiliares = const [],
    required this.fecha,
    DateTime? hora,
    this.periodicidad,
    this.numeroPeriodicidad,
    this.titulo = 'Aviso del tutor',
    this.mensaje = '',
    this.pictogramaId,
    this.pictogramaUrl,
    this.emisorId,
    this.emisorNombre,
    this.urgente = true,
    this.leidaPor = const [],
    this.tipo = tipoAviso,
    this.alumnoObjetivoId,
    this.alumnoObjetivoNombre,
    this.estadoAutorizacion,
    this.autorizadoPorId,
    this.fechaAutorizacion,
    this.referenciaId,
  }) : hora = hora ?? fecha;

  bool estaLeidaPor(String usuarioId) => leidaPor.contains(usuarioId);

  bool get esSolicitudAutorizacion => tipo == tipoAutorizacionActividad;
  bool get esSolicitudAmistad => tipo == tipoSolicitudAmistad;
  bool get esInvitacionPlan => tipo == tipoInvitacionPlan;
  bool get esRespuestaInvitacionOcio => tipo == tipoRespuestaInvitacionOcio;
  bool get esContrapropuestaPlan => tipo == tipoContrapropuestaPlan;

  bool get requiereRespuestaDelAlumno =>
      esSolicitudAmistad || esInvitacionPlan || esContrapropuestaPlan;
  bool get estaPermitida => estadoAutorizacion == 'permitido';
  bool get estaDenegada => estadoAutorizacion == 'denegado';
  bool get estaPendienteAutorizacion =>
      esSolicitudAutorizacion && !estaPermitida && !estaDenegada;

  static DateTime _parseFecha(dynamic val) {
    if (val is Timestamp) return val.toDate();
    if (val is DateTime) return val;
    return DateTime.tryParse(val?.toString() ?? '') ?? DateTime.now();
  }

  static DateTime? _parseFechaOpcional(dynamic val) {
    if (val == null) return null;
    if (val is Timestamp) return val.toDate();
    if (val is DateTime) return val;
    return DateTime.tryParse(val.toString());
  }

  factory Notificacion.fromJson(Map<String, dynamic> json, {String? docId}) {
    return Notificacion(
      idNotificacion: docId ?? json['idNotificacion'] ?? '',
      idTarea: json['idTarea'] ?? '',
      idAlumnos: List<String>.from(json['idAlumnos'] ?? []),
      idFamiliares: List<String>.from(json['idFamiliares'] ?? []),
      fecha: _parseFecha(json['fecha']),
      hora: _parseFecha(json['hora'] ?? json['fecha']),
      periodicidad: json['periodicidad'],
      numeroPeriodicidad: json['numeroPeriodicidad'],
      titulo: json['titulo'] ?? 'Aviso del tutor',
      mensaje: json['mensaje'] ?? '',
      pictogramaId: json['pictogramaId'] as String?,
      pictogramaUrl: json['pictogramaUrl'] as String?,
      emisorId: json['emisorId'] as String?,
      emisorNombre: json['emisorNombre'] as String?,
      urgente: json['urgente'] ?? true,
      leidaPor: List<String>.from(json['leidaPor'] ?? []),
      tipo: json['tipo'] ?? tipoAviso,
      alumnoObjetivoId: json['alumnoObjetivoId'] as String?,
      alumnoObjetivoNombre: json['alumnoObjetivoNombre'] as String?,
      estadoAutorizacion: json['estadoAutorizacion'] as String?,
      autorizadoPorId: json['autorizadoPorId'] as String?,
      fechaAutorizacion: _parseFechaOpcional(json['fechaAutorizacion']),
      referenciaId: json['referenciaId'] as String?,
    );
  }

  factory Notificacion.fromMap(String id, Map<String, dynamic> map) =>
      Notificacion.fromJson(map, docId: id);

  Map<String, dynamic> toJson() {
    return {
      'idNotificacion': idNotificacion,
      'idTarea': idTarea,
      'idAlumnos': idAlumnos,
      'idFamiliares': idFamiliares,
      'fecha': Timestamp.fromDate(fecha),
      'hora': Timestamp.fromDate(hora),
      'periodicidad': periodicidad,
      'numeroPeriodicidad': numeroPeriodicidad,
      'titulo': titulo,
      'mensaje': mensaje,
      if (pictogramaId != null) 'pictogramaId': pictogramaId,
      if (pictogramaUrl != null) 'pictogramaUrl': pictogramaUrl,
      if (emisorId != null) 'emisorId': emisorId,
      if (emisorNombre != null) 'emisorNombre': emisorNombre,
      'urgente': urgente,
      'leidaPor': leidaPor,
      'tipo': tipo,
      if (alumnoObjetivoId != null) 'alumnoObjetivoId': alumnoObjetivoId,
      if (alumnoObjetivoNombre != null)
        'alumnoObjetivoNombre': alumnoObjetivoNombre,
      if (estadoAutorizacion != null) 'estadoAutorizacion': estadoAutorizacion,
      if (autorizadoPorId != null) 'autorizadoPorId': autorizadoPorId,
      if (fechaAutorizacion != null)
        'fechaAutorizacion': Timestamp.fromDate(fechaAutorizacion!),
      if (referenciaId != null) 'referenciaId': referenciaId,
    };
  }

  Map<String, dynamic> toMap() => toJson();
}
