import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/notificacion.dart';
import '../models/plan_b.dart';
import '../models/tarea.dart';
import '../models/usuario.dart';
import 'notificacion_repository.dart';
import 'tarea_repository.dart';
import 'usuario_repository.dart';

/// Repositorio para incidencias logísticas y activación automática de Planes B (HU 26).
class IncidenciaRepository {
  IncidenciaRepository({
    FirebaseFirestore? firestore,
    UsuarioRepository? usuarioRepository,
    TareaRepository? tareaRepository,
    NotificacionRepository? notificacionService,
  }) : _db =
           firestore ??
           (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null),
       _usuarioRepo = usuarioRepository ?? UsuarioRepository(),
       _tareaRepo = tareaRepository ?? TareaRepository(),
       _notificacionService = notificacionService ?? NotificacionRepository();

  final FirebaseFirestore? _db;
  final UsuarioRepository _usuarioRepo;
  final TareaRepository _tareaRepo;
  final NotificacionRepository _notificacionService;

  Stream<List<IncidenciaLogistica>> streamIncidencias() {
    final db = _db;
    if (db == null) return Stream.value(const []);

    return db.collection('incidenciasLogisticas').snapshots().map((snap) {
      final lista = snap.docs
          .map((d) => IncidenciaLogistica.fromMap(d.id, d.data()))
          .toList()
        ..sort((a, b) => b.creadaEn.compareTo(a.creadaEn));
      return lista;
    });
  }

  /// Registra la incidencia, detecta automáticamente los alumnos afectados,
  /// activa el Plan B en sus tareas coincidentes y notifica a sus tutores.
  Future<IncidenciaLogistica> registrarIncidencia({
    required Usuario solicitante,
    required String titulo,
    required String motivoExplicacion,
    String pictogramaMotivo = 'calma',
    String? pictogramaMotivoId,
    required AmbitoIncidencia ambito,
    String? claseId,
    String? claseNombre,
    required DateTime fecha,
    required DateTime horaInicio,
    required DateTime horaFinal,
    required PlanB planBRespaldo,
  }) async {
    _usuarioRepo.verificarAcceso(
      usuario: solicitante,
      permisoRequerido: PermisoUsuario.gestionarPlanesB,
      accion: 'registrar una incidencia logística',
    );

    final db = _db;
    if (db == null) {
      throw StateError('No hay conexión con la base de datos.');
    }

    // 1. Detectar automáticamente los alumnos activos afectados según el ámbito
    final todosUsuarios = await _usuarioRepo.listarUsuarios();
    final alumnosActivos = todosUsuarios
        .where(
          (u) => u.rol == RolUsuario.alumno && u.estado == EstadoCuenta.activa,
        )
        .toList();

    final alumnosAfectados = switch (ambito) {
      AmbitoIncidencia.global => alumnosActivos,
      AmbitoIncidencia.clase =>
        alumnosActivos.where((a) => a.claseId == claseId).toList(),
      AmbitoIncidencia.comedor =>
        alumnosActivos
            .where((a) => a.comedorId != null && a.comedorId!.isNotEmpty)
            .toList(),
    };

    final idsAlumnosAfectados = alumnosAfectados.map((a) => a.id).toSet();

    // 2. Localizar tareas activas de ese día en la franja horaria de la incidencia
    final tareasDia = await _tareaRepo.getTareasPorFecha(fecha);
    final ahora = DateTime.now();
    final docIncidencia = db.collection('incidenciasLogisticas').doc();

    final tareasAfectadasIds = <String>[];
    final alumnosConPlanBActivado = <String>{};
    final tutoresIds = <String>{};

    final batch = db.batch();
    var hayCambiosBatch = false;

    for (final tarea in tareasDia) {
      if (tarea.cerradaAutomaticamente(ahora)) continue;

      final solapaHorario =
          tarea.horaInicio.isBefore(horaFinal) &&
          tarea.horaFinal.isAfter(horaInicio);
      if (!solapaHorario) continue;

      final afectadosEnTarea = tarea.alumnoIds
          .where(
            (id) =>
                idsAlumnosAfectados.contains(id) &&
                !tarea.estaCompletadaPor(id),
          )
          .toList();

      if (afectadosEnTarea.isEmpty) continue;

      tareasAfectadasIds.add(tarea.id);
      if (tarea.creadaPor.isNotEmpty) {
        tutoresIds.add(tarea.creadaPor);
      }

      // Usa el Plan B preventivo de la tarea (HU 25) si existe; si no, el de la incidencia
      final planAAplicar = tarea.planB ?? planBRespaldo;

      final updates = <String, dynamic>{};
      for (final alumnoId in afectadosEnTarea) {
        alumnosConPlanBActivado.add(alumnoId);
        final propuesta = PropuestaPlanB(
          incidenciaId: docIncidencia.id,
          motivo: motivoExplicacion.trim(),
          pictogramaMotivo: pictogramaMotivo,
          planB: planAAplicar,
          estado: EstadoPropuestaPlanB.propuesto,
          fechaPropuesta: ahora,
        );
        updates['planesBPropuestos.$alumnoId'] = propuesta.toMap();
      }

      if (updates.isNotEmpty) {
        batch.update(db.collection('tareas').doc(tarea.id), updates);
        hayCambiosBatch = true;
      }
    }

    // 3. Identificar tutores y familiares de los alumnos afectados para notificarlos
    final idsFinalesAlumnos = alumnosConPlanBActivado.isNotEmpty
        ? alumnosConPlanBActivado
        : idsAlumnosAfectados;

    for (final u in todosUsuarios) {
      if (u.estado != EstadoCuenta.activa) continue;
      if (u.rol == RolUsuario.profesor) {
        tutoresIds.add(u.id);
      } else if (u.rol == RolUsuario.familiar &&
          u.alumnoIds.any(idsFinalesAlumnos.contains)) {
        tutoresIds.add(u.id);
      }
    }

    final incidencia = IncidenciaLogistica(
      id: docIncidencia.id,
      titulo: titulo.trim(),
      motivoExplicacion: motivoExplicacion.trim(),
      pictogramaMotivo: pictogramaMotivo,
      ambito: ambito,
      claseId: ambito == AmbitoIncidencia.clase ? claseId : null,
      claseNombre: ambito == AmbitoIncidencia.clase ? claseNombre : null,
      fecha: DateTime(fecha.year, fecha.month, fecha.day),
      horaInicio: horaInicio,
      horaFinal: horaFinal,
      planBRespaldo: planBRespaldo,
      creadaPor: solicitante.id,
      creadaEn: ahora,
      alumnosAfectadosIds: idsFinalesAlumnos.toList(),
      tareasAfectadasIds: tareasAfectadasIds,
      tutoresNotificadosCount: tutoresIds.length,
    );

    batch.set(docIncidencia, incidencia.toMap());
    if (hayCambiosBatch) {
      await batch.commit();
    } else {
      await docIncidencia.set(incidencia.toMap());
    }

    // 4. Notificación concisa solo con el motivo y el Plan B, y el pictograma del motivo
    if (tutoresIds.isNotEmpty || idsFinalesAlumnos.isNotEmpty) {
      await _notificacionService.guardarNotificacionEnBD(
        Notificacion(
          idNotificacion: '',
          idTarea: tareasAfectadasIds.isNotEmpty
              ? tareasAfectadasIds.first
              : '',
          idAlumnos: idsFinalesAlumnos.toList(),
          idFamiliares: tutoresIds.toList(),
          fecha: ahora,
          hora: ahora,
          titulo: titulo.trim(),
          mensaje:
              'Motivo: ${motivoExplicacion.trim()}\n'
              'Plan B: ${planBRespaldo.tituloVisible}',
          pictogramaId: pictogramaMotivoId,
          emisorId: solicitante.id,
          emisorNombre: solicitante.nombre,
          urgente: true,
        ),
      );
    }

    return incidencia;
  }
}