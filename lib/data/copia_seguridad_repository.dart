import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../models/politica_copias.dart';
import '../models/registro_copia.dart';
import '../models/tipo_copia.dart';
import '../models/usuario.dart';
import 'codificador_copia.dart';
import 'usuario_repository.dart';

/// HU 47: copias de seguridad de la base de datos hechas desde la app. Se
/// guardan troceadas en Firestore (colección copiasSeguridad, con su
/// registro) y se pueden descargar como JSON. Solo para la administración.
class CopiaSeguridadRepository {
  CopiaSeguridadRepository({
    FirebaseFirestore? firestore,
    Map<String, Map<String, Map<String, dynamic>>>? datosLocales,
    DateTime Function()? reloj,
  }) : _db =
           firestore ??
           (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null),
       _datosLocales = {
         for (final c in (datosLocales ?? const {}).entries)
           c.key: {...c.value},
       },
       _reloj = reloj ?? DateTime.now;

  /// Colecciones que se copian: solo los datos importantes del centro. Los chats
  /// privados no se copian, y las propias copias tampoco.
  static const colecciones = [
    'usuarios',
    'nombresUsuario',
    'perfilesLogin',
    'clases',
    'comedores',
    'menus',
    'tareas',
    'asistencia',
    'menuHabitual',
    'aulas',
    'contingencias',
    'incidenciasLogisticas',
    'valoracionesDia',
    'pictogramas',
    'notificaciones',
    'consentimientos',
    'historialConsentimientos',
    'configuracion',
  ];

  static const _coleccionCopias = 'copiasSeguridad';
  static const _subcoleccionPartes = 'partes';
  static const _coleccionConfig = 'configuracion';
  static const _docConfig = 'copiasSeguridad';
  static const _registrosRecientes = 30;
  static const _escriturasPorLote = 400;

  final FirebaseFirestore? _db;
  final DateTime Function() _reloj;

  // Sin Firebase (pruebas) todo se guarda en memoria
  final Map<String, Map<String, Map<String, dynamic>>> _datosLocales;
  final List<RegistroCopia> _registrosLocales = [];
  final Map<String, List<String>> _partesLocales = {};
  bool _automaticaLocal = true;
  final StreamController<void> _cambiosLocales =
      StreamController<void>.broadcast();

  // ---- Consultas ----

  /// Registro de copias, de la más nueva a la más antigua.
  Stream<List<RegistroCopia>> streamRegistros() {
    final db = _db;
    if (db == null) {
      return _streamLocal(_registrosOrdenadosLocales);
    }
    return db
        .collection(_coleccionCopias)
        .orderBy('fecha', descending: true)
        .limit(_registrosRecientes)
        .snapshots()
        .map(
          (s) =>
              s.docs.map((d) => RegistroCopia.fromMap(d.id, d.data())).toList(),
        );
  }

  /// La copia automática está activada salvo que la administración la quite.
  Stream<bool> streamAutomaticaActivada() {
    final db = _db;
    if (db == null) {
      return _streamLocal(() => _automaticaLocal);
    }
    return db
        .collection(_coleccionConfig)
        .doc(_docConfig)
        .snapshots()
        .map((d) => d.data()?['automatica'] != false);
  }

  Future<void> activarAutomatica({
    required Usuario solicitante,
    required bool activar,
  }) async {
    _exigirAdministrador(solicitante);
    final db = _db;
    if (db == null) {
      _automaticaLocal = activar;
      _cambiosLocales.add(null);
      return;
    }
    await db.collection(_coleccionConfig).doc(_docConfig).set({
      'automatica': activar,
    }, SetOptions(merge: true));
  }

  // ---- Hacer copias ----

  /// Hace la copia, la vuelve a leer para comprobar que no se ha corrompido
  /// y la apunta en el registro. Si algo falla, el fallo también se apunta.
  Future<RegistroCopia> hacerCopia({
    required Usuario solicitante,
    required TipoCopia tipo,
  }) async {
    _exigirAdministrador(solicitante);
    final fecha = _reloj();

    try {
      final json = CodificadorCopia.aJson(await _leerTodo(), fecha);
      final huella = CodificadorCopia.huella(json);
      final documentos = CodificadorCopia.contarDocumentos(json);
      final partes = CodificadorCopia.trocear(json);

      final id = await _guardarPartes(partes);
      final releida = (await _leerPartes(id)).join();
      if (CodificadorCopia.huella(releida) != huella) {
        throw StateError('La copia guardada no coincide con la original.');
      }

      final registro = RegistroCopia(
        id: id,
        fecha: fecha,
        tipo: tipo,
        correcta: true,
        documentos: documentos,
        bytes: utf8.encode(json).length,
        checksum: huella,
        partes: partes.length,
        porId: solicitante.id,
      );
      await _guardarRegistro(registro);
      return registro;
    } catch (e) {
      debugPrint('Error haciendo la copia de seguridad: $e');
      final fallida = RegistroCopia(
        id: _nuevoId(),
        fecha: fecha,
        tipo: tipo,
        correcta: false,
        error: e.toString(),
        porId: solicitante.id,
      );
      await _guardarRegistro(fallida);
      return fallida;
    }
  }

  /// Al entrar un administrador: borra las copias de más de un año y, si
  /// hace 15 días o más de la última buena, hace una automática.
  Future<RegistroCopia?> comprobarCopiaAutomatica(Usuario solicitante) async {
    if (!solicitante.esAdministrador) {
      return null;
    }
    await purgarCaducadas(solicitante);

    final activada = await streamAutomaticaActivada().first;
    final ultima = await _ultimaCorrecta();
    if (!PoliticaCopias.tocaCopiaAutomatica(
      activada: activada,
      ultimaCorrecta: ultima?.fecha,
      ahora: _reloj(),
    )) {
      return null;
    }
    return hacerCopia(solicitante: solicitante, tipo: TipoCopia.automatica);
  }

  /// Borra las copias (y su registro) con más de un año. Devuelve cuántas.
  Future<int> purgarCaducadas(Usuario solicitante) async {
    _exigirAdministrador(solicitante);
    final ahora = _reloj();
    final db = _db;
    if (db == null) {
      final caducadas = _registrosLocales
          .where((r) => PoliticaCopias.estaCaducada(r.fecha, ahora))
          .toList();
      for (final r in caducadas) {
        _registrosLocales.remove(r);
        _partesLocales.remove(r.id);
      }
      _cambiosLocales.add(null);
      return caducadas.length;
    }

    final limite = Timestamp.fromDate(PoliticaCopias.fechaLimite(ahora));
    final caducadas = await db
        .collection(_coleccionCopias)
        .where('fecha', isLessThan: limite)
        .get();
    for (final copia in caducadas.docs) {
      final partes = await copia.reference
          .collection(_subcoleccionPartes)
          .get();
      await _borrarEnLotes([
        ...partes.docs.map((p) => p.reference),
        copia.reference,
      ]);
    }
    return caducadas.docs.length;
  }

  // ---- Restaurar ----

  /// La copia buena más reciente (la que usa "Restaurar la última copia").
  Future<RegistroCopia?> ultimaCopiaCorrecta(Usuario solicitante) async {
    _exigirAdministrador(solicitante);
    return _ultimaCorrecta();
  }

  /// Vuelve a dejar los datos como estaban en la última copia buena.
  Future<int> restaurarUltima(Usuario solicitante) async {
    final ultima = await ultimaCopiaCorrecta(solicitante);
    if (ultima == null) {
      throw StateError('Todavía no hay ninguna copia correcta para restaurar.');
    }
    final contenido = await leerContenido(
      solicitante: solicitante,
      registro: ultima,
    );
    return restaurar(solicitante: solicitante, contenido: contenido);
  }

  /// Restaura una copia (el JSON descargado o el de una copia guardada).
  /// Antes hace una copia del estado actual, por si hay que deshacerlo, y
  /// si esa copia falla no toca nada. Los documentos de la copia sustituyen
  /// a los actuales; los que se crearon después de la copia se quedan.
  /// Devuelve cuántos documentos se han restaurado.
  Future<int> restaurar({
    required Usuario solicitante,
    required String contenido,
  }) async {
    _exigirAdministrador(solicitante);
    final db = _db;
    final copia = CodificadorCopia.desdeJson(contenido, referencia: db?.doc);

    // Solo las colecciones que la app copia (las copias antiguas podían tener chats)
    final aRestaurar = {
      for (final c in copia.colecciones.entries)
        if (colecciones.contains(c.key)) c.key: c.value,
    };
    if (aRestaurar.isEmpty) {
      throw const FormatException('La copia no tiene datos que restaurar.');
    }

    final previa = await hacerCopia(
      solicitante: solicitante,
      tipo: TipoCopia.previaRestauracion,
    );
    if (!previa.correcta) {
      throw StateError(
        'No se ha restaurado nada: falló la copia de lo que hay ahora (${previa.error}).',
      );
    }

    if (db == null) {
      aRestaurar.forEach(
        (nombre, docs) =>
            _datosLocales.putIfAbsent(nombre, () => {}).addAll(docs),
      );
    } else {
      final escrituras = [
        for (final c in aRestaurar.entries)
          for (final d in c.value.entries)
            (ref: db.collection(c.key).doc(d.key), datos: d.value),
      ];
      for (
        var inicio = 0;
        inicio < escrituras.length;
        inicio += _escriturasPorLote
      ) {
        final lote = db.batch();
        for (final e in escrituras.skip(inicio).take(_escriturasPorLote)) {
          lote.set(e.ref, e.datos);
        }
        await lote.commit();
      }
    }
    return aRestaurar.values.fold<int>(0, (total, docs) => total + docs.length);
  }

  // ---- Descargar ----

  /// Contenido JSON de una copia. Comprueba la huella antes de devolverlo.
  Future<String> leerContenido({
    required Usuario solicitante,
    required RegistroCopia registro,
  }) async {
    _exigirAdministrador(solicitante);
    if (!registro.correcta) {
      throw StateError('Esta copia falló y no tiene contenido.');
    }
    final json = (await _leerPartes(registro.id)).join();
    if (CodificadorCopia.huella(json) != registro.checksum) {
      throw StateError(
        'La copia está dañada: su huella no coincide con la del registro.',
      );
    }
    return json;
  }

  // ---- Detalles ----

  void _exigirAdministrador(Usuario solicitante) {
    if (!solicitante.esAdministrador) {
      throw const AccesoDenegadoException(
        'Acceso denegado: solo la administración gestiona las copias de seguridad.',
      );
    }
  }

  Future<RegistroCopia?> _ultimaCorrecta() async {
    final registros = await streamRegistros().first;
    return registros.where((r) => r.correcta).firstOrNull;
  }

  Future<Map<String, Map<String, Map<String, dynamic>>>> _leerTodo() async {
    final db = _db;
    if (db == null) {
      return _datosLocales;
    }

    final datos = <String, Map<String, Map<String, dynamic>>>{};
    for (final nombre in colecciones) {
      final snap = await db.collection(nombre).get();
      datos[nombre] = {for (final d in snap.docs) d.id: d.data()};
    }
    return datos;
  }

  Future<String> _guardarPartes(List<String> partes) async {
    final db = _db;
    if (db == null) {
      final id = _nuevoId();
      _partesLocales[id] = List.of(partes);
      return id;
    }

    final copia = db.collection(_coleccionCopias).doc();
    for (var inicio = 0; inicio < partes.length; inicio += _escriturasPorLote) {
      final lote = db.batch();
      final fin = (inicio + _escriturasPorLote).clamp(0, partes.length);
      for (var i = inicio; i < fin; i++) {
        lote.set(
          copia
              .collection(_subcoleccionPartes)
              .doc(i.toString().padLeft(4, '0')),
          {'orden': i, 'contenido': partes[i]},
        );
      }
      await lote.commit();
    }
    return copia.id;
  }

  Future<List<String>> _leerPartes(String id) async {
    final db = _db;
    if (db == null) {
      return _partesLocales[id] ?? const [];
    }
    final snap = await db
        .collection(_coleccionCopias)
        .doc(id)
        .collection(_subcoleccionPartes)
        .orderBy('orden')
        .get();
    return snap.docs
        .map((d) => d.data()['contenido']?.toString() ?? '')
        .toList();
  }

  Future<void> _guardarRegistro(RegistroCopia registro) async {
    final db = _db;
    if (db == null) {
      _registrosLocales.add(registro);
      _cambiosLocales.add(null);
      return;
    }
    await db
        .collection(_coleccionCopias)
        .doc(registro.id)
        .set(registro.toMap());
  }

  Future<void> _borrarEnLotes(List<DocumentReference> referencias) async {
    final db = _db!;
    for (
      var inicio = 0;
      inicio < referencias.length;
      inicio += _escriturasPorLote
    ) {
      final lote = db.batch();
      for (final ref in referencias.skip(inicio).take(_escriturasPorLote)) {
        lote.delete(ref);
      }
      await lote.commit();
    }
  }

  String _nuevoId() {
    final db = _db;
    if (db != null) {
      return db.collection(_coleccionCopias).doc().id;
    }
    return 'copia_${_registrosLocales.length + _partesLocales.length + 1}';
  }

  List<RegistroCopia> _registrosOrdenadosLocales() {
    return [..._registrosLocales]..sort((a, b) => b.fecha.compareTo(a.fecha));
  }

  Stream<T> _streamLocal<T>(T Function() leer) async* {
    yield leer();
    yield* _cambiosLocales.stream.map((_) => leer());
  }
}
