import 'package:cloud_firestore/cloud_firestore.dart';

/// HU 37.2: estado de una petición de amistad entre dos alumnos de la red
/// "Mi tiempo libre".
enum EstadoSolicitudAmistad {
  pendiente,
  aceptada,
  rechazada;

  static EstadoSolicitudAmistad desdeTexto(Object? valor) =>
      EstadoSolicitudAmistad.values.asNameMap()[valor?.toString()] ??
      EstadoSolicitudAmistad.pendiente;
}

/// Petición de amistad. Hay un único documento por pareja de alumnos, con id
/// `idMenor_idMayor`, así que las reglas de Firestore pueden comprobar si dos
/// alumnos son amigos sin recorrer listas.
class SolicitudAmistad {
  const SolicitudAmistad({
    required this.id,
    required this.solicitanteId,
    required this.solicitanteNombre,
    required this.destinatarioId,
    required this.destinatarioNombre,
    required this.fecha,
    this.estado = EstadoSolicitudAmistad.pendiente,
    this.fechaRespuesta,
  });

  final String id;
  final String solicitanteId;
  final String solicitanteNombre;
  final String destinatarioId;
  final String destinatarioNombre;
  final DateTime fecha;
  final EstadoSolicitudAmistad estado;
  final DateTime? fechaRespuesta;

  /// Id del documento de una pareja: no depende de quién pide la amistad.
  static String idPar(String a, String b) =>
      a.compareTo(b) <= 0 ? '${a}_$b' : '${b}_$a';

  /// Siempre ordenados, para que no cambien si la pareja se pide la amistad
  /// en sentido contrario.
  List<String> get miembros => [solicitanteId, destinatarioId]..sort();

  bool get estaPendiente => estado == EstadoSolicitudAmistad.pendiente;
  bool get estaAceptada => estado == EstadoSolicitudAmistad.aceptada;
  bool get estaRechazada => estado == EstadoSolicitudAmistad.rechazada;

  bool involucra(String usuarioId) => miembros.contains(usuarioId);

  /// El otro alumno de la pareja.
  String otroMiembro(String usuarioId) =>
      usuarioId == solicitanteId ? destinatarioId : solicitanteId;

  String nombreDelOtro(String usuarioId) =>
      usuarioId == solicitanteId ? destinatarioNombre : solicitanteNombre;

  SolicitudAmistad copyWith({
    String? solicitanteId,
    String? solicitanteNombre,
    String? destinatarioId,
    String? destinatarioNombre,
    DateTime? fecha,
    EstadoSolicitudAmistad? estado,
    DateTime? fechaRespuesta,
  }) {
    return SolicitudAmistad(
      id: id,
      solicitanteId: solicitanteId ?? this.solicitanteId,
      solicitanteNombre: solicitanteNombre ?? this.solicitanteNombre,
      destinatarioId: destinatarioId ?? this.destinatarioId,
      destinatarioNombre: destinatarioNombre ?? this.destinatarioNombre,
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

  factory SolicitudAmistad.fromMap(String id, Map<String, dynamic> m) {
    return SolicitudAmistad(
      id: id,
      solicitanteId: (m['solicitanteId'] ?? '').toString(),
      solicitanteNombre: (m['solicitanteNombre'] ?? '').toString(),
      destinatarioId: (m['destinatarioId'] ?? '').toString(),
      destinatarioNombre: (m['destinatarioNombre'] ?? '').toString(),
      fecha: _fecha(m['fecha']) ?? DateTime.now(),
      estado: EstadoSolicitudAmistad.desdeTexto(m['estado']),
      fechaRespuesta: _fecha(m['fechaRespuesta']),
    );
  }

  Map<String, dynamic> toMap() => {
    'solicitanteId': solicitanteId,
    'solicitanteNombre': solicitanteNombre,
    'destinatarioId': destinatarioId,
    'destinatarioNombre': destinatarioNombre,
    'miembros': miembros,
    'estado': estado.name,
    'fecha': Timestamp.fromDate(fecha),
    if (fechaRespuesta != null)
      'fechaRespuesta': Timestamp.fromDate(fechaRespuesta!),
  };
}
