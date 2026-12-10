import 'package:cloud_firestore/cloud_firestore.dart';
import 'paso.dart';

/// Actividad alternativa asociada a una tarea (HU 25) o a una incidencia (HU 26).
class PlanB {
  const PlanB({
    this.id = '',
    this.nombre = '',
    required this.descripcion,
    this.pictogramaId,
    this.pictogramaConsulta,
    this.audioUrl,
    this.pasos = const [],
  });

  final String id;
  final String nombre;
  final String descripcion;
  final String? pictogramaId;
  final String? pictogramaConsulta;
  final String? audioUrl;
  final List<Paso> pasos;

  String get tituloVisible =>
      nombre.trim().isNotEmpty ? nombre.trim() : descripcion.trim();

  factory PlanB.fromMap(String id, Map<String, dynamic> m) {
    final pasosParsed =
        (m['pasos'] as List<dynamic>? ?? [])
            .map(
              (p) => Paso.fromMap(
                (p['id'] ?? '').toString(),
                Map<String, dynamic>.from(p as Map),
              ),
            )
            .toList()
          ..sort((a, b) => a.orden.compareTo(b.orden));

    return PlanB(
      id: id.isNotEmpty ? id : (m['id'] ?? '').toString(),
      nombre: (m['nombre'] ?? '').toString(),
      descripcion: (m['descripcion'] ?? '').toString(),
      pictogramaId: m['pictogramaId'] as String?,
      pictogramaConsulta: m['pictogramaConsulta'] as String?,
      audioUrl: m['audioUrl'] as String?,
      pasos: pasosParsed,
    );
  }

  Map<String, dynamic> toMap() => {
    if (id.isNotEmpty) 'id': id,
    'nombre': nombre,
    'descripcion': descripcion,
    if (pictogramaId != null) 'pictogramaId': pictogramaId,
    if (pictogramaConsulta != null) 'pictogramaConsulta': pictogramaConsulta,
    if (audioUrl != null) 'audioUrl': audioUrl,
    if (pasos.isNotEmpty) 'pasos': pasos.map((p) => p.toMap()).toList(),
  };
}

enum EstadoPropuestaPlanB { propuesto, aceptado }

/// Propuesta activa de Plan B para un alumno concreto dentro de una tarea.
class PropuestaPlanB {
  const PropuestaPlanB({
    required this.incidenciaId,
    required this.motivo,
    this.pictogramaMotivo = 'calma',
    required this.planB,
    this.estado = EstadoPropuestaPlanB.propuesto,
    required this.fechaPropuesta,
    this.fechaAceptacion,
  });

  final String incidenciaId;
  final String motivo;
  final String pictogramaMotivo;
  final PlanB planB;
  final EstadoPropuestaPlanB estado;
  final DateTime fechaPropuesta;
  final DateTime? fechaAceptacion;

  bool get estaPropuesto => estado == EstadoPropuestaPlanB.propuesto;
  bool get estaAceptado => estado == EstadoPropuestaPlanB.aceptado;

  PropuestaPlanB copyWith({
    EstadoPropuestaPlanB? estado,
    DateTime? fechaAceptacion,
  }) {
    return PropuestaPlanB(
      incidenciaId: incidenciaId,
      motivo: motivo,
      pictogramaMotivo: pictogramaMotivo,
      planB: planB,
      estado: estado ?? this.estado,
      fechaPropuesta: fechaPropuesta,
      fechaAceptacion: fechaAceptacion ?? this.fechaAceptacion,
    );
  }

  factory PropuestaPlanB.fromMap(Map<String, dynamic> m) {
    final rawPlan = m['planB'] is Map
        ? Map<String, dynamic>.from(m['planB'] as Map)
        : <String, dynamic>{};

    return PropuestaPlanB(
      incidenciaId: (m['incidenciaId'] ?? '').toString(),
      motivo: (m['motivo'] ?? 'Cambio de actividad').toString(),
      pictogramaMotivo: (m['pictogramaMotivo'] ?? 'calma').toString(),
      planB: PlanB.fromMap((rawPlan['id'] ?? '').toString(), rawPlan),
      estado:
          EstadoPropuestaPlanB.values.asNameMap()[m['estado']] ??
          EstadoPropuestaPlanB.propuesto,
      fechaPropuesta: m['fechaPropuesta'] is Timestamp
          ? (m['fechaPropuesta'] as Timestamp).toDate()
          : DateTime.now(),
      fechaAceptacion: m['fechaAceptacion'] is Timestamp
          ? (m['fechaAceptacion'] as Timestamp).toDate()
          : null,
    );
  }

  Map<String, dynamic> toMap() => {
    'incidenciaId': incidenciaId,
    'motivo': motivo,
    'pictogramaMotivo': pictogramaMotivo,
    'planB': planB.toMap(),
    'estado': estado.name,
    'fechaPropuesta': Timestamp.fromDate(fechaPropuesta),
    if (fechaAceptacion != null)
      'fechaAceptacion': Timestamp.fromDate(fechaAceptacion!),
  };
}

enum AmbitoIncidencia {
  global,
  clase,
  comedor;

  String get etiqueta => switch (this) {
    AmbitoIncidencia.global => 'Todo el centro (incidencia global)',
    AmbitoIncidencia.clase => 'Una clase concreta',
    AmbitoIncidencia.comedor => 'Comedor escolar',
  };
}

/// Incidencia logística registrada por el administrador (HU 26).
class IncidenciaLogistica {
  const IncidenciaLogistica({
    required this.id,
    required this.titulo,
    required this.motivoExplicacion,
    this.pictogramaMotivo = 'lluvia',
    required this.ambito,
    this.claseId,
    this.claseNombre,
    required this.fecha,
    required this.horaInicio,
    required this.horaFinal,
    required this.planBRespaldo,
    required this.creadaPor,
    required this.creadaEn,
    this.alumnosAfectadosIds = const [],
    this.tareasAfectadasIds = const [],
    this.tutoresNotificadosCount = 0,
  });

  final String id;
  final String titulo;
  final String motivoExplicacion;
  final String pictogramaMotivo;
  final AmbitoIncidencia ambito;
  final String? claseId;
  final String? claseNombre;
  final DateTime fecha;
  final DateTime horaInicio;
  final DateTime horaFinal;
  final PlanB planBRespaldo;
  final String creadaPor;
  final DateTime creadaEn;
  final List<String> alumnosAfectadosIds;
  final List<String> tareasAfectadasIds;
  final int tutoresNotificadosCount;

  factory IncidenciaLogistica.fromMap(String id, Map<String, dynamic> m) {
    final rawPlan = m['planBRespaldo'] is Map
        ? Map<String, dynamic>.from(m['planBRespaldo'] as Map)
        : <String, dynamic>{};

    return IncidenciaLogistica(
      id: id,
      titulo: (m['titulo'] ?? '').toString(),
      motivoExplicacion: (m['motivoExplicacion'] ?? '').toString(),
      pictogramaMotivo: (m['pictogramaMotivo'] ?? 'calma').toString(),
      ambito:
          AmbitoIncidencia.values.asNameMap()[m['ambito']] ??
          AmbitoIncidencia.global,
      claseId: m['claseId'] as String?,
      claseNombre: m['claseNombre'] as String?,
      fecha: m['fecha'] is Timestamp
          ? (m['fecha'] as Timestamp).toDate()
          : DateTime.now(),
      horaInicio: m['horaInicio'] is Timestamp
          ? (m['horaInicio'] as Timestamp).toDate()
          : DateTime.now(),
      horaFinal: m['horaFinal'] is Timestamp
          ? (m['horaFinal'] as Timestamp).toDate()
          : DateTime.now(),
      planBRespaldo: PlanB.fromMap((rawPlan['id'] ?? '').toString(), rawPlan),
      creadaPor: (m['creadaPor'] ?? '').toString(),
      creadaEn: m['creadaEn'] is Timestamp
          ? (m['creadaEn'] as Timestamp).toDate()
          : DateTime.now(),
      alumnosAfectadosIds: List<String>.from(m['alumnosAfectadosIds'] ?? []),
      tareasAfectadasIds: List<String>.from(m['tareasAfectadasIds'] ?? []),
      tutoresNotificadosCount:
          (m['tutoresNotificadosCount'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap() => {
    'titulo': titulo,
    'motivoExplicacion': motivoExplicacion,
    'pictogramaMotivo': pictogramaMotivo,
    'ambito': ambito.name,
    if (claseId != null) 'claseId': claseId,
    if (claseNombre != null) 'claseNombre': claseNombre,
    'fecha': Timestamp.fromDate(fecha),
    'horaInicio': Timestamp.fromDate(horaInicio),
    'horaFinal': Timestamp.fromDate(horaFinal),
    'planBRespaldo': planBRespaldo.toMap(),
    'creadaPor': creadaPor,
    'creadaEn': Timestamp.fromDate(creadaEn),
    'alumnosAfectadosIds': alumnosAfectadosIds,
    'tareasAfectadasIds': tareasAfectadasIds,
    'tutoresNotificadosCount': tutoresNotificadosCount,
  };
}