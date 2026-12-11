import 'dart:async';
import 'package:flutter/foundation.dart';

import '../data/agenda_repository.dart';
import '../data/audio_service.dart';
import '../data/notificacion_repository.dart';
import '../data/notification_service.dart';
import '../data/tarea_repository.dart';
import '../data/usuario_repository.dart';
import '../models/franja_dia.dart';
import '../models/meal_item.dart';
import '../models/mood_option.dart';
import '../models/notificacion.dart';
import '../models/paso.dart';
import '../models/resultado_favorita.dart';
import '../models/plan_b.dart';
import '../models/tarea.dart';
import '../models/tarea_favorita.dart';
import '../models/usuario.dart';
import '../models/valoracion.dart';

enum FiltroTareas { todas, actuales, pendientes, completadas }

enum VistaAgenda { diaria, semanal, tiempoLibre }

/// Estado y lógica de la pantalla "Día a día".
class AgendaViewModel extends ChangeNotifier {
  AgendaViewModel({
    required this.alumnoId,
    required AgendaRepository repository,
    required TareaRepository tareaRepository,
    required NotificationService notificaciones,
    UsuarioRepository? usuarioRepository,
    NotificacionService? notificacionService,
    AudioService? audioService,
    bool vistaSemanalHabilitada = false,
    bool tiempoLibreHabilitado = false,
    DateTime? today,
  }) : _tareaRepo = tareaRepository,
       _tiempoLibreHabilitado = tiempoLibreHabilitado,
       _notificaciones = notificaciones,
       _usuarioRepo = usuarioRepository,
       _notificacionService = notificacionService ?? NotificacionService(),
       _audioService = audioService ?? AudioService(),
       _vistaSemanalHabilitada = vistaSemanalHabilitada,
       _now = today ?? DateTime.now(),
       _meals = repository.getMeals(),
       _moods = repository.getMoods(),
       _reminder = repository.getReminder() {
    _franja = FranjaDia.de(_now);
    // Reloj interno: cada minuto recalcula la tarea actual
    _reloj = Timer.periodic(const Duration(minutes: 1), (_) => _tick());
    _inicializarAgenda();
    // Mantiene la preferencia al día aunque se cambie desde otro dispositivo
    _subUsuario = usuarioRepository?.streamUsuario(alumnoId).listen((u) {
      if (u == null) return;
      _favoritas = u.tareasFavoritas;
      _tiempoLibreHabilitado = u.puedeUsarTiempoLibre;
      if (!_tiempoLibreHabilitado && _vista == VistaAgenda.tiempoLibre) {
        _vista = VistaAgenda.diaria;
      }
      _vistaSemanalHabilitada = u.vistaSemanalHabilitada;
      if (!_vistaSemanalHabilitada && _vista == VistaAgenda.semanal) {
        _vista = VistaAgenda.diaria;
      }
      notifyListeners();
    });
  }

  static const _weekdays = [
    'Lunes',
    'Martes',
    'Miércoles',
    'Jueves',
    'Viernes',
    'Sábado',
    'Domingo',
  ];
  static const _months = [
    'Enero',
    'Febrero',
    'Marzo',
    'Abril',
    'Mayo',
    'Junio',
    'Julio',
    'Agosto',
    'Septiembre',
    'Octubre',
    'Noviembre',
    'Diciembre',
  ];

  final String alumnoId;
  final TareaRepository _tareaRepo;
  final UsuarioRepository? _usuarioRepo;
  final NotificationService _notificaciones;
  final NotificacionService _notificacionService;
  final AudioService _audioService;

  late final Timer _reloj;
  StreamSubscription<List<Tarea>>? _sub;
  StreamSubscription<List<Tarea>>? _subSemana;
  StreamSubscription<Object?>? _subUsuario;
  bool _disposed = false;

  DateTime _now;
  List<Tarea> _tareas = [];
  List<Tarea> _todasDesdeHoy = [];
  final List<MealItem> _meals;
  final List<MoodOption> _moods;
  final String _reminder;

  FiltroTareas _filtro = FiltroTareas.todas;
  bool _dayCompleted = false;
  String? _error;
  String? _aviso;

  // Control de avisos sonoros/visuales de Plan B (HU 27)
  final Set<String> _propuestasPlanBAvisadas = {};
  final Set<String> _propuestasPlanBMostradas = {};
  String? _ultimaTareaPlanBAceptadaId;

  // Vista semanal
  VistaAgenda _vista = VistaAgenda.diaria;
  bool _vistaSemanalHabilitada;
  DateTime? _lunes;
  DateTime? _diaSeleccionado;
  List<Tarea> _tareasSemana = [];
  bool _cargandoSemana = false;

  // HU 21.1: tareas favoritas
  List<TareaFavorita> _favoritas = const [];

  // HU 45: mañana / tarde (Mi tiempo libre)
  bool _tiempoLibreHabilitado;
  late FranjaDia _franja;

  // ---- Datos para la vista ----
  List<Tarea> get tasks =>
      List.unmodifiable(_tareas.where(_cumpleFiltro).where(_esDeLaFranja));
  List<MealItem> get meals => List.unmodifiable(_meals);
  List<MoodOption> get moods => List.unmodifiable(_moods);
  String get reminder => _reminder;
  String? get error => _error;

  int get totalCount => _tareas.length;
  int get completedCount => _tareas.where(esCompletada).length;

  FiltroTareas get filtro => _filtro;
  bool get dayCompleted => _dayCompleted;

  /// Primera tarea con propuesta de Plan B pendiente de aceptar por el alumno (HU 27).
  Tarea? get tareaConPropuestaPlanB => _tareas
      .where((t) => !esCompletada(t) && t.tienePlanBPropuestoPara(alumnoId))
      .firstOrNull;

  /// Comprueba si la propuesta actual aún no ha abierto su diálogo emergente.
  bool debeMostrarModalPlanB(Tarea tarea) {
    final prop = tarea.propuestaPlanBPara(alumnoId);
    if (prop == null || !prop.estaPropuesto) return false;
    final clave = '${tarea.id}_${prop.incidenciaId}';
    return !_propuestasPlanBMostradas.contains(clave);
  }

  void marcarModalPlanBMostrado(Tarea tarea) {
    final prop = tarea.propuestaPlanBPara(alumnoId);
    if (prop == null) return;
    _propuestasPlanBMostradas.add('${tarea.id}_${prop.incidenciaId}');
  }

  String? consumirTareaPlanBAceptada() {
    final id = _ultimaTareaPlanBAceptadaId;
    _ultimaTareaPlanBAceptadaId = null;
    return id;
  }

  // ---- Estado de cada tarea ----
  bool esCompletada(Tarea t) => t.estaFinalizadaPara(alumnoId, _now);

  bool esCerradaAutomaticamente(Tarea t) => t.cerradaAutomaticamente(_now);

  bool esActual(Tarea t) =>
      !esCompletada(t) &&
      !_now.isBefore(t.horaInicio) &&
      _now.isBefore(t.horaFinal);

  bool esProxima(Tarea t) => !esCompletada(t) && t.horaInicio.isAfter(_now);

  bool _cumpleFiltro(Tarea t) => switch (_filtro) {
    FiltroTareas.todas => true,
    FiltroTareas.actuales => esActual(t),
    FiltroTareas.pendientes => !esCompletada(t),
    FiltroTareas.completadas => esCompletada(t),
  };

  /// Sin acceso a Mi tiempo libre se ve el día entero, como siempre.
  bool _esDeLaFranja(Tarea t) {
    return !_tiempoLibreHabilitado || FranjaDia.de(t.horaInicio) == _franja;
  }

  // ---- HU 45 y HU 37.1: Mi tiempo libre ----
  bool get tiempoLibreHabilitado => _tiempoLibreHabilitado;
  FranjaDia get franja => _franja;
  DateTime get hoy => _soloFecha(_now);

  List<Tarea> tareasOcioDe(DateTime dia) =>
      _todasDesdeHoy
          .where((t) => _mismoDia(t.fecha, dia) && t.esDeTiempoLibre)
          .toList()
        ..sort((a, b) => a.horaInicio.compareTo(b.horaInicio));

  List<Tarea> tareasEscolaresDe(DateTime dia) => _todasDesdeHoy
      .where(
        (t) =>
            _mismoDia(t.fecha, dia) &&
            t.creadaPor != alumnoId &&
            !t.esDeTiempoLibre &&
            t.aulaId.trim().toLowerCase() != 'casa',
      )
      .toList();

  /// Comprueba si [horaInicio]-[horaFinal] solapa con el horario lectivo o con
  /// alguna tarea escolar asignada al alumno ese día. Devuelve null si es válida.
  String? validarHorarioOcio({
    required DateTime horaInicio,
    required DateTime horaFinal,
    String? ignorarTareaId,
  }) {
    if (!horaFinal.isAfter(horaInicio)) {
      return 'La hora de terminar tiene que ser después de la de inicio.';
    }
    if (Tarea.solapaHorarioEscolar(horaInicio, horaFinal)) {
      return 'Ese horario coincide con el colegio (de 08:30 a 14:00). Elige una hora fuera del horario escolar.';
    }
    final conflicto = Tarea.buscarSolapamientoEscolar(
      horaInicio: horaInicio,
      horaFinal: horaFinal,
      tareasDelDia: _todasDesdeHoy,
      alumnoId: alumnoId,
      ignorarTareaId: ignorarTareaId,
    );
    if (conflicto != null) {
      return 'A esa hora ya tienes la actividad escolar «${conflicto.nombre}» '
          '(${Tarea.hhmm(conflicto.horaInicio)} - ${Tarea.hhmm(conflicto.horaFinal)}).';
    }
    return null;
  }

  Future<String?> crearTareaOcio({
    required String nombre,
    String descripcion = '',
    required DateTime fecha,
    required DateTime horaInicio,
    required DateTime horaFinal,
    List<Paso> pasos = const [],
  }) async {
    if (!_tiempoLibreHabilitado) {
      return 'No tienes acceso al módulo Mi tiempo libre.';
    }
    final titulo = nombre.trim();
    if (titulo.isEmpty) return 'Escribe qué vas a hacer.';

    final errorHorario = validarHorarioOcio(
      horaInicio: horaInicio,
      horaFinal: horaFinal,
    );
    if (errorHorario != null) return errorHorario;

    final dia = _soloFecha(fecha);
    final nueva = Tarea(
      id: '',
      nombre: titulo,
      descripcion: descripcion.trim(),
      fecha: dia,
      horario: horaInicio.hour < FranjaDia.horaInicioTarde ? 'mañana' : 'tarde',
      horaInicio: horaInicio,
      horaFinal: horaFinal,
      aulaId: Tarea.aulaTiempoLibre,
      creadaPor: alumnoId,
      alumnoIds: [alumnoId],
      pasos: pasos,
    );

    try {
      final idGuardada = await _tareaRepo.guardarTarea(nueva);
      final idFinal = idGuardada.isNotEmpty
          ? idGuardada
          : 'ocio_${DateTime.now().microsecondsSinceEpoch}';
      final creada = nueva.copyWith(id: idFinal);
      _todasDesdeHoy = [
        ..._todasDesdeHoy.where((t) => t.id != creada.id),
        creada,
      ]..sort((a, b) => a.horaInicio.compareTo(b.horaInicio));
      if (_mismoDia(dia, _now)) {
        _tareas = _todasDesdeHoy.where((t) => _mismoDia(t.fecha, _now)).toList();
      }
      notifyListeners();
      return null;
    } catch (e) {
      debugPrint('Error creando tarea de ocio: $e');
      return 'No se ha podido guardar la actividad. Inténtalo otra vez.';
    }
  }

  Future<String?> actualizarTareaOcio(Tarea tareaEditada) async {
    if (!_tiempoLibreHabilitado) {
      return 'No tienes acceso al módulo Mi tiempo libre.';
    }
    if (!tareaEditada.esPropiaDeOcio(alumnoId)) {
      return 'Solo puedes editar tus propias actividades de ocio.';
    }
    final titulo = tareaEditada.nombre.trim();
    if (titulo.isEmpty) return 'Escribe qué vas a hacer.';

    final errorHorario = validarHorarioOcio(
      horaInicio: tareaEditada.horaInicio,
      horaFinal: tareaEditada.horaFinal,
      ignorarTareaId: tareaEditada.id,
    );
    if (errorHorario != null) return errorHorario;

    final dia = _soloFecha(tareaEditada.fecha);
    final actualizada = tareaEditada.copyWith(
      nombre: titulo,
      descripcion: tareaEditada.descripcion.trim(),
      fecha: dia,
      horario: tareaEditada.horaInicio.hour < FranjaDia.horaInicioTarde
          ? 'mañana'
          : 'tarde',
    );

    try {
      await _tareaRepo.actualizarTarea(actualizada);
      _todasDesdeHoy = [
        ..._todasDesdeHoy.where((t) => t.id != actualizada.id),
        actualizada,
      ]..sort((a, b) => a.horaInicio.compareTo(b.horaInicio));
      _tareas = _todasDesdeHoy.where((t) => _mismoDia(t.fecha, _now)).toList();
      notifyListeners();
      return null;
    } catch (e) {
      debugPrint('Error actualizando tarea de ocio: $e');
      return 'No se ha podido actualizar la actividad. Inténtalo otra vez.';
    }
  }

  Future<bool> eliminarTareaOcio(String tareaId) async {
    if (!_tiempoLibreHabilitado) return false;
    final actual = _todasDesdeHoy.where((t) => t.id == tareaId).firstOrNull;
    if (actual == null || !actual.esPropiaDeOcio(alumnoId)) return false;

    try {
      await _tareaRepo.eliminarTarea(tareaId);
      _todasDesdeHoy = _todasDesdeHoy.where((t) => t.id != tareaId).toList();
      _tareas = _todasDesdeHoy.where((t) => _mismoDia(t.fecha, _now)).toList();
      notifyListeners();
      return true;
    } catch (e) {
      _avisar('No se ha podido borrar la actividad', e);
      return false;
    }
  }

  /// HU 37.2: amigos autorizados de la red del centro a los que se puede invitar.
  Future<List<Usuario>> cargarAmigosAutorizados(Usuario alumno) async {
    if (!_tiempoLibreHabilitado || !alumno.puedeUsarTiempoLibre) {
      return const [];
    }
    return _usuarioRepo?.getAmigosAutorizados(alumno) ?? const [];
  }

  /// HU 37.2: envía notificaciones de invitación a los amigos seleccionados y
  /// registra sus ids en la actividad de ocio.
  Future<({int enviadas, String? error})> invitarAmigosATarea({
    required Tarea tarea,
    required Usuario emisor,
    required List<Usuario> amigos,
  }) async {
    if (!_tiempoLibreHabilitado || !emisor.puedeUsarTiempoLibre) {
      return (enviadas: 0, error: 'No tienes acceso al módulo Mi tiempo libre.');
    }
    if (!tarea.esPropiaDeOcio(emisor.id)) {
      return (
        enviadas: 0,
        error: 'Solo puedes invitar amigos a tus propias actividades de ocio.',
      );
    }
    if (amigos.isEmpty) {
      return (enviadas: 0, error: 'Elige al menos un amigo para invitar.');
    }

    final validos = amigos
        .where((a) => emisor.puedeInvitarA(a) && !tarea.invitadosIds.contains(a.id))
        .toList();
    if (validos.isEmpty) {
      return (
        enviadas: 0,
        error: 'No hay compañeros nuevos autorizados para invitar.',
      );
    }

    final dd = tarea.fecha.day.toString().padLeft(2, '0');
    final mm = tarea.fecha.month.toString().padLeft(2, '0');
    final pictoUrl = tarea.pictogramas.isNotEmpty
        ? tarea.pictogramas.first.urlResuelta
        : null;
    final ahora = DateTime.now();

    try {
      for (final amigo in validos) {
        final noti = Notificacion(
          idNotificacion: '',
          idTarea: tarea.id,
          idAlumnos: [amigo.id],
          idFamiliares: const [],
          fecha: ahora,
          hora: tarea.horaInicio,
          titulo: 'Invitación a ${tarea.nombre}',
          mensaje:
              '${emisor.nombre} te invita a «${tarea.nombre}» el $dd/$mm '
              'de ${Tarea.hhmm(tarea.horaInicio)} a ${Tarea.hhmm(tarea.horaFinal)}.',
          pictogramaId: tarea.pictogramaId,
          pictogramaUrl: pictoUrl,
          emisorId: emisor.id,
          emisorNombre: emisor.nombre,
          urgente: false,
          tipo: Notificacion.tipoInvitacionOcio,
          estadoInvitacion: 'pendiente',
        );
        await _notificacionService.guardarNotificacionEnBD(noti);
      }

      final actualizada = tarea.copyWith(
        invitadosIds: {
          ...tarea.invitadosIds,
          for (final a in validos) a.id,
        }.toList(),
      );
      await _tareaRepo.actualizarTarea(actualizada);
      _todasDesdeHoy = [
        ..._todasDesdeHoy.where((t) => t.id != actualizada.id),
        actualizada,
      ]..sort((a, b) => a.horaInicio.compareTo(b.horaInicio));
      _tareas = _todasDesdeHoy.where((t) => _mismoDia(t.fecha, _now)).toList();
      notifyListeners();
      return (enviadas: validos.length, error: null);
    } catch (e) {
      debugPrint('Error enviando invitaciones de ocio: $e');
      return (
        enviadas: 0,
        error: 'No se pudo enviar la invitación. Inténtalo otra vez.',
      );
    }
  }

  void abrirAgendaEnOcio(DateTime dia) {
    if (_mismoDia(dia, _now)) {
      _vista = VistaAgenda.diaria;
      final ocio = tareasOcioDe(dia);
      _franja = ocio.isNotEmpty
          ? FranjaDia.de(ocio.first.horaInicio)
          : FranjaDia.tarde;
      notifyListeners();
      return;
    }
    if (_vistaSemanalHabilitada) {
      _vista = VistaAgenda.semanal;
      _lunes = _lunesDe(dia);
      _diaSeleccionado = _soloFecha(dia);
      _escucharSemana();
      notifyListeners();
    } else {
      _vista = VistaAgenda.diaria;
      notifyListeners();
    }
  }

  void setFranja(FranjaDia franja) {
    if (_franja == franja) {
      return;
    }
    _franja = franja;
    notifyListeners();
  }

  static bool _mismoDia(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  // ---- Vista semanal ----
  VistaAgenda get vista => _vista;
  bool get vistaSemanalHabilitada => _vistaSemanalHabilitada;
  bool get cargandoSemana => _cargandoSemana;

  DateTime get lunes => _lunes ?? _lunesDe(_now);
  DateTime get diaSeleccionado => _diaSeleccionado ?? _soloFecha(_now);

  List<DateTime> get diasSemana => [
    for (var i = 0; i < 7; i++)
      DateTime(lunes.year, lunes.month, lunes.day + i),
  ];

  bool esHoy(DateTime dia) => _mismoDia(dia, _now);

  List<Tarea> tareasDe(DateTime dia) =>
      _tareasSemana.where((t) => _mismoDia(t.fecha, dia)).toList();

  List<Tarea> get tareasDiaSeleccionado => tareasDe(diaSeleccionado);

  String get textoSemana {
    final dom = diasSemana.last;
    final mesL = _months[lunes.month - 1].toLowerCase();
    final mesD = _months[dom.month - 1].toLowerCase();
    return lunes.month == dom.month
        ? 'Del ${lunes.day} al ${dom.day} de $mesD'
        : 'Del ${lunes.day} de $mesL al ${dom.day} de $mesD';
  }

  String nombreDia(DateTime dia) => _weekdays[dia.weekday - 1];

  static DateTime _soloFecha(DateTime d) => DateTime(d.year, d.month, d.day);

  static DateTime _lunesDe(DateTime d) =>
      DateTime(d.year, d.month, d.day - (d.weekday - 1));

  // ---- Fecha ----
  String get weekdayName => _weekdays[_now.weekday - 1];
  String get weekdayInitial => weekdayName[0];
  int get dayNumber => _now.day;
  String get monthName => _months[_now.month - 1];
  int get year => _now.year;

  String get dayNote {
    switch (_now.weekday) {
      case DateTime.monday:
        return 'Día de inicio';
      case DateTime.friday:
        return 'Último día';
      default:
        return 'Hoy';
    }
  }

  String get season {
    final m = _now.month;
    if (m == 12 || m <= 2) return 'Invierno';
    if (m <= 5) return 'Primavera';
    if (m <= 8) return 'Verano';
    return 'Otoño';
  }

  Future<void> _inicializarAgenda() async {
    try {
      await _notificaciones.init();
    } catch (e) {
      debugPrint('Error al inicializar notificaciones: $e');
    }

    if (_disposed) return;
    _iniciarStream();
  }

  // ---- Carga (Stream) y Reloj ----
  void _iniciarStream() {
    _sub?.cancel();
    _sub = _tareaRepo
        .streamTareasAlumnoDesde(alumnoId, _now)
        .listen(
          _onTareas,
          onError: (Object e) {
            _error = 'No se pudieron cargar las tareas.';
            notifyListeners();
          },
        );
  }

  void _onTareas(List<Tarea> todas) {
    // 1. Filtrar las participables (para validar ocio y listar tiempo libre),
    // aplicar el Plan B aceptado si procede y ordenarlas
    final participables = todas
        .where((t) => t.puedeParticipar(alumnoId))
        .map((t) => t.paraAlumno(alumnoId))
        .toList()
      ..sort((a, b) => a.horaInicio.compareTo(b.horaInicio));
    _todasDesdeHoy = participables;

    final hoy = participables.where((t) => _mismoDia(t.fecha, _now)).toList();
    _tareas = hoy;

    // 2. Detectar si acaba de llegar una propuesta de Plan B para avisar con audio
    final propuestaPendiente = tareaConPropuestaPlanB;
    if (propuestaPendiente != null) {
      final prop = propuestaPendiente.propuestaPlanBPara(alumnoId)!;
      final clave = '${propuestaPendiente.id}_${prop.incidenciaId}';
      if (_propuestasPlanBAvisadas.add(clave)) {
        _reproducirAvisoPlanB(propuestaPendiente);
      }
    }

    // 3. Programar notificaciones locales
    _notificaciones.reprogramar(
      _tareas.where((t) => !esCompletada(t)).toList(),
    );
    notifyListeners();
  }

  Future<void> _reproducirAvisoPlanB(Tarea tarea) async {
    final prop = tarea.propuestaPlanBPara(alumnoId);
    if (prop == null) return;
    try {
      await _audioService.reproducirExito();
    } catch (_) {}

    final urlAudio = prop.planB.audioUrl;
    if (urlAudio != null && urlAudio.isNotEmpty) {
      await _audioService.reproducirAudio(urlAudio);
    } else {
      await _audioService.leerTexto(
        'Hola. Hay un cambio tranquilo en tu agenda. '
        '${prop.motivo}. '
        'Ahora vamos a hacer: ${prop.planB.tituloVisible}.',
      );
    }
  }

  /// Reproduce la explicación completa de la propuesta de Plan B (HU 27).
  Future<void> escucharExplicacionPlanB(Tarea tarea) async {
    final prop = tarea.propuestaPlanBPara(alumnoId);
    if (prop == null) return;
    final urlAudio = prop.planB.audioUrl;
    if (urlAudio != null && urlAudio.isNotEmpty) {
      await _audioService.reproducirAudio(urlAudio);
      return;
    }
    final detalle = prop.planB.descripcion.trim().isNotEmpty
        ? ' ${prop.planB.descripcion.trim()}.'
        : '';
    await _audioService.leerTexto(
      'Cambio de actividad. ${prop.motivo}. '
      'La nueva actividad es: ${prop.planB.tituloVisible}.$detalle',
    );
  }

  /// HU 27: el alumno acepta la propuesta de Plan B y carga la nueva actividad.
  Future<bool> aceptarPlanB(String tareaId) async {
    final i = _tareas.indexWhere((t) => t.id == tareaId);
    if (i == -1) return false;
    final original = _tareas[i];
    final prop = original.propuestaPlanBPara(alumnoId);
    if (prop == null) return false;

    final aceptada = prop.copyWith(
      estado: EstadoPropuestaPlanB.aceptado,
      fechaAceptacion: DateTime.now(),
    );
    final actualizada = original.copyWith(
      planesBPropuestos: {...original.planesBPropuestos, alumnoId: aceptada},
    );

    _tareas[i] = actualizada.paraAlumno(alumnoId);
    _ultimaTareaPlanBAceptadaId = tareaId;
    _audioService.reproducirExito();
    notifyListeners();

    try {
      await _tareaRepo.aceptarPlanB(tareaId, alumnoId);
      return true;
    } catch (e) {
      _tareas[i] = original;
      _ultimaTareaPlanBAceptadaId = null;
      _avisar('No se pudo aceptar el cambio de actividad', e);
      return false;
    }
  }

  void _tick() {
    final antes = _now;
    _now = DateTime.now();
    if (antes.day != _now.day || antes.month != _now.month) {
      _iniciarStream();
    } else {
      notifyListeners();
    }
  }

  // ---- Acciones ----
  Future<bool> cambiarVistaSemanalHabilitada(bool activar) async {
    final anterior = _vistaSemanalHabilitada;
    final anteriorVista = _vista;
    _vistaSemanalHabilitada = activar;
    if (!activar) setVista(VistaAgenda.diaria);
    notifyListeners();
    try {
      await _usuarioRepo?.actualizarPreferenciaVisualizacion(
        alumnoId,
        activar ? Usuario.vistaSemanal : '',
      );
      return true;
    } catch (e) {
      _vistaSemanalHabilitada = anterior;
      if (anterior) setVista(anteriorVista);
      _avisar('No se ha podido guardar el cambio', e);
      return false;
    }
  }

  void setVista(VistaAgenda vista) {
    if (vista == VistaAgenda.semanal && !_vistaSemanalHabilitada) return;
    if (vista == VistaAgenda.tiempoLibre && !_tiempoLibreHabilitado) return;
    if (_vista == vista) return;
    _vista = vista;
    if (vista == VistaAgenda.semanal) {
      _lunes = _lunesDe(_now);
      _diaSeleccionado = _soloFecha(_now);
      _escucharSemana();
    } else {
      _subSemana?.cancel();
      _subSemana = null;
    }
    notifyListeners();
  }

  void seleccionarDia(DateTime dia) {
    _diaSeleccionado = _soloFecha(dia);
    notifyListeners();
  }

  void cambiarSemana(int semanas) {
    final l = lunes;
    final d = diaSeleccionado;
    _lunes = DateTime(l.year, l.month, l.day + 7 * semanas);
    _diaSeleccionado = DateTime(d.year, d.month, d.day + 7 * semanas);
    _escucharSemana();
    notifyListeners();
  }

  void _escucharSemana() {
    _subSemana?.cancel();
    _tareasSemana = [];
    _cargandoSemana = true;
    _subSemana = _tareaRepo
        .streamTareasAlumnoSemana(alumnoId, lunes)
        .listen(
          (lista) {
            _tareasSemana = lista
                .where((t) => t.puedeParticipar(alumnoId))
                .map((t) => t.paraAlumno(alumnoId))
                .toList();
            _cargandoSemana = false;
            notifyListeners();
          },
          onError: (Object e) {
            debugPrint('Error cargando la semana: $e');
            _cargandoSemana = false;
            notifyListeners();
          },
        );
  }

  void setFiltro(FiltroTareas filtro) {
    _filtro = filtro;
    notifyListeners();
  }

  Future<bool> toggleTask(String id) async {
    final t = _tareas.where((t) => t.id == id).firstOrNull;
    if (t == null || !t.puedeParticipar(alumnoId)) return false;
    return marcarTarea(id, !esCompletada(t));
  }

  Future<bool> completarTarea(String id) => marcarTarea(id, true);

  Future<bool> marcarTarea(String id, bool completada) async {
    final i = _tareas.indexWhere((t) => t.id == id);
    if (i == -1) return false;
    final original = _tareas[i];
    if (!original.puedeParticipar(alumnoId)) return false;
    if (esCerradaAutomaticamente(original)) return false;

    final mapa = {...original.completadaPor};
    if (completada) {
      mapa[alumnoId] = DateTime.now();
      _audioService.reproducirExito();
    } else {
      mapa.remove(alumnoId);
    }
    _tareas[i] = original.copyWith(completadaPor: mapa);
    notifyListeners();

    try {
      if (completada) {
        await _tareaRepo.marcarCompletada(id, alumnoId);
      } else {
        await _tareaRepo.desmarcarCompletada(id, alumnoId);
      }
      return true;
    } catch (e) {
      debugPrint('Error guardando tarea: $e');
      final j = _tareas.indexWhere((t) => t.id == id);
      if (j != -1) _tareas[j] = original;
      _avisar('No se ha podido guardar la tarea', e);
      return false;
    }
  }

  Tarea? tareaPorId(String id) => _tareas.where((t) => t.id == id).firstOrNull;

  Future<bool> marcarPaso(String tareaId, String pasoId) async {
    final t = tareaPorId(tareaId);
    if (t == null ||
        !t.puedeParticipar(alumnoId) ||
        t.siguientePaso(alumnoId)?.id != pasoId) {
      return false;
    }
    _audioService.reproducirExito();
    return _cambiarPaso(t, pasoId, hecho: true);
  }

  Future<bool> desmarcarPaso(String tareaId, String pasoId) async {
    final t = tareaPorId(tareaId);
    if (t == null || t.ultimoPasoHecho(alumnoId)?.id != pasoId) return false;
    return _cambiarPaso(t, pasoId, hecho: false);
  }

  Future<bool> _cambiarPaso(
    Tarea original,
    String pasoId, {
    required bool hecho,
  }) async {
    final mios = [...?original.pasosHechos[alumnoId]];
    hecho ? mios.add(pasoId) : mios.remove(pasoId);
    _reemplazar(
      original.copyWith(pasosHechos: {...original.pasosHechos, alumnoId: mios}),
    );
    notifyListeners();

    try {
      if (hecho) {
        await _tareaRepo.marcarPaso(original.id, alumnoId, pasoId);
      } else {
        await _tareaRepo.desmarcarPaso(original.id, alumnoId, pasoId);
      }
      return true;
    } catch (e) {
      _reemplazar(original);
      _avisar('No se ha podido guardar el paso', e);
      return false;
    }
  }

  void _reemplazar(Tarea tarea) {
    final i = _tareas.indexWhere((t) => t.id == tarea.id);
    if (i != -1) _tareas[i] = tarea;
  }

  // ---- HU 21.1: favoritas ----
  List<TareaFavorita> get favoritas => List.unmodifiable(_favoritas);

  bool esFavorita(Tarea tarea) {
    return _favoritas.any((f) => f.corresponde(tarea));
  }

  /// Pone o quita el corazón. Si ya hay 3, no la ancla y avisa en voz alta.
  Future<ResultadoFavorita> alternarFavorita(Tarea tarea) async {
    final anteriores = _favoritas;
    final quitar = esFavorita(tarea);

    if (!quitar && anteriores.length >= Usuario.maxTareasFavoritas) {
      readAloud(textoLimiteFavoritas);
      return ResultadoFavorita.limiteAlcanzado;
    }

    if (quitar) {
      _favoritas = anteriores.where((f) => !f.corresponde(tarea)).toList();
    } else {
      _favoritas = [...anteriores, TareaFavorita.desdeTarea(tarea)];
    }
    notifyListeners();

    try {
      await _usuarioRepo?.guardarTareasFavoritas(alumnoId, _favoritas);
      return quitar ? ResultadoFavorita.quitada : ResultadoFavorita.anclada;
    } catch (e) {
      _favoritas = anteriores;
      _avisar('No se ha podido guardar tu favorita', e);
      return ResultadoFavorita.error;
    }
  }

  static const textoLimiteFavoritas =
      'Ya tienes ${Usuario.maxTareasFavoritas} favoritas. Quita un corazón para poner otro.';

  /// HU 22: guarda emoción y estrellas de una tarea terminada
  /// (y la deja completada en la misma escritura).
  Future<bool> guardarValoracion(
    String tareaId,
    String emocionId,
    int estrellas,
  ) async {
    final i = _tareas.indexWhere((t) => t.id == tareaId);
    if (i == -1) return false;
    final original = _tareas[i];
    _tareas[i] = original.copyWith(
      completadaPor: {
        ...original.completadaPor,
        alumnoId: original.completadaPor[alumnoId] ?? DateTime.now(),
      },
      valoraciones: {
        ...original.valoraciones,
        alumnoId: ValoracionTarea(
          emocionId: emocionId,
          estrellas: estrellas,
          fecha: DateTime.now(),
        ),
      },
    );
    notifyListeners();
    try {
      await _tareaRepo.guardarValoracion(
        tareaId: tareaId,
        alumnoId: alumnoId,
        emocionId: emocionId,
        estrellas: estrellas,
      );
      return true;
    } catch (e) {
      debugPrint('Error guardando valoración: $e');
      final j = _tareas.indexWhere((t) => t.id == tareaId);
      if (j != -1) _tareas[j] = original;
      _avisar('No se ha podido guardar cómo te has sentido', e);
      return false;
    }
  }

  Future<bool> guardarValoracionDia(String emocionId, int estrellas) async {
    try {
      await _tareaRepo.guardarValoracionDia(
        alumnoId: alumnoId,
        dia: _now,
        emocionId: emocionId,
        estrellas: estrellas,
      );
      _dayCompleted = true;
      _audioService.reproducirExito();
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Error guardando valoración del día: $e');
      _avisar('No se ha podido guardar cómo ha ido el día', e);
      return false;
    }
  }

  String? consumirAviso() {
    final a = _aviso;
    _aviso = null;
    return a;
  }

  void _avisar(String texto, Object e) {
    debugPrint('$texto: $e');
    _aviso = '$texto. Inténtalo otra vez.';
    notifyListeners();
  }

  void clearError() {
    _error = null;
    _iniciarStream();
    notifyListeners();
  }

  void readAloud([String? text]) {
    final textoALeer =
        text ??
        'Rutina del día. Tienes ${totalCount - completedCount} tareas pendientes.';
    _audioService.leerTexto(textoALeer);
  }

  void playTaskAudio(String url) {
    _audioService.reproducirAudio(url);
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _sub?.cancel();
    _subSemana?.cancel();
    _subUsuario?.cancel();
    _reloj.cancel();
    _notificaciones.cancelarTodos();
    super.dispose();
  }
}
