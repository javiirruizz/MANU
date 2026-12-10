import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/cambio_consentimiento.dart';
import '../models/consentimientos_alumno.dart';
import '../models/tipo_consentimiento.dart';
import '../models/usuario.dart';
import 'usuario_repository.dart';

/// HU 44 y 46: consentimientos de privacidad de los alumnos. La familia los
/// da o los quita (HU 44) y la administración los supervisa y los revoca
/// (HU 46). Cada cambio queda en el historial.
class ConsentimientoRepository {
  ConsentimientoRepository({FirebaseFirestore? firestore, UsuarioRepository? usuarios})
    : _db = firestore ?? (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null),
      _usuarios = usuarios ?? UsuarioRepository(firestore: firestore);

  static const _coleccion = 'consentimientos';
  static const _coleccionHistorial = 'historialConsentimientos';
  static const limiteHistorial = 50;

  final FirebaseFirestore? _db;
  final UsuarioRepository _usuarios;

  // Sin Firebase (pruebas) se guarda en memoria
  final Map<String, ConsentimientosAlumno> _locales = {};
  final List<CambioConsentimiento> _historialLocal = [];
  final StreamController<void> _cambiosLocales = StreamController<void>.broadcast();

  /// Consentimientos de todos los alumnos que tienen documento, por id.
  Stream<Map<String, ConsentimientosAlumno>> streamTodos() {
    final db = _db;
    if (db == null) {
      return _streamLocal(() => Map.of(_locales));
    }
    return db.collection(_coleccion).snapshots().map((s) => {for (final d in s.docs) d.id: ConsentimientosAlumno.fromMap(d.id, d.data())});
  }

  /// Consentimientos de un alumno (sin documento, ninguno concedido).
  Stream<ConsentimientosAlumno> streamDe(String alumnoId) {
    final db = _db;
    if (db == null) {
      return _streamLocal(() => _locales[alumnoId] ?? ConsentimientosAlumno(alumnoId: alumnoId));
    }
    return db.collection(_coleccion).doc(alumnoId).snapshots().map((d) => ConsentimientosAlumno.fromMap(alumnoId, d.data() ?? const {}));
  }

  Stream<List<CambioConsentimiento>> streamHistorial() {
    final db = _db;
    if (db == null) {
      return _streamLocal(() => _historialLocal.reversed.take(limiteHistorial).toList());
    }
    return db.collection(_coleccionHistorial).orderBy('fecha', descending: true).limit(limiteHistorial).snapshots().map((s) => s.docs.map((d) => CambioConsentimiento.fromMap(d.data())).toList());
  }

  Future<ConsentimientosAlumno> obtener(String alumnoId) async {
    final db = _db;
    if (db == null) {
      return _locales[alumnoId] ?? ConsentimientosAlumno(alumnoId: alumnoId);
    }
    final doc = await db.collection(_coleccion).doc(alumnoId).get();
    return ConsentimientosAlumno.fromMap(alumnoId, doc.data() ?? const {});
  }

  /// HU 44: la familia da o quita un consentimiento de su hijo o hija.
  Future<void> cambiarPorFamilia({required Usuario familiar, required String alumnoId, required TipoConsentimiento tipo, required bool conceder}) async {
    if (familiar.rol != RolUsuario.familiar || !familiar.alumnoIds.contains(alumnoId)) {
      throw const AccesoDenegadoException('Acceso denegado: solo la familia vinculada puede cambiar los consentimientos de este alumno.');
    }
    await _guardar(solicitante: familiar, alumnoIds: [alumnoId], tipo: tipo, conceder: conceder);
  }

  /// HU 46: la administración revoca un permiso a uno o varios alumnos a la
  /// vez. No puede concederlo: el consentimiento solo lo da la familia.
  Future<void> revocar({required Usuario solicitante, required List<String> alumnoIds, required TipoConsentimiento tipo}) async {
    if (!solicitante.esAdministrador) {
      throw const AccesoDenegadoException('Acceso denegado: solo la administración puede revocar consentimientos.');
    }
    if (alumnoIds.isEmpty) {
      throw ArgumentError('Elige al menos un alumno.');
    }
    await _guardar(solicitante: solicitante, alumnoIds: alumnoIds, tipo: tipo, conceder: false);
  }

  Future<void> _guardar({required Usuario solicitante, required List<String> alumnoIds, required TipoConsentimiento tipo, required bool conceder}) async {
    final ahora = DateTime.now();
    final cambios = [
      for (final id in alumnoIds) CambioConsentimiento(alumnoId: id, tipo: tipo, concedido: conceder, porId: solicitante.id, porNombre: solicitante.nombre, fecha: ahora),
    ];

    final db = _db;
    if (db == null) {
      _guardarLocal(cambios);
    } else {
      // Todos los alumnos y su historial en una sola escritura
      final lote = db.batch();
      for (final cambio in cambios) {
        lote.set(db.collection(_coleccion).doc(cambio.alumnoId), {
          'alumnoId': cambio.alumnoId,
          'permisos': {tipo.name: conceder},
          'actualizadoPor': solicitante.id,
          'actualizadoEn': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        lote.set(db.collection(_coleccionHistorial).doc(), cambio.toMap());
      }
      await lote.commit();
    }

    // Sin permiso de red social, fuera de Mi tiempo libre al momento
    if (tipo == TipoConsentimiento.redSocial && !conceder) {
      for (final id in alumnoIds) {
        await _usuarios.bloquearTiempoLibrePorConsentimiento(id, solicitante.id);
      }
    }
  }

  void _guardarLocal(List<CambioConsentimiento> cambios) {
    for (final cambio in cambios) {
      final actual = _locales[cambio.alumnoId] ?? ConsentimientosAlumno(alumnoId: cambio.alumnoId);
      _locales[cambio.alumnoId] = actual.cambiar(cambio.tipo, cambio.concedido, porId: cambio.porId, fecha: cambio.fecha);
      _historialLocal.add(cambio);
    }
    _cambiosLocales.add(null);
  }

  Stream<T> _streamLocal<T>(T Function() leer) async* {
    yield leer();
    yield* _cambiosLocales.stream.map((_) => leer());
  }
}
