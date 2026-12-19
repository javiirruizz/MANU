import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../models/foto_galeria.dart';
import '../models/notificacion.dart';
import '../models/solicitud_amistad.dart';
import '../models/usuario.dart';
import 'amistad_repository.dart';
import 'consentimiento_repository.dart';
import 'notificacion_repository.dart';

/// Error con un mensaje que se le puede enseñar tal cual al alumno.
class GaleriaException implements Exception {
  const GaleriaException(this.mensaje);

  final String mensaje;

  @override
  String toString() => mensaje;
}

/// Qué ha pasado al guardar una foto: la foto y los amigos a los que no se ha
/// podido etiquetar porque no tienen permiso (HU 44).
class ResultadoSubida {
  const ResultadoSubida({required this.foto, this.sinPermiso = const []});

  final FotoGaleria foto;
  final List<String> sinPermiso;
}

/// HU 41: galería personal y compartida.
///
/// - Solo la usan los alumnos con acceso a "Mi tiempo libre" (HU 45) y, si son
///   alumnos, con el permiso `subirImagenes` dado por la familia (HU 44).
/// - Una foto sin etiquetas es privada; con etiquetas la ven también los
///   etiquetados (solo amigos, con acceso y con el permiso `etiquetado`).
///
/// Sin Firestore (pruebas) todo se guarda en memoria.
class GaleriaRepository {
  GaleriaRepository({
    FirebaseFirestore? firestore,
    ConsentimientoRepository? consentimientos,
    AmistadRepository? amistades,
    NotificacionRepository? notificaciones,
    DateTime Function()? ahora,
  }) : _db =
           firestore ??
           (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null),
       _consentimientos =
           consentimientos ?? ConsentimientoRepository(firestore: firestore),
       _amistades = amistades ?? AmistadRepository(firestore: firestore),
       _notificaciones =
           notificaciones ?? NotificacionRepository(firestore: firestore),
       _ahora = ahora ?? DateTime.now;

  static const _coleccion = 'fotosGaleria';

  /// Tamaño máximo de una foto y máximo de etiquetas por foto.
  static const maxBytes = 8 * 1024 * 1024;
  static const maxEtiquetas = 10;
  static const extensionesAdmitidas = ['jpg', 'jpeg', 'png', 'webp'];

  final FirebaseFirestore? _db;
  final ConsentimientoRepository _consentimientos;
  final AmistadRepository _amistades;
  final NotificacionRepository _notificaciones;
  final DateTime Function() _ahora;

  // Memoria local cuando no hay Firestore
  final Map<String, FotoGaleria> _locales = {};
  final StreamController<void> _cambios = StreamController<void>.broadcast();
  int _contador = 0;

  // ------------------------------------------------------- validación

  /// Comprueba que [bytes] es de verdad una foto JPG, PNG o WebP y que no pesa
  /// demasiado. Se mira el contenido, no solo el nombre: un .exe renombrado a
  /// .jpg se rechaza. Lanza [GaleriaException] si no vale.
  static void validarArchivo({required String nombre, required Uint8List bytes}) {
    if (bytes.isEmpty) {
      throw const GaleriaException('El archivo está vacío.');
    }
    if (bytes.length > maxBytes) {
      throw GaleriaException(
        'La foto pesa demasiado (máximo ${maxBytes ~/ (1024 * 1024)} MB).',
      );
    }
    final punto = nombre.lastIndexOf('.');
    final extension = punto < 0 ? '' : nombre.substring(punto + 1).toLowerCase();
    if (extension.isNotEmpty && !extensionesAdmitidas.contains(extension)) {
      throw const GaleriaException(
        'Solo se pueden subir fotos JPG, PNG o WebP.',
      );
    }
    final tipo = _tipoPorContenido(bytes);
    if (tipo == null) {
      throw const GaleriaException(
        'Ese archivo no es una foto válida. Solo se admiten JPG, PNG o WebP.',
      );
    }
    final esperado = tipo == 'jpg' ? const ['jpg', 'jpeg'] : [tipo];
    if (extension.isNotEmpty && !esperado.contains(extension)) {
      throw const GaleriaException(
        'El archivo no es del tipo que dice su nombre.',
      );
    }
  }

  static String? _tipoPorContenido(Uint8List b) {
    if (b.length >= 3 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF) {
      return 'jpg';
    }
    const png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
    if (b.length >= 8 && [for (var i = 0; i < 8; i++) b[i] == png[i]].every((x) => x)) {
      return 'png';
    }
    // WebP: "RIFF" .... "WEBP"
    if (b.length >= 12 &&
        b[0] == 0x52 && b[1] == 0x49 && b[2] == 0x46 && b[3] == 0x46 &&
        b[8] == 0x57 && b[9] == 0x45 && b[10] == 0x42 && b[11] == 0x50) {
      return 'webp';
    }
    return null;
  }

  // ----------------------------------------------------------- permisos

  /// Quien puede usar la galería: acceso a Mi tiempo libre y, si es alumno,
  /// permiso de su familia para subir fotos.
  Future<bool> puedeUsarGaleria(Usuario u) async {
    if (!u.puedeUsarTiempoLibre) return false;
    return _consentimientos.puedeSubirImagenes(u);
  }

  Future<void> _exigirPuedeSubir(Usuario u) async {
    if (!u.puedeUsarTiempoLibre) {
      throw const GaleriaException(
        'Solo puedes usar la galería si tienes acceso a Mi tiempo libre.',
      );
    }
    if (!await _consentimientos.puedeSubirImagenes(u)) {
      throw const GaleriaException(
        'Tu familia aún no ha dado permiso para subir fotos.',
      );
    }
  }

  /// Un amigo se puede etiquetar si tiene acceso a Mi tiempo libre, es amigo
  /// de verdad y su familia permite que le etiqueten.
  Future<bool> puedeEtiquetar({
    required Usuario autor,
    required Usuario amigo,
  }) async {
    if (amigo.id == autor.id || !amigo.puedeUsarTiempoLibre) return false;
    final pareja = await _amistades.obtenerSolicitud(
      SolicitudAmistad.idPar(autor.id, amigo.id),
    );
    if (pareja == null || !pareja.estaAceptada) return false;
    return _consentimientos.puedeSerEtiquetado(amigo);
  }

  // -------------------------------------------------------------- lecturas

  Stream<T> _local<T>(T Function() calcular) async* {
    yield calcular();
    await for (final _ in _cambios.stream) {
      yield calcular();
    }
  }

  static List<FotoGaleria> _recientesPrimero(Iterable<FotoGaleria> fotos) =>
      fotos.toList()..sort((a, b) => b.fecha.compareTo(a.fecha));

  /// Las fotos que ha subido el alumno, privadas y compartidas.
  Stream<List<FotoGaleria>> streamMisFotos(String usuarioId) {
    final db = _db;
    if (db == null) {
      return _local(
        () => _recientesPrimero(_locales.values.where((f) => f.esDe(usuarioId))),
      );
    }
    return db
        .collection(_coleccion)
        .where('propietarioId', isEqualTo: usuarioId)
        .snapshots()
        .map(
          (s) => _recientesPrimero(
            s.docs.map((d) => FotoGaleria.fromMap(d.id, d.data())),
          ),
        );
  }

  /// Las fotos de otros en las que el alumno está etiquetado (y solo esas).
  Stream<List<FotoGaleria>> streamFotosEtiquetado(String usuarioId) {
    final db = _db;
    if (db == null) {
      return _local(
        () => _recientesPrimero(
          _locales.values.where((f) => f.estaEtiquetado(usuarioId)),
        ),
      );
    }
    return db
        .collection(_coleccion)
        .where('etiquetadosIds', arrayContains: usuarioId)
        .snapshots()
        .map(
          (s) => _recientesPrimero(
            s.docs.map((d) => FotoGaleria.fromMap(d.id, d.data())),
          ),
        );
  }

  // -------------------------------------------------------------- acciones

  /// Guarda en la galería de [autor] la foto ya subida a [url]. Si se pasa
  /// [etiquetar], solo se etiqueta a quien tenga permiso; el resto queda en
  /// [ResultadoSubida.sinPermiso] y la foto se guarda igualmente.
  Future<ResultadoSubida> subirFoto({
    required Usuario autor,
    required String url,
    String tareaId = '',
    String tareaNombre = '',
    List<Usuario> etiquetar = const [],
  }) async {
    await _exigirPuedeSubir(autor);
    if (!url.startsWith('https://')) {
      throw const GaleriaException('La foto no se ha subido bien.');
    }
    final unicos = {for (final u in etiquetar) u.id: u}.values.toList();
    if (unicos.length > maxEtiquetas) {
      throw GaleriaException('Solo puedes etiquetar a $maxEtiquetas amigos.');
    }

    final permitidos = <Usuario>[];
    final sinPermiso = <String>[];
    for (final amigo in unicos) {
      if (await puedeEtiquetar(autor: autor, amigo: amigo)) {
        permitidos.add(amigo);
      } else {
        sinPermiso.add(amigo.nombre);
      }
    }
    // Las reglas de Firestore comparan con la lista de amigos del perfil
    if (permitidos.isNotEmpty) {
      await _amistades.sincronizarAmigosIds(autor.id).catchError(
        (Object e) => debugPrint('No se copiaron los amigos: $e'),
      );
    }

    final base = FotoGaleria(
      id: '',
      propietarioId: autor.id,
      propietarioNombre: autor.nombre,
      url: url,
      fecha: _ahora(),
      tareaId: tareaId,
      tareaNombre: tareaNombre,
      etiquetadosIds: [for (final u in permitidos) u.id],
      etiquetadosNombres: {for (final u in permitidos) u.id: u.nombre},
    );

    final db = _db;
    FotoGaleria guardada;
    if (db == null) {
      _contador++;
      guardada = FotoGaleria.fromMap('foto_$_contador', {
        ...base.toMap(),
        'fecha': base.fecha,
      });
      _locales[guardada.id] = guardada;
      _cambios.add(null);
    } else {
      final ref = db.collection(_coleccion).doc();
      await ref.set(base.toMap());
      guardada = FotoGaleria.fromMap(ref.id, {
        ...base.toMap(),
        'fecha': base.fecha,
      });
    }

    for (final amigo in permitidos) {
      await _avisarEtiqueta(autor: autor, amigo: amigo, foto: guardada);
    }
    return ResultadoSubida(foto: guardada, sinPermiso: sinPermiso);
  }

  /// Quien subió la foto añade etiquetas a una foto ya guardada.
  Future<ResultadoSubida> etiquetar({
    required Usuario autor,
    required FotoGaleria foto,
    required List<Usuario> amigos,
  }) async {
    if (!foto.esDe(autor.id)) {
      throw const GaleriaException('Solo puedes etiquetar en tus fotos.');
    }
    await _exigirPuedeSubir(autor);
    final nuevos = <Usuario>[];
    final sinPermiso = <String>[];
    for (final amigo in {for (final u in amigos) u.id: u}.values) {
      if (foto.estaEtiquetado(amigo.id)) continue;
      if (await puedeEtiquetar(autor: autor, amigo: amigo)) {
        nuevos.add(amigo);
      } else {
        sinPermiso.add(amigo.nombre);
      }
    }
    if (foto.etiquetadosIds.length + nuevos.length > maxEtiquetas) {
      throw GaleriaException('Solo puedes etiquetar a $maxEtiquetas amigos.');
    }
    if (nuevos.isEmpty) return ResultadoSubida(foto: foto, sinPermiso: sinPermiso);

    final actualizada = foto.copyWith(
      etiquetadosIds: [...foto.etiquetadosIds, for (final u in nuevos) u.id],
      etiquetadosNombres: {
        ...foto.etiquetadosNombres,
        for (final u in nuevos) u.id: u.nombre,
      },
    );
    await _guardarEtiquetas(actualizada);
    for (final amigo in nuevos) {
      await _avisarEtiqueta(autor: autor, amigo: amigo, foto: actualizada);
    }
    return ResultadoSubida(foto: actualizada, sinPermiso: sinPermiso);
  }

  /// Un etiquetado se quita a sí mismo de una foto: deja de verla.
  Future<FotoGaleria> quitarmeDeFoto({
    required Usuario yo,
    required FotoGaleria foto,
  }) async {
    if (!foto.estaEtiquetado(yo.id)) {
      throw const GaleriaException('No estás etiquetado en esta foto.');
    }
    final actualizada = foto.copyWith(
      etiquetadosIds: [...foto.etiquetadosIds]..remove(yo.id),
      etiquetadosNombres: {...foto.etiquetadosNombres}..remove(yo.id),
    );
    await _guardarEtiquetas(actualizada);
    return actualizada;
  }

  Future<void> _guardarEtiquetas(FotoGaleria f) async {
    final db = _db;
    if (db == null) {
      _locales[f.id] = f;
      _cambios.add(null);
      return;
    }
    await db.collection(_coleccion).doc(f.id).update({
      'etiquetadosIds': f.etiquetadosIds,
      'etiquetadosNombres': f.etiquetadosNombres,
    });
  }

  /// Solo quien subió la foto puede borrarla.
  Future<void> borrarFoto({required Usuario yo, required FotoGaleria foto}) async {
    if (!foto.esDe(yo.id)) {
      throw const GaleriaException('Solo puedes borrar tus fotos.');
    }
    final db = _db;
    if (db == null) {
      _locales.remove(foto.id);
      _cambios.add(null);
      return;
    }
    await db.collection(_coleccion).doc(foto.id).delete();
  }

  Future<void> _avisarEtiqueta({
    required Usuario autor,
    required Usuario amigo,
    required FotoGaleria foto,
  }) async {
    try {
      await _notificaciones.guardarNotificacionEnBD(
        Notificacion(
          idNotificacion: '',
          idTarea: foto.tareaId,
          idAlumnos: [amigo.id],
          fecha: _ahora(),
          titulo: '${autor.nombre} te ha etiquetado',
          mensaje: '${autor.nombre} te ha etiquetado en una foto. ¡Mírala en «Mis amigos»!',
          emisorId: autor.id,
          emisorNombre: autor.nombre,
          tipo: Notificacion.tipoAvisoPlan,
          referenciaId: foto.id,
        ),
      );
    } catch (e) {
      // La foto ya está guardada y la verá en su galería aunque falle el aviso
      debugPrint('No se pudo avisar de la etiqueta: $e');
    }
  }

  void dispose() => _cambios.close();
}
