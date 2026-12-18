import 'package:cloud_firestore/cloud_firestore.dart';

import 'paso.dart';
import 'plan_b.dart';
import 'valoracion_plan_b.dart';
import 'valoracion.dart';
import 'pictograma.dart';

/// Estado del consentimiento familiar para una actividad colectiva (HU 42).
enum EstadoAutorizacion {
  pendiente('Pendiente'),
  permitido('Permitido'),
  denegado('Denegado');

  const EstadoAutorizacion(this.etiqueta);

  final String etiqueta;
}

/// Registro digital de la autorización de un alumno en una tarea colectiva (HU 42).
class AutorizacionAlumno {
  const AutorizacionAlumno({
    this.estado = EstadoAutorizacion.pendiente,
    this.familiarId,
    this.fechaRespuesta,
  });

  final EstadoAutorizacion estado;
  final String? familiarId;
  final DateTime? fechaRespuesta;

  bool get estaPermitida => estado == EstadoAutorizacion.permitido;
  bool get estaPendiente => estado == EstadoAutorizacion.pendiente;
  bool get estaDenegada => estado == EstadoAutorizacion.denegado;

  AutorizacionAlumno copyWith({
    EstadoAutorizacion? estado,
    String? familiarId,
    DateTime? fechaRespuesta,
  }) {
    return AutorizacionAlumno(
      estado: estado ?? this.estado,
      familiarId: familiarId ?? this.familiarId,
      fechaRespuesta: fechaRespuesta ?? this.fechaRespuesta,
    );
  }

  factory AutorizacionAlumno.fromMap(Map<String, dynamic> m) {
    final fechaRaw = m['fechaRespuesta'];
    DateTime? fecha;
    if (fechaRaw is Timestamp) {
      fecha = fechaRaw.toDate();
    } else if (fechaRaw is DateTime) {
      fecha = fechaRaw;
    } else if (fechaRaw is String) {
      fecha = DateTime.tryParse(fechaRaw);
    }

    return AutorizacionAlumno(
      estado:
          EstadoAutorizacion.values.asNameMap()[m['estado']] ??
          EstadoAutorizacion.pendiente,
      familiarId: m['familiarId'] as String?,
      fechaRespuesta: fecha,
    );
  }

  Map<String, dynamic> toMap() => {
    'estado': estado.name,
    if (familiarId != null) 'familiarId': familiarId,
    if (fechaRespuesta != null)
      'fechaRespuesta': Timestamp.fromDate(fechaRespuesta!),
  };
}

/// Modelo de datos que representa una tarea.
/// Relación: * a * con [Pictograma] (Una tarea puede contener/asociar varios pictogramas
/// y un pictograma puede estar asociado a varias tareas).
class Tarea {
  const Tarea({
    required this.id,
    required this.nombre,
    required this.descripcion,
    required this.fecha,
    required this.horario,
    required this.horaInicio,
    required this.horaFinal,
    required this.aulaId,
    required this.creadaPor,
    this.pasos = const [],
    this.alumnoIds = const [],
    this.contingenciaIds = const [],
    this.completadaPor = const {},
    this.valoraciones = const {},
    this.pasosHechos = const {},
    this.pictogramas = const [],
    this.imagenAdjuntaUrl,
    this.audioUrl,
    this.videoUrl,
    this.enlaceWeb,
    this.cierreAutomatico = false,
    this.planB,
    this.planesBPropuestos = const {},
    this.valoracionesPlanB = const {},
    this.requiereAutorizacion = false,
    this.autorizaciones = const {},
    this.ubicacion = '',
    bool esTiempoLibre = false,
  }) : _esTiempoLibre = esTiempoLibre;

  /// Horario escolar lectivo de referencia: lunes a viernes, de 08:30 a 14:00.
  static const int horaInicioEscolarMin = 8 * 60 + 30;
  static const int horaFinEscolarMin = 14 * 60;
  static const String aulaTiempoLibre = 'Mi tiempo libre';

  /// Devuelve `true` si la franja cae fuera del horario escolar habitual
  /// (fines de semana, antes de las 08:30 o después de las 14:00).
  static bool esFueraHorarioEscolar(DateTime horaInicio, DateTime horaFinal) {
    if (horaInicio.weekday == DateTime.saturday ||
        horaInicio.weekday == DateTime.sunday ||
        horaFinal.weekday == DateTime.saturday ||
        horaFinal.weekday == DateTime.sunday) {
      return true;
    }
    final inicioMin = horaInicio.hour * 60 + horaInicio.minute;
    final finMin = horaFinal.hour * 60 + horaFinal.minute;
    return inicioMin < horaInicioEscolarMin ||
        inicioMin >= horaFinEscolarMin ||
        finMin > horaFinEscolarMin;
  }

  /// Devuelve `true` si la franja solapa con el horario lectivo (L-V 08:30-14:00).
  static bool solapaHorarioEscolar(DateTime horaInicio, DateTime horaFinal) {
    if (horaInicio.weekday == DateTime.saturday ||
        horaInicio.weekday == DateTime.sunday) {
      return false;
    }
    final inicioMin = horaInicio.hour * 60 + horaInicio.minute;
    final finMin = horaFinal.hour * 60 + horaFinal.minute;
    return inicioMin < horaFinEscolarMin && finMin > horaInicioEscolarMin;
  }

  /// Busca una tarea escolar del mismo día cuyo horario solape con [horaInicio]-[horaFinal].
  static Tarea? buscarSolapamientoEscolar({
    required DateTime horaInicio,
    required DateTime horaFinal,
    required List<Tarea> tareasDelDia,
    required String alumnoId,
    String? ignorarTareaId,
  }) {
    for (final t in tareasDelDia) {
      if (t.id == ignorarTareaId) continue;
      if (t.creadaPor == alumnoId) continue;
      if (t.esDeTiempoLibre) continue;
      if (t.aulaId.trim().toLowerCase() == 'casa') continue;
      final mismoDia =
          t.fecha.year == horaInicio.year &&
          t.fecha.month == horaInicio.month &&
          t.fecha.day == horaInicio.day;
      if (!mismoDia) continue;
      if (horaInicio.isBefore(t.horaFinal) && horaFinal.isAfter(t.horaInicio)) {
        return t;
      }
    }
    return null;
  }

  final String id;
  final String nombre;
  final String descripcion;
  final DateTime fecha;
  final String horario; // p. ej. "mañana" / "tarde"
  final DateTime horaInicio;
  final DateTime horaFinal;
  final String aulaId; // relación "se realiza en"
  final String creadaPor; // idUsuario del profesor/administrador
  final List<Paso> pasos;
  final List<String> alumnoIds; // "se asigna a"
  final List<String> contingenciaIds; // "prepara"
  final Map<String, DateTime> completadaPor; // idAlumno -> timestamp
  final Map<String, ValoracionTarea>
  valoraciones; // idAlumno -> emoción y estrellas (HU 22)
  final Map<String, List<String>>
  pasosHechos; // idAlumno -> ids de sus pasos hechos
  final List<Pictograma> pictogramas; // relación muchos a muchos (* a *)
  final String? imagenAdjuntaUrl;
  final String? audioUrl;
  final String? videoUrl;
  final String? enlaceWeb;

  final bool cierreAutomatico; // Se cierra sola al acabar su franja
  final PlanB? planB; // Plan B preventivo asociado a la tarea (HU 25)
  final Map<String, PropuestaPlanB>
  planesBPropuestos; // idAlumno -> propuesta activada (HU 26 y 27)

  /// HU 28: idAutor -> idAlumno -> ficha de cómo funcionó su Plan B.
  /// Cada tutor o familiar escribe solo en su entrada. No va en toMap().
  final Map<String, Map<String, ValoracionPlanB>> valoracionesPlanB;
  final bool
  requiereAutorizacion; // Actividad colectiva fuera del horario (HU 42)
  final Map<String, AutorizacionAlumno>
  autorizaciones; // idAlumno -> consentimiento familiar (HU 42)
  final bool _esTiempoLibre;

  /// Dónde es una actividad de Mi tiempo libre (un parque, casa de un amigo...).
  final String ubicacion;

  bool get esFueraDeHorarioEscolar =>
      esFueraHorarioEscolar(horaInicio, horaFinal);

  bool get esDeTiempoLibre =>
      _esTiempoLibre ||
      aulaId.trim().toLowerCase() == aulaTiempoLibre.toLowerCase();

  bool esPropiaDeOcio(String alumnoId) =>
      esDeTiempoLibre && creadaPor == alumnoId;

  /// Dónde es la tarea (la sala, "Casa", un parque...), sin espacios.
  String get lugar =>
      ubicacion.trim().isNotEmpty ? ubicacion.trim() : aulaId.trim();

  /// HU 40: una actividad de ocio o tiempo libre de [idAlumno]: la que se ha
  /// puesto él mismo, la que cae fuera del horario escolar, una colectiva que
  /// pide permiso a la familia o una de un aula "de ocio" o "libre". Las
  /// tareas de "Casa" son de la familia y no cuentan.
  bool esDeOcioPara(String idAlumno) {
    final aula = aulaId.trim().toLowerCase();
    if (aula == 'casa') return false;
    return esFueraDeHorarioEscolar ||
        requiereAutorizacion ||
        creadaPor == idAlumno ||
        aula.contains('ocio') ||
        aula.contains('libre');
  }

  /// Todos los alumnos asignados o invitados a la tarea (incluye pendientes).
  List<String> get alumnosInvitadosIds =>
      {...alumnoIds, ...autorizaciones.keys}.toList();

  bool get esColectiva => alumnosInvitadosIds.length > 1;

  AutorizacionAlumno? autorizacionPara(String idAlumno) =>
      autorizaciones[idAlumno];

  EstadoAutorizacion? estadoAutorizacionPara(String idAlumno) =>
      autorizaciones[idAlumno]?.estado;

  /// Un alumno solo puede participar/unirse si no requiere autorización o si
  /// su familiar ya la ha autorizado ("Permitido") y figura en [alumnoIds].
  bool puedeParticipar(String idAlumno) {
    if (!alumnoIds.contains(idAlumno)) return false;
    if (!requiereAutorizacion) return true;
    return autorizaciones[idAlumno]?.estaPermitida ?? false;
  }

  int get totalAutorizados =>
      autorizaciones.values.where((a) => a.estaPermitida).length;

  int get totalPendientesAutorizacion =>
      autorizaciones.values.where((a) => a.estaPendiente).length;

  int get totalDenegadosAutorizacion =>
      autorizaciones.values.where((a) => a.estaDenegada).length;

  PropuestaPlanB? propuestaPlanBPara(String idAlumno) =>
      planesBPropuestos[idAlumno];

  bool tienePlanBPropuestoPara(String idAlumno) =>
      planesBPropuestos[idAlumno]?.estaPropuesto ?? false;

  /// HU 28: fichas de todos los tutores y familiares sobre el Plan B de un
  /// alumno, la más reciente primero.
  List<ValoracionPlanB> valoracionesPlanBDe(String idAlumno) {
    final lista = [
      for (final porAlumno in valoracionesPlanB.values)
        if (porAlumno[idAlumno] != null) porAlumno[idAlumno]!,
    ]..sort((a, b) => b.fecha.compareTo(a.fecha));
    return lista;
  }

  ValoracionPlanB? valoracionPlanBDe(String autorId, String idAlumno) =>
      valoracionesPlanB[autorId]?[idAlumno];

  /// Media de todas las fichas del Plan B de esta tarea, o null si no hay.
  double? get mediaValoracionesPlanB {
    final todas = [
      for (final porAlumno in valoracionesPlanB.values) ...porAlumno.values,
    ];
    if (todas.isEmpty) return null;
    return todas.map((v) => v.puntuacion).reduce((a, b) => a + b) /
        todas.length;
  }

  bool tienePlanBAceptadoPara(String idAlumno) =>
      planesBPropuestos[idAlumno]?.estaAceptado ?? false;

  /// Devuelve la tarea adaptada al Plan B si el alumno ya aceptó la propuesta (HU 27).
  Tarea paraAlumno(String idAlumno) {
    final prop = planesBPropuestos[idAlumno];
    if (prop == null || !prop.estaAceptado) return this;

    final alt = prop.planB;
    final pasosAlt = alt.pasos.isNotEmpty
        ? alt.pasos
        : [
            Paso(
              id: '${id}_planb_paso_1',
              descripcion: alt.tituloVisible,
              orden: 1,
              pictogramaId: alt.pictogramaId,
            ),
          ];

    return copyWith(
      nombre: alt.tituloVisible,
      descripcion: alt.descripcion,
      pasos: pasosAlt,
      pictogramas: const [],
      audioUrl: alt.audioUrl ?? audioUrl,
    );
  }

  /// Pictograma de la tarea = el del último paso
  /// (si solo hay uno, es ese mismo).
  String? get pictogramaId => pasos.isEmpty ? null : pasos.last.pictogramaId;

  /// Obtiene los identificadores de todos los pictogramas asociados.
  List<String> get pictogramaIds =>
      pictogramas.map((p) => p.idPictograma).toList();

  /// Crea una copia de esta tarea modificando únicamente los campos indicados.
  Tarea copyWith({
    String? id,
    String? nombre,
    String? descripcion,
    DateTime? fecha,
    String? horario,
    DateTime? horaInicio,
    DateTime? horaFinal,
    String? aulaId,
    String? creadaPor,
    List<Paso>? pasos,
    List<String>? alumnoIds,
    List<String>? contingenciaIds,
    Map<String, DateTime>? completadaPor,
    Map<String, ValoracionTarea>? valoraciones,
    Map<String, List<String>>? pasosHechos,
    List<Pictograma>? pictogramas,
    String? imagenAdjuntaUrl,
    String? audioUrl,
    String? videoUrl,
    String? enlaceWeb,
    bool? cierreAutomatico,
    PlanB? planB,
    Map<String, PropuestaPlanB>? planesBPropuestos,
    Map<String, Map<String, ValoracionPlanB>>? valoracionesPlanB,
    bool? requiereAutorizacion,
    Map<String, AutorizacionAlumno>? autorizaciones,
    String? ubicacion,
    bool? esTiempoLibre,
  }) {
    return Tarea(
      id: id ?? this.id,
      nombre: nombre ?? this.nombre,
      descripcion: descripcion ?? this.descripcion,
      fecha: fecha ?? this.fecha,
      horario: horario ?? this.horario,
      horaInicio: horaInicio ?? this.horaInicio,
      horaFinal: horaFinal ?? this.horaFinal,
      aulaId: aulaId ?? this.aulaId,
      creadaPor: creadaPor ?? this.creadaPor,
      pasos: pasos ?? this.pasos,
      alumnoIds: alumnoIds ?? this.alumnoIds,
      contingenciaIds: contingenciaIds ?? this.contingenciaIds,
      completadaPor: completadaPor ?? this.completadaPor,
      valoraciones: valoraciones ?? this.valoraciones,
      pasosHechos: pasosHechos ?? this.pasosHechos,
      pictogramas: pictogramas ?? this.pictogramas,
      imagenAdjuntaUrl: imagenAdjuntaUrl ?? this.imagenAdjuntaUrl,
      audioUrl: audioUrl ?? this.audioUrl,
      videoUrl: videoUrl ?? this.videoUrl,
      enlaceWeb: enlaceWeb ?? this.enlaceWeb,
      cierreAutomatico: cierreAutomatico ?? this.cierreAutomatico,
      planB: planB ?? this.planB,
      planesBPropuestos: planesBPropuestos ?? this.planesBPropuestos,
      valoracionesPlanB: valoracionesPlanB ?? this.valoracionesPlanB,
      requiereAutorizacion: requiereAutorizacion ?? this.requiereAutorizacion,
      autorizaciones: autorizaciones ?? this.autorizaciones,
      esTiempoLibre: esTiempoLibre ?? _esTiempoLibre,
      ubicacion: ubicacion ?? this.ubicacion,
    );
  }

  factory Tarea.fromMap(
    String id,
    Map<String, dynamic> m, {
    List<Pictograma>? pictogramas,
  }) {
    final pasos =
        (m['pasos'] as List<dynamic>? ?? [])
            .map(
              (p) => Paso.fromMap(p['id'] ?? '', Map<String, dynamic>.from(p)),
            )
            .toList()
          ..sort((a, b) => a.orden.compareTo(b.orden));

    final parsedPictogramas =
        pictogramas ??
        (m['pictogramas'] as List<dynamic>?)
            ?.map(
              (item) => item is Map<String, dynamic>
                  ? Pictograma.fromMap(
                      item,
                      id: item['idPictograma'] as String?,
                    )
                  : Pictograma(idPictograma: item.toString(), nombre: ''),
            )
            .toList() ??
        const [];

    final completadaPor = <String, DateTime>{};
    final rawCompletada = m['completadaPor'];
    if (rawCompletada is Map) {
      rawCompletada.forEach((alumnoId, v) {
        completadaPor[alumnoId.toString()] = v is Timestamp
            ? v.toDate()
            : DateTime.now();
      });
    }

    final pasosHechos = <String, List<String>>{};
    final rawPasosHechos = m['pasosHechos'];
    if (rawPasosHechos is Map) {
      rawPasosHechos.forEach((alumnoId, v) {
        if (v is List) {
          pasosHechos[alumnoId.toString()] = v
              .map((e) => e.toString())
              .toList();
        }
      });
    }

    PlanB? parsedPlanB;
    if (m['planB'] is Map) {
      final raw = Map<String, dynamic>.from(m['planB'] as Map);
      parsedPlanB = PlanB.fromMap((raw['id'] ?? '').toString(), raw);
    }

    final propuestas = <String, PropuestaPlanB>{};
    final rawPropuestas = m['planesBPropuestos'];
    if (rawPropuestas is Map) {
      rawPropuestas.forEach((alumnoId, v) {
        if (v is Map) {
          propuestas[alumnoId.toString()] = PropuestaPlanB.fromMap(
            Map<String, dynamic>.from(v),
          );
        }
      });
    }

    final valoracionesPlanB = <String, Map<String, ValoracionPlanB>>{};
    final rawValoracionesPlanB = m['valoracionesPlanB'];
    if (rawValoracionesPlanB is Map) {
      rawValoracionesPlanB.forEach((autorId, porAlumno) {
        if (porAlumno is! Map) return;
        valoracionesPlanB[autorId.toString()] = {
          for (final e in porAlumno.entries)
            if (e.value is Map)
              e.key.toString(): ValoracionPlanB.fromMap(
                Map<String, dynamic>.from(e.value as Map),
              ),
        };
      });
    }

    final autorizaciones = <String, AutorizacionAlumno>{};
    final rawAutorizaciones = m['autorizaciones'];
    if (rawAutorizaciones is Map) {
      rawAutorizaciones.forEach((alumnoId, v) {
        if (v is Map) {
          autorizaciones[alumnoId.toString()] = AutorizacionAlumno.fromMap(
            Map<String, dynamic>.from(v),
          );
        }
      });
    }

    return Tarea(
      id: id,
      nombre: m['nombre'] ?? '',
      descripcion: m['descripcion'] ?? '',
      fecha: m['fecha'] is Timestamp
          ? (m['fecha'] as Timestamp).toDate()
          : (m['fecha'] is DateTime
                ? m['fecha'] as DateTime
                : DateTime.tryParse(m['fecha']?.toString() ?? '') ??
                      DateTime.now()),
      horario: m['horario'] ?? '',
      horaInicio: m['horaInicio'] is Timestamp
          ? (m['horaInicio'] as Timestamp).toDate()
          : (m['horaInicio'] is DateTime
                ? m['horaInicio'] as DateTime
                : DateTime.tryParse(m['horaInicio']?.toString() ?? '') ??
                      DateTime.now()),
      horaFinal: m['horaFinal'] is Timestamp
          ? (m['horaFinal'] as Timestamp).toDate()
          : (m['horaFinal'] is DateTime
                ? m['horaFinal'] as DateTime
                : DateTime.tryParse(m['horaFinal']?.toString() ?? '') ??
                      DateTime.now()),
      aulaId: m['aulaId'] ?? '',
      creadaPor: m['creadaPor'] ?? '',
      pasos: pasos,
      alumnoIds: List<String>.from(m['alumnoIds'] ?? []),
      contingenciaIds: List<String>.from(m['contingenciaIds'] ?? []),
      pictogramas: parsedPictogramas,
      completadaPor: completadaPor,
      valoraciones: ValoracionTarea.mapaDesde(m['valoraciones']),
      pasosHechos: pasosHechos,
      imagenAdjuntaUrl: m['imagenAdjuntaUrl'] as String?,
      audioUrl: m['audioUrl'] as String?,
      videoUrl: m['videoUrl'] as String?,
      enlaceWeb: m['enlaceWeb'] as String?,
      cierreAutomatico: m['cierreAutomatico'] as bool? ?? false,
      planB: parsedPlanB,
      planesBPropuestos: propuestas,
      valoracionesPlanB: valoracionesPlanB,
      requiereAutorizacion: m['requiereAutorizacion'] as bool? ?? false,
      autorizaciones: autorizaciones,
      esTiempoLibre: m['esTiempoLibre'] == true,
      ubicacion: m['ubicacion'] as String? ?? '',
    );
  }

  bool estaCompletadaPor(String idAlumno) =>
      completadaPor.containsKey(idAlumno);

  bool cerradaAutomaticamente(DateTime ahora) =>
      cierreAutomatico && !ahora.isBefore(horaFinal);

  /// Completada a mano o cerrada automáticamente.
  bool estaFinalizadaPara(String idAlumno, DateTime ahora) =>
      estaCompletadaPor(idAlumno) || cerradaAutomaticamente(ahora);

  /// Pasos que tiene que seguir el alumno. Un único paso con el mismo
  /// nombre que la tarea solo sirve para darle pictograma, así que no cuenta.
  List<Paso> get pasosSecuencia {
    if (pasos.length == 1 && pasos.first.descripcion == nombre) return const [];
    return List.of(pasos)..sort((a, b) => a.orden.compareTo(b.orden));
  }

  bool get tienePasos => pasosSecuencia.isNotEmpty;

  /// Id con el que se guarda la propia tarea cuando no tiene pasos.
  static const idPasoUnico = 'tarea';

  /// Lo que el alumno marca dentro de la tarea. Si no tiene pasos, la propia
  /// tarea es el único paso.
  List<Paso> get pasosParaHacer => tienePasos
      ? pasosSecuencia
      : [
          Paso(
            id: idPasoUnico,
            descripcion: nombre,
            orden: 1,
            pictogramaId: pictogramaId,
          ),
        ];

  /// Se compara por id: si el profesor reordena los pasos, lo hecho se mantiene.
  bool pasoHecho(String idAlumno, String pasoId) =>
      pasosHechos[idAlumno]?.contains(pasoId) ?? false;

  int numPasosHechos(String idAlumno) =>
      pasosParaHacer.where((p) => pasoHecho(idAlumno, p.id)).length;

  /// El primer paso que le queda al alumno; es el único que puede marcar.
  Paso? siguientePaso(String idAlumno) =>
      pasosParaHacer.where((p) => !pasoHecho(idAlumno, p.id)).firstOrNull;

  /// El último que ha marcado; es el único que puede desmarcar.
  Paso? ultimoPasoHecho(String idAlumno) =>
      pasosParaHacer.where((p) => pasoHecho(idAlumno, p.id)).lastOrNull;

  bool todosLosPasosHechos(String idAlumno) => siguientePaso(idAlumno) == null;

  Duration get duracion => horaFinal.difference(horaInicio);

  String get tramoHorario => 'De ${hhmm(horaInicio)} a ${hhmm(horaFinal)}';

  String get duracionTexto {
    final h = duracion.inHours;
    final min = duracion.inMinutes.remainder(60);
    if (h == 0) return '$min min';
    if (min == 0) return '$h h';
    return '$h h $min min';
  }

  static String hhmm(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  Tarea agregarPaso(String descripcion, {String? pictogramaId}) {
    final texto = descripcion.trim();
    if (texto.isEmpty) {
      throw ArgumentError('La descripción del paso no puede estar vacía.');
    }
    final nuevo = Paso(
      id: 'paso_${DateTime.now().microsecondsSinceEpoch}_${pasos.length + 1}',
      descripcion: texto,
      orden: pasos.length + 1,
      pictogramaId: pictogramaId,
    );
    return copyWith(pasos: [...pasos, nuevo]);
  }

  Tarea editarPaso(String pasoId, String nuevaDescripcion) {
    final texto = nuevaDescripcion.trim();
    if (texto.isEmpty) {
      throw ArgumentError('La descripción del paso no puede estar vacía.');
    }
    final actualizados = pasos
        .map((p) => p.id == pasoId ? p.copyWith(descripcion: texto) : p)
        .toList();
    return copyWith(pasos: actualizados);
  }

  Tarea eliminarPaso(String pasoId) {
    final filtrados = pasos.where((p) => p.id != pasoId).toList();
    final normalizados = [
      for (var i = 0; i < filtrados.length; i++)
        filtrados[i].copyWith(orden: i + 1),
    ];
    return copyWith(pasos: normalizados);
  }

  Tarea reordenarPasos(int indiceOrigen, int indiceDestino) {
    if (indiceOrigen < 0 ||
        indiceOrigen >= pasos.length ||
        indiceDestino < 0 ||
        indiceDestino >= pasos.length) {
      throw RangeError('Índice de paso fuera de rango.');
    }
    if (indiceOrigen == indiceDestino) return this;

    final lista = List<Paso>.from(pasos);
    final movido = lista.removeAt(indiceOrigen);
    lista.insert(indiceDestino, movido);

    final normalizados = [
      for (var i = 0; i < lista.length; i++) lista[i].copyWith(orden: i + 1),
    ];
    return copyWith(pasos: normalizados);
  }

  /// Convierte la entidad a un mapa compatible con JSON o Firebase.
  /// [includePictogramas] permite evitar referencias circulares durante la serialización.
  Map<String, dynamic> toMap({bool includePictogramas = false}) => {
    'nombre': nombre,
    'descripcion': descripcion,
    'fecha': Timestamp.fromDate(fecha),
    'horario': horario,
    'horaInicio': Timestamp.fromDate(horaInicio),
    'horaFinal': Timestamp.fromDate(horaFinal),
    'aulaId': aulaId,
    'esTiempoLibre': esDeTiempoLibre,
    'creadaPor': creadaPor,
    'pasos': pasos.map((p) => p.toMap()).toList(),
    'alumnoIds': alumnoIds,
    'contingenciaIds': contingenciaIds,
    if (includePictogramas)
      'pictogramas': pictogramas.map((p) => p.toMap()).toList(),
    'imagenAdjuntaUrl': imagenAdjuntaUrl,
    'audioUrl': audioUrl,
    'videoUrl': videoUrl,
    'enlaceWeb': enlaceWeb,
    'cierreAutomatico': cierreAutomatico,
    // Null lo borra: así el profesor puede quitar el Plan B al editar (HU 25)
    'planB': planB?.toMap(),
    if (planesBPropuestos.isNotEmpty)
      'planesBPropuestos': {
        for (final e in planesBPropuestos.entries) e.key: e.value.toMap(),
      },
    'requiereAutorizacion': requiereAutorizacion,
    if (esDeTiempoLibre) 'ubicacion': ubicacion,
    'autorizaciones': {
      for (final e in autorizaciones.entries) e.key: e.value.toMap(),
    },
  };
}
