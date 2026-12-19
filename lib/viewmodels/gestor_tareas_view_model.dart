import 'package:flutter/foundation.dart';
import '../data/menu_mensual_pdf.dart';

import '../data/notificacion_repository.dart';
import '../data/tarea_repository.dart';
import '../data/usuario_repository.dart';
import '../data/storage_repositoty.dart';
import '../models/notificacion.dart';
import '../models/paso.dart';
import '../models/tarea.dart';
import '../models/usuario.dart';
import '../views/profesor/gestor_tareas_page.dart';

class GestorTareasViewModel extends ChangeNotifier {
  final TareaRepository _tareaRepo;
  final StorageRepository _storageRepo = StorageRepository();
  final UsuarioRepository _usuarioRepo;
  final NotificacionRepository _notificacionService;

  GestorTareasViewModel({
    required TareaRepository tareaRepo,
    required UsuarioRepository usuarioRepo,
    NotificacionRepository? notificacionService,
  }) : _tareaRepo = tareaRepo,
       _usuarioRepo = usuarioRepo,
       _notificacionService = notificacionService ?? NotificacionRepository();

  List<Usuario> _alumnos = [];
  List<Tarea> _tareas = [];
  DateTime _fechaSeleccionada = DateTime.now();
  bool _cargando = false;
  bool _subiendoMultimedia = false;

  List<Usuario> get alumnos => _alumnos;
  List<Tarea> get tareas => _tareas;
  DateTime get fechaSeleccionada => _fechaSeleccionada;
  bool get cargando => _cargando;
  bool get subiendoMultimedia => _subiendoMultimedia;

  void _actualizarIUCargando() {
    _cargando = true;
    notifyListeners();
  }

  void _actualizarIUTieneInformacion() {
    _cargando = false;
    notifyListeners();
  }

  void _actualizarIUSubiendoMultimedia(bool estado) {
    _subiendoMultimedia = estado;
    notifyListeners();
  }

  Future<void> adjuntarVideoATarea(String tareaId) async {
    _actualizarIUSubiendoMultimedia(true);
    try {
      String? url = await _storageRepo.seleccionarYSubirVideo();
      if (url != null) {
        await _tareaRepo.actualizarRecursosMultimedia(tareaId, videoUrl: url);
        // Recargamos la lista para que la interfaz muestre el cambio de inmediato
        _tareas = await _tareaRepo.getTareasPorFecha(_fechaSeleccionada);
      }
    } catch (e) {
      debugPrint("Error al adjuntar vídeo: $e");
    } finally {
      _actualizarIUSubiendoMultimedia(false);
    }
  }

  Future<void> adjuntarAudioATarea(String tareaId) async {
    _actualizarIUSubiendoMultimedia(true);
    try {
      String? url = await _storageRepo.seleccionarYSubirAudio();
      if (url != null) {
        await _tareaRepo.actualizarRecursosMultimedia(tareaId, audioUrl: url);
        _tareas = await _tareaRepo.getTareasPorFecha(_fechaSeleccionada);
      }
    } catch (e) {
      debugPrint("Error al adjuntar audio: $e");
    } finally {
      _actualizarIUSubiendoMultimedia(false);
    }
  }

  Future<void> adjuntarEnlaceWeb(String tareaId, String url) async {
    _actualizarIUSubiendoMultimedia(true);
    try {
      await _tareaRepo.actualizarRecursosMultimedia(tareaId, enlaceWeb: url);
      _tareas = await _tareaRepo.getTareasPorFecha(_fechaSeleccionada);
    } catch (e) {
      debugPrint("Error al adjuntar enlace: $e");
    } finally {
      _actualizarIUSubiendoMultimedia(false);
    }
  }

  Future<void> cargarDatos() async {
    _actualizarIUCargando();

    final resultados = await Future.wait<dynamic>([
      _usuarioRepo.getAlumnos(),
      _tareaRepo.getTareasPorFecha(_fechaSeleccionada),
    ]);

    _alumnos = resultados[0] as List<Usuario>;
    _tareas = resultados[1] as List<Tarea>;

    _actualizarIUTieneInformacion();
  }

  Future<void> cambiarFecha(DateTime nuevaFecha) async {
    _fechaSeleccionada = nuevaFecha;
    _actualizarIUCargando();

    _tareas = await _tareaRepo.getTareasPorFecha(nuevaFecha);
    _actualizarIUTieneInformacion();
  }

  Future<List<Tarea>> obtenerTareasSemana(DateTime lunes) =>
      _tareaRepo.getTareasPorRango(
        lunes,
        DateTime(lunes.year, lunes.month, lunes.day + 7),
      );

  Future<bool> crearTarea({
    required Tarea nuevaTarea,
    required TipoAsignacion tipo,
    FrecuenciaRecurrencia? frecuencia,
    Set<int> diasSemana = const {},
  }) async {
    try {
      _actualizarIUCargando();

      final tareaNormalizada = _normalizarAutorizaciones(nuevaTarea);

      if (tipo == TipoAsignacion.recurrente && frecuencia != null) {
        final tareasRecurrentes = _generarRecurrencias(
          tareaNormalizada,
          frecuencia,
          diasSemana,
        );
        final ids = await _tareaRepo.guardarTareasBatch(tareasRecurrentes);
        if (tareaNormalizada.requiereAutorizacion && ids.isNotEmpty) {
          for (var i = 0; i < tareasRecurrentes.length && i < ids.length; i++) {
            final t = tareasRecurrentes[i].copyWith(id: ids[i]);
            await _enviarSolicitudesAutorizacion(
              t,
              t.autorizaciones.entries
                  .where((e) => e.value.estaPendiente)
                  .map((e) => e.key)
                  .toList(),
            );
          }
        }
      } else {
        final tareaId = await _tareaRepo.guardarTarea(tareaNormalizada);
        if (tareaNormalizada.requiereAutorizacion) {
          final pendientes = tareaNormalizada.autorizaciones.entries
              .where((e) => e.value.estaPendiente)
              .map((e) => e.key)
              .toList();
          if (pendientes.isNotEmpty) {
            await _enviarSolicitudesAutorizacion(
              tareaNormalizada.copyWith(id: tareaId),
              pendientes,
            );
          }
        }
      }

      _tareas = await _tareaRepo.getTareasPorFecha(_fechaSeleccionada);
      return true;
    } catch (e) {
      return false;
    } finally {
      _actualizarIUTieneInformacion();
    }
  }

  Future<bool> actualizarTarea(Tarea tarea) async {
    try {
      _actualizarIUCargando();
      final anterior = _tareas.where((t) => t.id == tarea.id).firstOrNull;
      final normalizada = _normalizarAutorizaciones(tarea);

      await _tareaRepo.actualizarTarea(normalizada);

      if (normalizada.requiereAutorizacion) {
        final nuevosPendientes = normalizada.autorizaciones.entries
            .where(
              (e) =>
                  e.value.estaPendiente &&
                  !(anterior?.autorizaciones.containsKey(e.key) ?? false),
            )
            .map((e) => e.key)
            .toList();
        if (nuevosPendientes.isNotEmpty) {
          await _enviarSolicitudesAutorizacion(normalizada, nuevosPendientes);
        }
      }

      _tareas = await _tareaRepo.getTareasPorFecha(_fechaSeleccionada);
      return true;
    } catch (e) {
      return false;
    } finally {
      _actualizarIUTieneInformacion();
    }
  }

  /// Garantiza que una actividad con [requiereAutorizacion] no incluya en
  /// [Tarea.alumnoIds] a alumnos sin estado `Permitido`.
  Tarea _normalizarAutorizaciones(Tarea tarea) {
    if (!tarea.requiereAutorizacion) return tarea;

    final invitados = tarea.alumnosInvitadosIds;
    final mapa = <String, AutorizacionAlumno>{
      for (final id in invitados)
        id:
            tarea.autorizaciones[id] ??
            const AutorizacionAlumno(estado: EstadoAutorizacion.pendiente),
    };
    final permitidos = mapa.entries
        .where((e) => e.value.estaPermitida)
        .map((e) => e.key)
        .toList();

    return tarea.copyWith(alumnoIds: permitidos, autorizaciones: mapa);
  }

  Future<void> _enviarSolicitudesAutorizacion(
    Tarea tarea,
    List<String> alumnoIds,
  ) async {
    if (alumnoIds.isEmpty) return;

    final usuarios = await _usuarioRepo.listarUsuarios();
    final familiares = usuarios
        .where(
          (u) =>
              u.rol == RolUsuario.familiar && u.estado == EstadoCuenta.activa,
        )
        .toList();
    final emisor = usuarios.where((u) => u.id == tarea.creadaPor).firstOrNull;

    final fechaStr =
        '${tarea.fecha.day.toString().padLeft(2, '0')}/${tarea.fecha.month.toString().padLeft(2, '0')}/${tarea.fecha.year}';

    for (final alumnoId in alumnoIds) {
      final familiaresAlumno = familiares
          .where((f) => f.alumnoIds.contains(alumnoId))
          .toList();
      if (familiaresAlumno.isEmpty) continue;

      final alumno =
          _alumnos.where((a) => a.id == alumnoId).firstOrNull ??
          usuarios.where((u) => u.id == alumnoId).firstOrNull;
      final nombreAlumno = alumno?.nombre ?? 'Alumno';

      final detalleDesc = tarea.descripcion.trim().isNotEmpty
          ? '\n${tarea.descripcion.trim()}'
          : '';
      final detalleAula = tarea.aulaId.trim().isNotEmpty
          ? ' · Lugar: ${tarea.aulaId.trim()}'
          : '';

      final aviso = Notificacion(
        idNotificacion: '',
        idTarea: tarea.id,
        idAlumnos: const [],
        idFamiliares: familiaresAlumno.map((f) => f.id).toList(),
        fecha: DateTime.now(),
        hora: DateTime.now(),
        titulo: 'Autorización: ${tarea.nombre}',
        mensaje:
            'Solicitud de autorización para $nombreAlumno en la actividad colectiva '
            '"${tarea.nombre}" ($fechaStr, ${tarea.tramoHorario}$detalleAula).$detalleDesc',
        emisorId: tarea.creadaPor,
        emisorNombre: emisor?.nombre ?? 'Profesorado',
        urgente: true,
        tipo: Notificacion.tipoAutorizacionActividad,
        alumnoObjetivoId: alumnoId,
        alumnoObjetivoNombre: nombreAlumno,
        estadoAutorizacion: EstadoAutorizacion.pendiente.name,
      );

      await _notificacionService.guardarNotificacionEnBD(aviso);
    }
  }

  /// Avisa a las familias de los alumnos de que ya está el menú de [mes]
  /// para que lo vean o lo descarguen. Devuelve a cuántas ha avisado.
  Future<int> avisarMenuFamilias(DateTime mes, String profesorId) async {
    final alumnoIds = _alumnos.map((a) => a.id).toSet();
    final usuarios = await _usuarioRepo.listarUsuarios();
    final familiares = usuarios
        .where(
          (u) =>
              u.rol == RolUsuario.familiar &&
              u.estado == EstadoCuenta.activa &&
              u.alumnoIds.any(alumnoIds.contains),
        )
        .map((u) => u.id)
        .toList();
    if (familiares.isEmpty) return 0;
    final emisor = usuarios.where((u) => u.id == profesorId).firstOrNull;
    final nombreMes = MenuMensualPdf.nombreMes(mes);
    final ahora = DateTime.now();
    await _notificacionService.guardarNotificacionEnBD(
      Notificacion(
        idNotificacion: '',
        idTarea: '',
        idAlumnos: const [],
        idFamiliares: familiares,
        fecha: ahora,
        hora: ahora,
        titulo: 'Menú del comedor de $nombreMes',
        mensaje:
            'Ya está el menú del comedor de $nombreMes. Puedes verlo y '
            'descargarlo en "Menú del comedor".',
        emisorId: profesorId,
        emisorNombre: emisor?.nombre ?? 'Profesorado',
        urgente: false,
        tipo: Notificacion.tipoMenuMensual,
      ),
    );
    return familiares.length;
  }

  Future<bool> actualizarPasos(String tareaId, List<Paso> pasos) async {
    try {
      _actualizarIUCargando();
      await _tareaRepo.actualizarPasos(tareaId, pasos);
      _tareas = await _tareaRepo.getTareasPorFecha(_fechaSeleccionada);
      return true;
    } catch (e) {
      return false;
    } finally {
      _actualizarIUTieneInformacion();
    }
  }

  Future<bool> eliminarTarea(String tareaId) async {
    try {
      _actualizarIUCargando();
      await _tareaRepo.eliminarTarea(tareaId);
      _tareas = await _tareaRepo.getTareasPorFecha(_fechaSeleccionada);
      return true;
    } catch (e) {
      return false;
    } finally {
      _actualizarIUTieneInformacion();
    }
  }

  Future<bool> cerrarTarea(Tarea tarea) async {
    try {
      _actualizarIUCargando();
      await _tareaRepo.cerrarTarea(tarea.id, tarea.alumnoIds);
      _tareas = await _tareaRepo.getTareasPorFecha(_fechaSeleccionada);
      return true;
    } catch (e) {
      return false;
    } finally {
      _actualizarIUTieneInformacion();
    }
  }

  /// HU 25: activa a mano el Plan B de la tarea para todos sus alumnos.
  Future<bool> activarPlanB(
    Tarea tarea,
    String motivo,
    String pictogramaMotivo,
  ) async {
    try {
      _actualizarIUCargando();
      await _tareaRepo.activarPlanB(
        tarea,
        motivo: motivo,
        pictogramaMotivo: pictogramaMotivo,
      );
      _tareas = await _tareaRepo.getTareasPorFecha(_fechaSeleccionada);
      return true;
    } catch (e) {
      return false;
    } finally {
      _actualizarIUTieneInformacion();
    }
  }

  Future<bool> desactivarPlanB(Tarea tarea) async {
    try {
      _actualizarIUCargando();
      await _tareaRepo.desactivarPlanB(tarea.id);
      _tareas = await _tareaRepo.getTareasPorFecha(_fechaSeleccionada);
      return true;
    } catch (e) {
      return false;
    } finally {
      _actualizarIUTieneInformacion();
    }
  }

  Future<bool> reabrirTarea(Tarea tarea) async {
    try {
      _actualizarIUCargando();
      await _tareaRepo.reabrirTarea(tarea.id, tarea.alumnoIds);
      _tareas = await _tareaRepo.getTareasPorFecha(_fechaSeleccionada);
      return true;
    } catch (e) {
      return false;
    } finally {
      _actualizarIUTieneInformacion();
    }
  }

  List<Tarea> _generarRecurrencias(
    Tarea base,
    FrecuenciaRecurrencia frecuencia,
    Set<int> diasSemana,
  ) {
    final List<Tarea> resultado = [];

    final int anioFinCurso = base.fecha.month >= 9
        ? base.fecha.year + 1
        : base.fecha.year;

    final DateTime finCurso = DateTime(anioFinCurso, 6, 30, 23, 59, 59);
    DateTime fechaCursor = base.fecha;

    while (!fechaCursor.isAfter(finCurso)) {
      final esFinDeSemana =
          fechaCursor.weekday == DateTime.saturday ||
          fechaCursor.weekday == DateTime.sunday;

      final saltar =
          (frecuencia == FrecuenciaRecurrencia.diasLectivos && esFinDeSemana) ||
          (frecuencia == FrecuenciaRecurrencia.diasConcretos &&
              !diasSemana.contains(fechaCursor.weekday));
      if (!saltar) {
        final nuevaInicio = DateTime(
          fechaCursor.year,
          fechaCursor.month,
          fechaCursor.day,
          base.horaInicio.hour,
          base.horaInicio.minute,
        );

        final nuevaFin = DateTime(
          fechaCursor.year,
          fechaCursor.month,
          fechaCursor.day,
          base.horaFinal.hour,
          base.horaFinal.minute,
        );

        resultado.add(
          base.copyWith(
            fecha: fechaCursor,
            horaInicio: nuevaInicio,
            horaFinal: nuevaFin,
          ),
        );
      }

      switch (frecuencia) {
        case FrecuenciaRecurrencia.semanal:
          fechaCursor = fechaCursor.add(const Duration(days: 7));
          break;
        case FrecuenciaRecurrencia.diario:
        case FrecuenciaRecurrencia.diasLectivos:
        case FrecuenciaRecurrencia.diasConcretos:
          fechaCursor = fechaCursor.add(const Duration(days: 1));
          break;
      }
    }

    return resultado;
  }

  Future<String?> subirVideo() async {
    _actualizarIUSubiendoMultimedia(true);
    try {
      return await _storageRepo.seleccionarYSubirVideo();
    } finally {
      _actualizarIUSubiendoMultimedia(false);
    }
  }

  Future<String?> subirAudio() async {
    _actualizarIUSubiendoMultimedia(true);
    try {
      return await _storageRepo.seleccionarYSubirAudio();
    } finally {
      _actualizarIUSubiendoMultimedia(false);
    }
  }
}
