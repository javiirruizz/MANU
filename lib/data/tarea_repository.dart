import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../models/paso.dart';
import '../models/plan_b.dart';
import '../models/tarea.dart';
import '../models/valoracion.dart';
import '../models/valoracion_plan_b.dart';

typedef ValoracionesDiaMap = Map<DateTime, ValoracionTarea>;

class TareaRepository {
  TareaRepository({FirebaseFirestore? firestore})
    : _firestore =
          firestore ??
          (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  final FirebaseFirestore? _firestore;

  Future<List<Tarea>> getTareasPorFecha(DateTime fecha) async {
    final db = _firestore;
    if (db == null) return const [];

    final inicioDia = DateTime(fecha.year, fecha.month, fecha.day, 0, 0, 0);
    final finDia = DateTime(fecha.year, fecha.month, fecha.day, 23, 59, 59);

    final snapshot = await db
        .collection('tareas')
        .where('fecha', isGreaterThanOrEqualTo: Timestamp.fromDate(inicioDia))
        .where('fecha', isLessThanOrEqualTo: Timestamp.fromDate(finDia))
        .get();

    return snapshot.docs
        .map((doc) => Tarea.fromMap(doc.id, doc.data()))
        .toList();
  }

  /// Obtiene las tareas cuya fecha cae en [desde, hasta) (días de calendario).
  Future<List<Tarea>> getTareasPorRango(
    DateTime desde,
    DateTime hasta,
  ) async {
    final db = _firestore;
    if (db == null) return const [];

    final inicio = DateTime(desde.year, desde.month, desde.day);
    final fin = DateTime(hasta.year, hasta.month, hasta.day);

    final snapshot = await db
        .collection('tareas')
        .where('fecha', isGreaterThanOrEqualTo: Timestamp.fromDate(inicio))
        .where('fecha', isLessThan: Timestamp.fromDate(fin))
        .get();

    return snapshot.docs
        .map((doc) => Tarea.fromMap(doc.id, doc.data()))
        .toList();
  }

  Future<Tarea?> obtenerTareaPorId(String tareaId) async {
    final db = _firestore;
    if (db == null || tareaId.isEmpty) return null;
    final doc = await db.collection('tareas').doc(tareaId).get();
    if (!doc.exists || doc.data() == null) return null;
    return Tarea.fromMap(doc.id, doc.data()!);
  }

  Future<String> guardarTarea(Tarea tarea) async {
    final db = _firestore;
    if (db == null) return tarea.id;

    if (tarea.id.isEmpty) {
      final docRef = await db.collection('tareas').add(tarea.toMap());
      return docRef.id;
    } else {
      await actualizarTarea(tarea);
      return tarea.id;
    }
  }

  Future<void> actualizarTarea(Tarea tarea) async {
    final db = _firestore;
    if (db == null) return;
    await db.collection('tareas').doc(tarea.id).update(tarea.toMap());
  }

  Future<void> eliminarTarea(String id) async {
    final db = _firestore;
    if (db == null) return;
    await db.collection('tareas').doc(id).delete();
  }

  Future<List<String>> guardarTareasBatch(List<Tarea> tareas) async {
    final db = _firestore;
    if (db == null) return const [];

    final ids = <String>[];
    final batch = db.batch();
    for (final tarea in tareas) {
      final docRef = db.collection('tareas').doc();
      ids.add(docRef.id);
      batch.set(docRef, tarea.toMap());
    }
    await batch.commit();
    return ids;
  }

  /// Borra las tareas creadas por [creador] y guarda [tareas] en su lugar.
  Future<void> reemplazarTareasDe(String creador, List<Tarea> tareas) async {
    final db = _firestore;
    if (db == null) {
      return;
    }
    final viejas = await db
        .collection('tareas')
        .where('creadaPor', isEqualTo: creador)
        .get();
    final batch = db.batch();
    for (final d in viejas.docs) {
      batch.delete(d.reference);
    }
    for (final t in tareas) {
      batch.set(db.collection('tareas').doc(), t.toMap());
    }
    await batch.commit();
  }

  Future<void> actualizarRecursosMultimedia(
    String tareaId, {
    String? videoUrl,
    String? audioUrl,
    String? enlaceWeb,
  }) async {
    final db = _firestore;
    if (db == null) return;

    Map<String, dynamic> dataToUpdate = {};

    if (videoUrl != null) dataToUpdate['videoUrl'] = videoUrl;
    if (audioUrl != null) dataToUpdate['audioUrl'] = audioUrl;
    if (enlaceWeb != null) dataToUpdate['enlaceWeb'] = enlaceWeb;

    if (dataToUpdate.isNotEmpty) {
      await db.collection('tareas').doc(tareaId).update(dataToUpdate);
    }
  }

  Future<void> actualizarPasos(String tareaId, List<Paso> pasos) async {
    final db = _firestore;
    if (db == null) return;

    final normalizados = [
      for (var i = 0; i < pasos.length; i++) pasos[i].copyWith(orden: i + 1),
    ];
    await db.collection('tareas').doc(tareaId).update({
      'pasos': normalizados.map((p) => p.toMap()).toList(),
    });
  }

  /// HU 27: el alumno acepta la propuesta de Plan B y sustituye la actividad.
  /// HU 25: el profesor activa a mano el Plan B de una tarea. A cada alumno
  /// asignado le llega la propuesta (la misma ventana que en la HU 27).
  Future<void> activarPlanB(
    Tarea tarea, {
    required String motivo,
    required String pictogramaMotivo,
  }) async {
    final db = _firestore;
    final plan = tarea.planB;
    if (db == null || plan == null || tarea.alumnoIds.isEmpty) return;
    final ahora = DateTime.now();
    final propuesta = PropuestaPlanB(
      // Una por activación, para que el aviso salga otra vez si se repite
      incidenciaId: 'manual_${ahora.millisecondsSinceEpoch}',
      motivo: motivo,
      pictogramaMotivo: pictogramaMotivo,
      planB: plan,
      fechaPropuesta: ahora,
    );
    await db.collection('tareas').doc(tarea.id).update({
      for (final id in tarea.alumnoIds)
        'planesBPropuestos.$id': propuesta.toMap(),
    });
  }

  /// HU 25: deshace la activación: todos vuelven a la tarea de siempre.
  Future<void> desactivarPlanB(String tareaId) async {
    final db = _firestore;
    if (db == null) return;
    await db.collection('tareas').doc(tareaId).update({
      'planesBPropuestos': FieldValue.delete(),
    });
  }

  /// HU 28: guarda la ficha de un tutor o familiar sobre el Plan B que se
  /// aplicó a un alumno. Solo escribe en la entrada de ese autor.
  Future<void> guardarValoracionPlanB({
    required String tareaId,
    required String alumnoId,
    required ValoracionPlanB valoracion,
  }) async {
    final db = _firestore;
    if (db == null) return;
    await db.collection('tareas').doc(tareaId).update({
      'valoracionesPlanB.${valoracion.autorId}.$alumnoId': valoracion.toMap(),
    });
  }

  Future<void> aceptarPlanB(String tareaId, String alumnoId) async {
    final db = _firestore;
    if (db == null) return;
    await db.collection('tareas').doc(tareaId).update({
      'planesBPropuestos.$alumnoId.estado': EstadoPropuestaPlanB.aceptado.name,
      'planesBPropuestos.$alumnoId.fechaAceptacion':
          FieldValue.serverTimestamp(),
    });
  }

  /// HU 42: registra la respuesta del familiar ("Permitido" o "Denegado")
  /// y añade al alumno a la actividad únicamente cuando queda autorizado.
  Future<void> responderAutorizacion({
    required String tareaId,
    required String alumnoId,
    required String familiarId,
    required EstadoAutorizacion decision,
  }) async {
    final db = _firestore;
    if (db == null || tareaId.isEmpty || alumnoId.isEmpty) return;

    await db.collection('tareas').doc(tareaId).update({
      'autorizaciones.$alumnoId': {
        'estado': decision.name,
        'familiarId': familiarId,
        'fechaRespuesta': FieldValue.serverTimestamp(),
      },
      'alumnoIds': decision == EstadoAutorizacion.permitido
          ? FieldValue.arrayUnion([alumnoId])
          : FieldValue.arrayRemove([alumnoId]),
    });
  }

  /// HU 38: añade al alumno invitado a la actividad de ocio para que se
  /// sincronice automáticamente en su agenda personal en tiempo real.
  Future<bool> aceptarInvitacionOcio({
    required String tareaId,
    required String alumnoId,
  }) async {
    final db = _firestore;
    if (db == null || tareaId.isEmpty || alumnoId.isEmpty) return false;
    final ref = db.collection('tareas').doc(tareaId);
    final doc = await ref.get();
    if (!doc.exists || doc.data() == null) return false;
    final data = doc.data()!;
    final alumnoIds = List<String>.from(data['alumnoIds'] ?? const []);
    if (alumnoIds.contains(alumnoId)) return true;
    await ref.update({
      'alumnoIds': FieldValue.arrayUnion([alumnoId]),
    });
    return true;
  }

  /// Tareas del alumno para un día, en tiempo real.
  /// Filtramos la fecha en cliente para no necesitar un índice compuesto.
  Stream<List<Tarea>> streamTareasAlumno(String alumnoId, DateTime fecha) {
    final db = _firestore;
    if (db == null) return Stream.value(const []);

    return db
        .collection('tareas')
        .where('alumnoIds', arrayContains: alumnoId)
        .snapshots()
        .map(
          (snap) =>
              snap.docs
                  .map((d) => Tarea.fromMap(d.id, d.data()))
                  .where(
                    (t) =>
                        t.puedeParticipar(alumnoId) &&
                        t.fecha.year == fecha.year &&
                        t.fecha.month == fecha.month &&
                        t.fecha.day == fecha.day,
                  )
                  .toList()
                ..sort((a, b) => a.horaInicio.compareTo(b.horaInicio)),
        );
  }

  Stream<List<Tarea>> streamTareasPorFecha(DateTime fecha) {
    final db = _firestore;
    if (db == null) return Stream.value(const []);

    final inicio = DateTime(fecha.year, fecha.month, fecha.day);
    final fin = inicio.add(const Duration(days: 1));
    return db
        .collection('tareas')
        .where('fecha', isGreaterThanOrEqualTo: Timestamp.fromDate(inicio))
        .where('fecha', isLessThan: Timestamp.fromDate(fin))
        .snapshots()
        .map((s) => s.docs.map((d) => Tarea.fromMap(d.id, d.data())).toList());
  }

  Future<void> marcarCompletada(String tareaId, String alumnoId) async {
    final db = _firestore;
    if (db == null) return;
    await db.collection('tareas').doc(tareaId).update({
      'completadaPor.$alumnoId': FieldValue.serverTimestamp(),
    });
  }

  Future<void> desmarcarCompletada(String tareaId, String alumnoId) async {
    final db = _firestore;
    if (db == null) return;
    await db.collection('tareas').doc(tareaId).update({
      'completadaPor.$alumnoId': FieldValue.delete(),
    });
  }

  /// Solo se escribe la entrada del alumno: no toca el avance de los demás.
  Future<void> marcarPaso(
    String tareaId,
    String alumnoId,
    String pasoId,
  ) async {
    final db = _firestore;
    if (db == null) return;
    await db.collection('tareas').doc(tareaId).update({
      'pasosHechos.$alumnoId': FieldValue.arrayUnion([pasoId]),
    });
  }

  Future<void> desmarcarPaso(
    String tareaId,
    String alumnoId,
    String pasoId,
  ) async {
    final db = _firestore;
    if (db == null) return;
    await db.collection('tareas').doc(tareaId).update({
      'pasosHechos.$alumnoId': FieldValue.arrayRemove([pasoId]),
    });
  }

  /// El tutor da la tarea por terminada para todos sus alumnos.
  Future<void> cerrarTarea(String tareaId, List<String> alumnoIds) async {
    final db = _firestore;
    if (db == null || alumnoIds.isEmpty) return;
    await db.collection('tareas').doc(tareaId).update({
      for (final id in alumnoIds)
        'completadaPor.$id': FieldValue.serverTimestamp(),
    });
  }

  /// Deshace el cierre manual.
  Future<void> reabrirTarea(String tareaId, List<String> alumnoIds) async {
    final db = _firestore;
    if (db == null || alumnoIds.isEmpty) return;
    await db.collection('tareas').doc(tareaId).update({
      for (final id in alumnoIds) 'completadaPor.$id': FieldValue.delete(),
    });
  }

  Stream<List<Tarea>> streamTareasAlumnoDesde(String alumnoId, DateTime desde) {
    final db = _firestore;
    if (db == null) return Stream.value(const []);

    final inicio = DateTime(desde.year, desde.month, desde.day);
    return db
        .collection('tareas')
        .where('alumnoIds', arrayContains: alumnoId)
        .snapshots()
        .map(
          (snap) =>
              snap.docs
                  .map((d) => Tarea.fromMap(d.id, d.data()))
                  .where(
                    (t) =>
                        t.puedeParticipar(alumnoId) &&
                        !t.fecha.isBefore(inicio),
                  )
                  .toList()
                ..sort((a, b) => a.horaInicio.compareTo(b.horaInicio)),
        );
  }

  /// HU 22: guarda la emoción y las estrellas del alumno en el registro de la
  /// tarea.
  Future<void> guardarValoracion({
    required String tareaId,
    required String alumnoId,
    required String emocionId,
    required int estrellas,
  }) async {
    final db = _firestore;
    if (db == null) return;

    await db.collection('tareas').doc(tareaId).update({
      'completadaPor.$alumnoId': FieldValue.serverTimestamp(),
      'valoraciones.$alumnoId': {
        'emocion': emocionId,
        'estrellas': estrellas,
        'fecha': FieldValue.serverTimestamp(),
      },
    });
  }

  /// HU 29: tareas de un alumno en la semana que empieza en [lunes]
  /// (lunes a domingo), en tiempo real y en orden cronológico.
  Stream<List<Tarea>> streamTareasAlumnoSemana(
    String alumnoId,
    DateTime lunes,
  ) {
    final db = _firestore;
    if (db == null) return Stream.value(const []);

    final inicio = DateTime(lunes.year, lunes.month, lunes.day);
    final fin = DateTime(inicio.year, inicio.month, inicio.day + 7);
    return db
        .collection('tareas')
        .where('alumnoIds', arrayContains: alumnoId)
        .snapshots()
        .map(
          (snap) =>
              snap.docs
                  .map((d) => Tarea.fromMap(d.id, d.data()))
                  .where(
                    (t) =>
                        t.puedeParticipar(alumnoId) &&
                        !t.fecha.isBefore(inicio) &&
                        t.fecha.isBefore(fin),
                  )
                  .toList()
                ..sort((a, b) => a.horaInicio.compareTo(b.horaInicio)),
        );
  }

  // ---- Valoración del día completo ----

  static String _idDia(String alumnoId, DateTime d) =>
      '${alumnoId}_${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> guardarValoracionDia({
    required String alumnoId,
    required DateTime dia,
    required String emocionId,
    required int estrellas,
  }) async {
    final db = _firestore;
    if (db == null) return;

    final d = DateTime(dia.year, dia.month, dia.day);
    await db.collection('valoracionesDia').doc(_idDia(alumnoId, d)).set({
      'alumnoId': alumnoId,
      'dia': Timestamp.fromDate(d),
      'emocion': emocionId,
      'estrellas': estrellas,
      'fecha': FieldValue.serverTimestamp(),
    });
  }

  Stream<ValoracionesDiaMap> streamValoracionesDiaSemana(
    String alumnoId,
    DateTime lunes,
  ) {
    final db = _firestore;
    if (db == null) return Stream.value(const {});

    final inicio = DateTime(lunes.year, lunes.month, lunes.day);
    final fin = DateTime(inicio.year, inicio.month, inicio.day + 7);
    return db
        .collection('valoracionesDia')
        .where('alumnoId', isEqualTo: alumnoId)
        .snapshots()
        .map((snap) {
          final res = <DateTime, ValoracionTarea>{};
          for (final doc in snap.docs) {
            final m = doc.data();
            final ts = m['dia'];
            if (ts is! Timestamp) continue;
            final d = ts.toDate();
            final dia = DateTime(d.year, d.month, d.day);
            if (dia.isBefore(inicio) || !dia.isBefore(fin)) continue;
            final f = m['fecha'];
            res[dia] = ValoracionTarea(
              emocionId: (m['emocion'] ?? '').toString(),
              estrellas: (m['estrellas'] as num?)?.toInt() ?? 0,
              fecha: f is Timestamp ? f.toDate() : DateTime.now(),
            );
          }
          return res;
        });
  }
}
