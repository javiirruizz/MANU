import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/asistencia.dart';
import '../models/tarea.dart';
import '../models/tipo_comida.dart';
import '../models/usuario.dart';
import 'usuario_repository.dart';

/// Alumnos que empiezan el día en una misma aula.
class GrupoAula {
  const GrupoAula({required this.aula, this.inicio, required this.alumnos});

  final String aula;
  final DateTime? inicio; // null = alumnos sin aula hoy
  final List<Usuario> alumnos;
}

/// Cada alumno va al aula de su primera tarea escolar del día. Se ignoran las
/// tareas sin aula y las de "Casa". Las aulas salen por hora de comienzo y los
/// alumnos sin tarea escolar van a un último grupo.
List<GrupoAula> agruparPorAula(List<Tarea> tareas, List<Usuario> alumnos) {
  bool escolar(Tarea t) {
    final a = t.aulaId.trim().toLowerCase();
    return a.isNotEmpty && a != 'casa';
  }

  final primera = <String, Tarea>{};
  for (final t in tareas.where(escolar)) {
    for (final id in t.alumnoIds) {
      final previa = primera[id];
      if (previa == null || t.horaInicio.isBefore(previa.horaInicio)) {
        primera[id] = t;
      }
    }
  }

  final miembros = <String, List<Usuario>>{};
  final inicios = <String, DateTime>{};
  final nombres = <String, String>{};
  final sinAula = <Usuario>[];

  for (final a in alumnos) {
    final t = primera[a.id];
    if (t == null) {
      sinAula.add(a);
      continue;
    }
    final k = t.aulaId.trim().toLowerCase();
    nombres.putIfAbsent(k, () => t.aulaId.trim());
    (miembros[k] ??= []).add(a);
    final ini = inicios[k];
    if (ini == null || t.horaInicio.isBefore(ini)) inicios[k] = t.horaInicio;
  }

  int porNombre(Usuario a, Usuario b) => a.nombre.compareTo(b.nombre);
  final grupos = [
    for (final k in miembros.keys)
      GrupoAula(
        aula: nombres[k]!,
        inicio: inicios[k],
        alumnos: miembros[k]!..sort(porNombre),
      ),
  ]..sort((a, b) => a.inicio!.compareTo(b.inicio!));

  if (sinAula.isNotEmpty) {
    grupos.add(
      GrupoAula(aula: 'Sin aula hoy', alumnos: sinAula..sort(porNombre)),
    );
  }
  return grupos;
}

class AsistenciaRepository {
  AsistenciaRepository({FirebaseFirestore? firestore})
    : _db =
          firestore ??
          (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  final FirebaseFirestore? _db;

  static bool puedeRegistrar(Usuario u) =>
      u.rol == RolUsuario.profesor ||
      u.esAdministrador ||
      (u.rol == RolUsuario.alumno && u.tienePermiso(PermisoUsuario.pasarLista));

  /// Registros del día en tiempo real, por id de alumno.
  Stream<Map<String, RegistroAsistencia>> streamDia(DateTime dia) {
    final db = _db;
    if (db == null) return Stream.value(const {});
    return db
        .collection('asistencia')
        .where('dia', isEqualTo: claveDia(dia))
        .snapshots()
        .map((snap) {
          final m = <String, RegistroAsistencia>{};
          for (final d in snap.docs) {
            final r = RegistroAsistencia.fromMap(d.data());
            m[r.alumnoId] = r;
          }
          return m;
        });
  }

  Stream<int> streamAusentes(DateTime dia) => streamDia(dia).map(
    (m) => m.values.where((r) => r.estado == EstadoAsistencia.ausente).length,
  );

  Future<void> marcar({
    required Usuario autor,
    required Usuario alumno,
    required EstadoAsistencia estado,
    String aula = '',
    DateTime? dia,
    TipoComida? tipoComida,
  }) async {
    if (!puedeRegistrar(autor)) {
      throw const AccesoDenegadoException(
        'No tienes permiso para registrar la asistencia.',
      );
    }
    final db = _db;
    if (db == null) return;
    final d = dia ?? DateTime.now();
    final clave = claveDia(d);
    await db
        .collection('asistencia')
        .doc(RegistroAsistencia.idDoc(clave, alumno.id))
        .set({
          'alumnoId': alumno.id,
          'alumnoNombre': alumno.nombre,
          'dia': clave,
          'fecha': Timestamp.fromDate(DateTime(d.year, d.month, d.day)),
          'estado': estado.name,
          'aula': aula,
          'registradoPor': autor.id,
          'registradoPorNombre': autor.nombre,
          'registradoEn': FieldValue.serverTimestamp(),
          // Si no se dice el menú, se queda el que ya tenía
          if (tipoComida != null) 'tipoComida': tipoComida.name,
        }, SetOptions(merge: true));

    // El menú elegido pasa a ser el de siempre: un alumno sin gluten lo
    // será todos los días y así no hay que elegirlo cada vez
    if (tipoComida != null) {
      await db.collection('menuHabitual').doc(alumno.id).set({
        'alumnoId': alumno.id,
        'tipoComida': tipoComida.name,
        'actualizadoPor': autor.id,
      });
    }
  }

  /// Menú de siempre de cada alumno (id de alumno → tipo), en tiempo real.
  Stream<Map<String, TipoComida>> streamMenusHabituales() {
    final db = _db;
    if (db == null) return Stream.value(const {});
    return db
        .collection('menuHabitual')
        .snapshots()
        .map(
          (snap) => {
            for (final d in snap.docs) d.id: TipoComida.desde(d['tipoComida']),
          },
        );
  }

  /// Aulas del día con sus alumnos, deducidas de las tareas.
  Future<List<GrupoAula>> gruposDelDia(DateTime dia) async {
    final db = _db;
    if (db == null) return const [];
    final alumnos = (await UsuarioRepository().getAlumnos())
        .where((a) => a.estado == EstadoCuenta.activa)
        .toList();
    final ini = DateTime(dia.year, dia.month, dia.day);
    final snap = await db
        .collection('tareas')
        .where('fecha', isGreaterThanOrEqualTo: Timestamp.fromDate(ini))
        .where(
          'fecha',
          isLessThan: Timestamp.fromDate(ini.add(const Duration(days: 1))),
        )
        .get();
    final tareas = snap.docs.map((d) => Tarea.fromMap(d.id, d.data())).toList();
    return agruparPorAula(tareas, alumnos);
  }
}
