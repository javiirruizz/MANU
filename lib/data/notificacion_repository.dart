import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/notificacion.dart';
import '../models/usuario.dart';
import 'tarea_repository.dart';

class NotificacionService {
  NotificacionService({FirebaseFirestore? firestore})
    : _db =
          firestore ??
          (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  final FirebaseFirestore? _db;

  /// Guarda y envía una notificación en Firestore.
  Future<void> guardarNotificacionEnBD(Notificacion notificacion) async {
    final db = _db;
    if (db == null) return;

    final col = db.collection('notificaciones');
    final docRef = notificacion.idNotificacion.isNotEmpty
        ? col.doc(notificacion.idNotificacion)
        : col.doc();

    notificacion.idNotificacion = docRef.id;
    await docRef.set(notificacion.toJson());
  }

  /// Escucha en tiempo real todas las notificaciones dirigidas a [idAlumno].
  Stream<List<Notificacion>> watchNotificacionesAlumno(String idAlumno) {
    final db = _db;
    if (db == null) return Stream.value(const []);

    return db
        .collection('notificaciones')
        .where('idAlumnos', arrayContains: idAlumno)
        .snapshots()
        .map((snap) {
          final lista = snap.docs
              .map(
                (d) => Notificacion.fromMap(
                  d.id,
                  Map<String, dynamic>.from(d.data()),
                ),
              )
              .toList()
            ..sort((a, b) => b.fecha.compareTo(a.fecha));
          return lista;
        });
  }

  /// Escucha en tiempo real todas las notificaciones dirigidas a [idFamiliar].
  Stream<List<Notificacion>> watchNotificacionesFamiliar(String idFamiliar) {
    final db = _db;
    if (db == null) return Stream.value(const []);

    return db
        .collection('notificaciones')
        .where('idFamiliares', arrayContains: idFamiliar)
        .snapshots()
        .map((snap) {
          final lista = snap.docs
              .map(
                (d) => Notificacion.fromMap(
                  d.id,
                  Map<String, dynamic>.from(d.data()),
                ),
              )
              .toList()
            ..sort((a, b) => b.fecha.compareTo(a.fecha));
          return lista;
        });
  }

  /// Marca una notificación como leída/vista por [usuarioId] (alumno o familiar).
  Future<void> marcarComoLeida(String idNotificacion, String usuarioId) async {
    final db = _db;
    if (db == null || idNotificacion.isEmpty || usuarioId.isEmpty) return;
    await db.collection('notificaciones').doc(idNotificacion).update({
      'leidaPor': FieldValue.arrayUnion([usuarioId]),
    });
  }

  /// HU 42: registra la decisión familiar ("permitido" o "denegado") en la
  /// notificación de solicitud de autorización y la marca como leída.
  Future<void> actualizarEstadoAutorizacion({
    required String idNotificacion,
    required String familiarId,
    required String estadoAutorizacion,
  }) async {
    final db = _db;
    if (db == null || idNotificacion.isEmpty || familiarId.isEmpty) return;
    await db.collection('notificaciones').doc(idNotificacion).update({
      'estadoAutorizacion': estadoAutorizacion,
      'autorizadoPorId': familiarId,
      'fechaAutorizacion': FieldValue.serverTimestamp(),
      'leidaPor': FieldValue.arrayUnion([familiarId]),
    });
  }

  /// HU 38: registra la respuesta del alumno receptor ('aceptada' o 'rechazada')
  /// sobre una invitación a una actividad de ocio y la marca como leída.
  Future<void> actualizarEstadoInvitacion({
    required String idNotificacion,
    required String alumnoId,
    required String estadoInvitacion,
  }) async {
    final db = _db;
    if (db == null || idNotificacion.isEmpty || alumnoId.isEmpty) return;
    await db.collection('notificaciones').doc(idNotificacion).update({
      'estadoInvitacion': estadoInvitacion,
      'leidaPor': FieldValue.arrayUnion([alumnoId]),
    });
  }

  /// HU 38: procesa la respuesta del alumno receptor a una invitación de ocio.
  /// - Si acepta: sincroniza la actividad en la agenda personal del receptor,
  ///   marca la invitación como aceptada y avisa al emisor.
  /// - Si rechaza: marca la invitación como rechazada y envía al emisor un
  ///   aviso respetuoso de la declinación.
  /// Devuelve `null` si todo fue bien o un mensaje de error amigable.
  Future<String?> responderInvitacionOcio({
    required Notificacion invitacion,
    required Usuario receptor,
    required bool aceptar,
    required TareaRepository tareaRepository,
  }) async {
    if (!invitacion.esInvitacionOcio) {
      return 'Este aviso no es una invitación.';
    }
    if (!invitacion.estaPendienteInvitacion) {
      return 'Esta invitación ya ha sido respondida.';
    }

    final nombrePlan = invitacion.titulo
        .replaceFirst(RegExp(r'^Invitación a\s+'), '')
        .trim();
    final planTexto = nombrePlan.isNotEmpty ? nombrePlan : 'tu plan';
    final ahora = DateTime.now();
    final tieneEmisorValido =
        invitacion.emisorId != null &&
        invitacion.emisorId!.isNotEmpty &&
        invitacion.emisorId != receptor.id;

    try {
      if (aceptar) {
        if (invitacion.idTarea.isEmpty) {
          return 'No se encontró la actividad de esta invitación.';
        }
        final sincronizada = await tareaRepository.aceptarInvitacionOcio(
          tareaId: invitacion.idTarea,
          alumnoId: receptor.id,
        );
        if (!sincronizada) {
          return 'Esta actividad ya no está disponible.';
        }

        await actualizarEstadoInvitacion(
          idNotificacion: invitacion.idNotificacion,
          alumnoId: receptor.id,
          estadoInvitacion: Notificacion.estadoInvitacionAceptada,
        );

        if (tieneEmisorValido) {
          await guardarNotificacionEnBD(
            Notificacion(
              idNotificacion: '',
              idTarea: invitacion.idTarea,
              idAlumnos: [invitacion.emisorId!],
              idFamiliares: const [],
              fecha: ahora,
              hora: ahora,
              titulo: 'Respuesta a $planTexto',
              mensaje:
                  '¡${receptor.nombre} ha aceptado tu invitación a «$planTexto»! Ya está en su agenda.',
              pictogramaId: invitacion.pictogramaId,
              pictogramaUrl: invitacion.pictogramaUrl,
              emisorId: receptor.id,
              emisorNombre: receptor.nombre,
              urgente: false,
              tipo: Notificacion.tipoRespuestaInvitacionOcio,
              estadoInvitacion: Notificacion.estadoInvitacionAceptada,
            ),
          );
        }
        return null;
      }

      await actualizarEstadoInvitacion(
        idNotificacion: invitacion.idNotificacion,
        alumnoId: receptor.id,
        estadoInvitacion: Notificacion.estadoInvitacionRechazada,
      );

      if (tieneEmisorValido) {
        await guardarNotificacionEnBD(
          Notificacion(
            idNotificacion: '',
            idTarea: invitacion.idTarea,
            idAlumnos: [invitacion.emisorId!],
            idFamiliares: const [],
            fecha: ahora,
            hora: ahora,
            titulo: 'Respuesta a $planTexto',
            mensaje:
                '${receptor.nombre} te agradece la invitación a «$planTexto», pero esta vez no podrá asistir. ¡Otro día podréis quedar!',
            pictogramaId: invitacion.pictogramaId,
            pictogramaUrl: invitacion.pictogramaUrl,
            emisorId: receptor.id,
            emisorNombre: receptor.nombre,
            urgente: false,
            tipo: Notificacion.tipoRespuestaInvitacionOcio,
            estadoInvitacion: Notificacion.estadoInvitacionRechazada,
          ),
        );
      }
      return null;
    } catch (_) {
      return 'No se pudo guardar tu respuesta. Inténtalo otra vez.';
    }
  }

  /// Descarga puntual de las notificaciones de un alumno.
  Future<List<Notificacion>> cargarNotificacionesAlumno(String idAlumno) async {
    final db = _db;
    if (db == null) return const [];

    final snap = await db
        .collection('notificaciones')
        .where('idAlumnos', arrayContains: idAlumno)
        .get();
    final lista = snap.docs
        .map(
          (d) => Notificacion.fromMap(
            d.id,
            Map<String, dynamic>.from(d.data()),
          ),
        )
        .toList()
      ..sort((a, b) => b.fecha.compareTo(a.fecha));
    return lista;
  }

  /// Descarga puntual de las notificaciones de un familiar.
  Future<List<Notificacion>> cargarNotificacionesFamiliar(
    String idFamiliar,
  ) async {
    final db = _db;
    if (db == null) return const [];

    final snap = await db
        .collection('notificaciones')
        .where('idFamiliares', arrayContains: idFamiliar)
        .get();
    final lista = snap.docs
        .map(
          (d) => Notificacion.fromMap(
            d.id,
            Map<String, dynamic>.from(d.data()),
          ),
        )
        .toList()
      ..sort((a, b) => b.fecha.compareTo(a.fecha));
    return lista;
  }
}