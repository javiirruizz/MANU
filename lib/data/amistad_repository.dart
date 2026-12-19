import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../models/invitacion_plan.dart';
import '../models/notificacion.dart';
import '../models/paso.dart';
import '../models/solicitud_amistad.dart';
import '../models/tarea.dart';
import '../models/usuario.dart';
import 'arasaac_service.dart';
import 'notificacion_repository.dart';
import 'tarea_repository.dart';

/// Error con un mensaje que se le puede enseñar tal cual al alumno.
class AmistadException implements Exception {
  const AmistadException(this.mensaje);

  final String mensaje;

  @override
  String toString() => mensaje;
}

/// HU 37.2: amistades e invitaciones a planes de tiempo libre.
///
/// - `solicitudesAmistad/{idMenor_idMayor}`: una petición por pareja.
/// - `invitacionesPlan/{tareaId_invitadoId}`: una invitación por amigo y plan.
/// Cada petición o invitación nueva genera además un aviso (colección
/// `notificaciones`) para que le llegue al alumno a su bandeja de avisos.
///
/// HU 39: el invitado puede contestar con una alternativa (otra actividad u
/// otro lugar) en vez de un sí o un no. El anfitrión la acepta (y el plan
/// cambia para los dos) o dice "ahora no".
///
/// Sin Firestore (pruebas) todo se guarda en memoria.
class AmistadRepository {
  AmistadRepository({
    FirebaseFirestore? firestore,
    NotificacionRepository? notificaciones,
    TareaRepository? tareas,
    DateTime Function()? ahora,
    Future<String?> Function(String actividad)? buscarPictograma,
  }) : _db =
           firestore ??
           (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null),
       _notificaciones =
           notificaciones ?? NotificacionRepository(firestore: firestore),
       _tareas = tareas,
       _ahora = ahora ?? DateTime.now,
       _buscarPictograma = buscarPictograma ?? _pictogramaDeArasaac;

  final FirebaseFirestore? _db;
  final NotificacionRepository _notificaciones;
  final TareaRepository? _tareas;
  final DateTime Function() _ahora;

  /// Busca el dibujo de una actividad nueva (solo cambia en pruebas).
  final Future<String?> Function(String actividad) _buscarPictograma;

  static Future<String?> _pictogramaDeArasaac(String actividad) async =>
      (await ArasaacService.instance.buscarId(actividad))?.toString();

  // Memoria local cuando no hay Firestore
  final Map<String, SolicitudAmistad> _solicitudesLocales = {};
  final Map<String, InvitacionPlan> _invitacionesLocales = {};
  final StreamController<void> _cambios = StreamController<void>.broadcast();

  static const _colSolicitudes = 'solicitudesAmistad';
  static const _colInvitaciones = 'invitacionesPlan';

  // ------------------------------------------------------------ lecturas

  Stream<T> _local<T>(T Function() calcular) async* {
    yield calcular();
    await for (final _ in _cambios.stream) {
      yield calcular();
    }
  }

  /// Todas las peticiones de amistad (enviadas, recibidas y aceptadas) de un alumno.
  Stream<List<SolicitudAmistad>> streamSolicitudes(String usuarioId) {
    final db = _db;
    if (db == null) {
      return _local(
        () => _solicitudesLocales.values
            .where((s) => s.involucra(usuarioId))
            .toList(),
      );
    }
    return db
        .collection(_colSolicitudes)
        .where('miembros', arrayContains: usuarioId)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => SolicitudAmistad.fromMap(d.id, d.data()))
              .toList(),
        );
  }

  /// Ids de los amigos de un alumno, en tiempo real.
  Stream<Set<String>> streamAmigosIds(String usuarioId) =>
      streamSolicitudes(usuarioId).map((l) => amigosDe(l, usuarioId));

  /// Ids de los amigos que salen de una lista de peticiones.
  static Set<String> amigosDe(List<SolicitudAmistad> l, String usuarioId) => {
    for (final s in l)
      if (s.estaAceptada && s.involucra(usuarioId)) s.otroMiembro(usuarioId),
  };

  Stream<List<InvitacionPlan>> streamInvitacionesRecibidas(String usuarioId) =>
      _streamInvitaciones('invitadoId', usuarioId);

  Stream<List<InvitacionPlan>> streamInvitacionesEnviadas(String usuarioId) =>
      _streamInvitaciones('anfitrionId', usuarioId);

  Stream<List<InvitacionPlan>> _streamInvitaciones(
    String campo,
    String usuarioId,
  ) {
    final db = _db;
    if (db == null) {
      return _local(
        () => _invitacionesLocales.values
            .where(
              (i) => campo == 'invitadoId'
                  ? i.invitadoId == usuarioId
                  : i.anfitrionId == usuarioId,
            )
            .toList(),
      );
    }
    return db
        .collection(_colInvitaciones)
        .where(campo, isEqualTo: usuarioId)
        .snapshots()
        .map(
          (snap) =>
              snap.docs.map((d) => InvitacionPlan.fromMap(d.data())).toList(),
        );
  }

  Future<SolicitudAmistad?> obtenerSolicitud(String id) async {
    final db = _db;
    if (db == null) return _solicitudesLocales[id];
    final doc = await db.collection(_colSolicitudes).doc(id).get();
    if (!doc.exists || doc.data() == null) return null;
    return SolicitudAmistad.fromMap(doc.id, doc.data()!);
  }

  Future<InvitacionPlan?> obtenerInvitacion(String id) async {
    final db = _db;
    if (db == null) return _invitacionesLocales[id];
    final doc = await db.collection(_colInvitaciones).doc(id).get();
    if (!doc.exists || doc.data() == null) return null;
    return InvitacionPlan.fromMap(doc.data()!);
  }

  // ----------------------------------------------------- amistad (envío)

  void _exigirRed(Usuario u, {String? quien}) {
    if (!u.puedeUsarTiempoLibre) {
      throw AmistadException(
        quien == null
            ? 'No tienes acceso a Mi tiempo libre.'
            : '$quien no está en Mi tiempo libre.',
      );
    }
  }

  /// Pide la amistad de [para]. Si [para] ya la había pedido, se aceptan sin más.
  Future<SolicitudAmistad> enviarSolicitud({
    required Usuario de,
    required Usuario para,
  }) async {
    if (de.id == para.id) {
      throw const AmistadException('No puedes ser tu propio amigo.');
    }
    _exigirRed(de);
    _exigirRed(para, quien: para.nombre);

    final id = SolicitudAmistad.idPar(de.id, para.id);
    final existente = await obtenerSolicitud(id);
    if (existente != null) {
      if (existente.estaAceptada) {
        throw AmistadException('${para.nombre} ya es tu amigo.');
      }
      if (existente.estaPendiente) {
        if (existente.destinatarioId == de.id) {
          // La otra persona ya la había pedido: los dos querían, se aceptan.
          return responderSolicitud(
            solicitud: existente,
            yo: de,
            aceptar: true,
          );
        }
        throw AmistadException('Ya le has pedido la amistad a ${para.nombre}.');
      }
    }

    final nueva = SolicitudAmistad(
      id: id,
      solicitanteId: de.id,
      solicitanteNombre: de.nombre,
      destinatarioId: para.id,
      destinatarioNombre: para.nombre,
      fecha: _ahora(),
    );

    final db = _db;
    if (db == null) {
      _solicitudesLocales[id] = nueva;
      _cambios.add(null);
    } else if (existente == null) {
      await db.collection(_colSolicitudes).doc(id).set(nueva.toMap());
    } else {
      // Tras un "ahora no" se puede volver a pedir, desde cualquiera de los dos lados
      await db.collection(_colSolicitudes).doc(id).update({
        'estado': nueva.estado.name,
        'solicitanteId': nueva.solicitanteId,
        'solicitanteNombre': nueva.solicitanteNombre,
        'destinatarioId': nueva.destinatarioId,
        'destinatarioNombre': nueva.destinatarioNombre,
        'fecha': Timestamp.fromDate(nueva.fecha),
        'fechaRespuesta': FieldValue.delete(),
      });
    }

    await _avisar(
      de: de,
      paraId: para.id,
      tipo: Notificacion.tipoSolicitudAmistad,
      titulo: '${de.nombre} quiere ser tu amigo',
      mensaje: '${de.nombre} quiere ser tu amigo',
      referenciaId: id,
    );
    return nueva;
  }

  /// El destinatario acepta o dice "ahora no".
  Future<SolicitudAmistad> responderSolicitud({
    required SolicitudAmistad solicitud,
    required Usuario yo,
    required bool aceptar,
  }) async {
    if (solicitud.destinatarioId != yo.id) {
      throw const AmistadException('Esta petición no es para ti.');
    }
    if (!solicitud.estaPendiente) {
      throw const AmistadException('Ya has contestado a esta petición.');
    }
    final estado = aceptar
        ? EstadoSolicitudAmistad.aceptada
        : EstadoSolicitudAmistad.rechazada;

    final db = _db;
    if (db == null) {
      final nueva = solicitud.copyWith(
        estado: estado,
        fechaRespuesta: _ahora(),
      );
      _solicitudesLocales[solicitud.id] = nueva;
      _cambios.add(null);
      return nueva;
    }
    await db.collection(_colSolicitudes).doc(solicitud.id).update({
      'estado': estado.name,
      'fechaRespuesta': FieldValue.serverTimestamp(),
    });
    if (aceptar) await sincronizarAmigosIds(yo.id);
    return solicitud.copyWith(estado: estado, fechaRespuesta: _ahora());
  }

  /// Copia en el perfil del alumno la lista de sus amigos (solo añade) para que
  /// la familia la vea en "Supervisión de Ocio" (HU 43).
  Future<void> sincronizarAmigosIds(String usuarioId) async {
    final db = _db;
    if (db == null) return;
    final snap = await db
        .collection(_colSolicitudes)
        .where('miembros', arrayContains: usuarioId)
        .get();
    final ids = amigosDe(
      snap.docs.map((d) => SolicitudAmistad.fromMap(d.id, d.data())).toList(),
      usuarioId,
    );
    if (ids.isEmpty) return;
    await db.collection('usuarios').doc(usuarioId).update({
      'amigosIds': FieldValue.arrayUnion(ids.toList()),
    });
  }

  // ------------------------------------------------ invitaciones a planes

  /// Un plan de tiempo libre es una tarea que el propio alumno se ha creado
  /// para la tarde (o fuera del horario escolar) y que aún no ha terminado.
  static bool esPlanInvitable(Tarea t, String usuarioId, DateTime ahora) =>
      t.creadaPor == usuarioId &&
      t.alumnoIds.contains(usuarioId) &&
      (t.horario == 'tarde' || t.esFueraDeHorarioEscolar) &&
      t.horaFinal.isAfter(ahora);

  /// Invita a [amigos] al plan [plan]. Devuelve las invitaciones enviadas;
  /// se salta a quien ya está en el plan o ya tiene una invitación en marcha.
  Future<List<InvitacionPlan>> invitarAmigos({
    required Usuario anfitrion,
    required Tarea plan,
    required List<Usuario> amigos,
  }) async {
    _exigirRed(anfitrion);
    if (plan.creadaPor != anfitrion.id ||
        !plan.alumnoIds.contains(anfitrion.id)) {
      throw const AmistadException(
        'Solo puedes invitar a los planes que has creado tú.',
      );
    }
    final ahora = _ahora();
    if (!plan.horaFinal.isAfter(ahora)) {
      throw const AmistadException('Este plan ya ha pasado.');
    }

    final enviadas = <InvitacionPlan>[];
    for (final amigo in amigos) {
      if (amigo.id == anfitrion.id || plan.alumnoIds.contains(amigo.id)) {
        continue;
      }
      _exigirRed(amigo, quien: amigo.nombre);
      final pareja = await obtenerSolicitud(
        SolicitudAmistad.idPar(anfitrion.id, amigo.id),
      );
      if (pareja == null || !pareja.estaAceptada) {
        throw AmistadException('${amigo.nombre} aún no es tu amigo.');
      }

      final id = InvitacionPlan.idDe(plan.id, amigo.id);
      final existente = await obtenerInvitacion(id);
      if (existente != null && !existente.permiteReinvitar) continue;

      final nueva = InvitacionPlan(
        tareaId: plan.id,
        tareaNombre: plan.nombre,
        horaInicio: plan.horaInicio,
        horaFinal: plan.horaFinal,
        anfitrionId: anfitrion.id,
        anfitrionNombre: anfitrion.nombre,
        invitadoId: amigo.id,
        invitadoNombre: amigo.nombre,
        fecha: ahora,
        lugar: plan.lugar,
      );

      final db = _db;
      if (db == null) {
        _invitacionesLocales[id] = nueva;
        _cambios.add(null);
      } else if (existente == null) {
        await db.collection(_colInvitaciones).doc(id).set(nueva.toMap());
      } else {
        await db.collection(_colInvitaciones).doc(id).update({
          'estado': nueva.estado.name,
          'fecha': Timestamp.fromDate(nueva.fecha),
          'fechaRespuesta': FieldValue.delete(),
          // Lo que el plan es ahora, y nada de la alternativa de la vez anterior
          'tareaNombre': nueva.tareaNombre,
          'lugar': nueva.lugar,
          'propuestaActividad': FieldValue.delete(),
          'propuestaLugar': FieldValue.delete(),
          'fechaPropuesta': FieldValue.delete(),
        });
      }

      await _avisar(
        de: anfitrion,
        paraId: amigo.id,
        tipo: Notificacion.tipoInvitacionPlan,
        titulo: '${anfitrion.nombre} te invita',
        mensaje:
            '${anfitrion.nombre} te invita a "${plan.nombre}" '
            '(${plan.tramoHorario.toLowerCase()})',
        referenciaId: id,
        idTarea: plan.id,
      );
      enviadas.add(nueva);
    }
    return enviadas;
  }

  /// El invitado acepta (y el plan aparece en su agenda) o dice "ahora no".
  Future<InvitacionPlan> responderInvitacion({
    required InvitacionPlan invitacion,
    required Usuario yo,
    required bool aceptar,
  }) async {
    if (invitacion.invitadoId != yo.id) {
      throw const AmistadException('Esta invitación no es para ti.');
    }
    if (!invitacion.estaPendiente) {
      throw const AmistadException('Ya has contestado a esta invitación.');
    }
    final ahora = _ahora();
    if (aceptar && invitacion.haCaducado(ahora)) {
      throw const AmistadException('Este plan ya ha pasado.');
    }
    final estado = aceptar
        ? EstadoInvitacionPlan.aceptada
        : EstadoInvitacionPlan.rechazada;

    final db = _db;
    if (db == null) {
      final nueva = invitacion.copyWith(estado: estado, fechaRespuesta: ahora);
      _invitacionesLocales[invitacion.id] = nueva;
      if (aceptar && _tareas != null) {
        await _tareas.aceptarInvitacionOcio(
          tareaId: invitacion.tareaId,
          alumnoId: yo.id,
        );
      }
      _cambios.add(null);
      await _enviarRespuestaInvitacion(
        invitacion: invitacion,
        yo: yo,
        aceptar: aceptar,
      );
      return nueva;
    }

    // Todo o nada: las reglas solo dejan entrar al plan a quien acaba de aceptar
    final lote = db.batch();
    lote.update(db.collection(_colInvitaciones).doc(invitacion.id), {
      'estado': estado.name,
      'fechaRespuesta': FieldValue.serverTimestamp(),
    });
    if (aceptar) {
      lote.update(db.collection('tareas').doc(invitacion.tareaId), {
        'alumnoIds': FieldValue.arrayUnion([yo.id]),
      });
    }
    await lote.commit();
    await _enviarRespuestaInvitacion(
      invitacion: invitacion,
      yo: yo,
      aceptar: aceptar,
    );
    return invitacion.copyWith(estado: estado, fechaRespuesta: ahora);
  }

  /// HU 38: avisa al alumno que invitó si el amigo aceptó o declinó con respeto.
  Future<void> _enviarRespuestaInvitacion({
    required InvitacionPlan invitacion,
    required Usuario yo,
    required bool aceptar,
  }) async {
    final mensaje = aceptar
        ? '¡${yo.nombre} ha aceptado tu invitación a «${invitacion.tareaNombre}»! Ya está en su agenda.'
        : '${yo.nombre} te agradece la invitación a «${invitacion.tareaNombre}», pero esta vez no podrá asistir. ¡Otro día podréis quedar!';
    await _avisar(
      de: yo,
      paraId: invitacion.anfitrionId,
      tipo: Notificacion.tipoRespuestaInvitacionOcio,
      titulo: 'Respuesta a ${invitacion.tareaNombre}',
      mensaje: mensaje,
      referenciaId: invitacion.id,
      idTarea: invitacion.tareaId,
    );
  }

  // --------------------------------------------- HU 39: alternativas

  /// Cómo queda el plan [plan] si se acepta la alternativa de [invitacion]:
  /// con la actividad y el lugar nuevos y con el invitado dentro.
  ///
  /// Al cambiar la actividad se renuevan sus pasos con un único paso (con su
  /// dibujo, [pictogramaId]), porque los que había eran de la actividad
  /// anterior. Esto es lo que ven los dos en su agenda.
  static Tarea planConAlternativa(
    Tarea plan,
    InvitacionPlan invitacion, {
    String? pictogramaId,
  }) {
    return plan.copyWith(
      nombre: invitacion.cambiaActividad ? invitacion.actividadFinal : null,
      aulaId: invitacion.cambiaLugar ? invitacion.lugarFinal : null,
      ubicacion: invitacion.cambiaLugar ? invitacion.lugarFinal : null,
      esTiempoLibre: plan.esDeTiempoLibre || invitacion.cambiaLugar
          ? true
          : null,
      pasos: invitacion.cambiaActividad
          ? [
              Paso(
                id: '1',
                descripcion: invitacion.actividadFinal,
                orden: 1,
                pictogramaId: pictogramaId,
              ),
            ]
          : null,
      alumnoIds: plan.alumnoIds.contains(invitacion.invitadoId)
          ? plan.alumnoIds
          : [...plan.alumnoIds, invitacion.invitadoId],
    );
  }

  /// El invitado, en vez de decir sí o no, propone otra [actividad] u otro
  /// [lugar] (lo que no cambie se deja vacío o igual). Le llega un aviso al
  /// anfitrión para que conteste.
  Future<InvitacionPlan> proponerAlternativa({
    required InvitacionPlan invitacion,
    required Usuario yo,
    String? actividad,
    String? lugar,
  }) async {
    if (invitacion.invitadoId != yo.id) {
      throw const AmistadException('Esta invitación no es para ti.');
    }
    _exigirRed(yo);
    if (!invitacion.estaPendiente) {
      throw const AmistadException('Ya has contestado a esta invitación.');
    }
    final ahora = _ahora();
    if (invitacion.haCaducado(ahora)) {
      throw const AmistadException('Este plan ya ha pasado.');
    }

    final otraActividad = InvitacionPlan.alternativaDe(
      actividad,
      invitacion.tareaNombre,
    );
    final otroLugar = InvitacionPlan.alternativaDe(lugar, invitacion.lugar);
    if (otraActividad == null && otroLugar == null) {
      throw const AmistadException(
        'Cambia la actividad o el lugar para proponer otra cosa.',
      );
    }
    if ((otraActividad?.length ?? 0) > InvitacionPlan.maxTexto ||
        (otroLugar?.length ?? 0) > InvitacionPlan.maxTexto) {
      throw const AmistadException(
        'Escribe algo más corto (como mucho ${InvitacionPlan.maxTexto} letras).',
      );
    }

    final nueva = invitacion.copyWith(
      estado: EstadoInvitacionPlan.contrapropuesta,
      propuestaActividad: otraActividad,
      propuestaLugar: otroLugar,
      fechaPropuesta: ahora,
    );

    final db = _db;
    if (db == null) {
      _invitacionesLocales[invitacion.id] = nueva;
      _cambios.add(null);
    } else {
      await db.collection(_colInvitaciones).doc(invitacion.id).update({
        'estado': nueva.estado.name,
        'propuestaActividad': otraActividad ?? FieldValue.delete(),
        'propuestaLugar': otroLugar ?? FieldValue.delete(),
        'fechaPropuesta': FieldValue.serverTimestamp(),
      });
    }

    await _avisar(
      de: yo,
      paraId: invitacion.anfitrionId,
      tipo: Notificacion.tipoContrapropuestaPlan,
      titulo: '${yo.nombre} propone otra cosa',
      mensaje: '${yo.nombre} te propone otro plan: ${nueva.textoPlanFinal}',
      referenciaId: invitacion.id,
      idTarea: invitacion.tareaId,
    );
    return nueva;
  }

  /// El anfitrión acepta la alternativa (el plan cambia y el invitado entra
  /// en él, así que los dos lo ven en su agenda) o dice "ahora no".
  Future<InvitacionPlan> responderContrapropuesta({
    required InvitacionPlan invitacion,
    required Usuario yo,
    required bool aceptar,
  }) async {
    if (invitacion.anfitrionId != yo.id) {
      throw const AmistadException('Esta propuesta no es para ti.');
    }
    if (!invitacion.estaContrapropuesta) {
      throw const AmistadException('Ya has contestado a esta propuesta.');
    }
    final ahora = _ahora();
    if (aceptar && invitacion.haCaducado(ahora)) {
      throw const AmistadException('Este plan ya ha pasado.');
    }

    final estado = aceptar
        ? EstadoInvitacionPlan.aceptada
        : EstadoInvitacionPlan.contrapropuestaRechazada;
    // Si se acepta, la invitación guarda cómo ha quedado el plan
    final nueva = invitacion.copyWith(
      estado: estado,
      fechaRespuesta: ahora,
      tareaNombre: aceptar ? invitacion.actividadFinal : null,
      lugar: aceptar ? invitacion.lugarFinal : null,
    );

    // Otros amigos que ya estaban en el plan, a los que hay que avisar del cambio
    var otros = const <String>[];
    final db = _db;
    if (db == null) {
      _invitacionesLocales[invitacion.id] = nueva;
      _cambios.add(null);
    } else {
      final lote = db.batch();
      if (aceptar) {
        final planRef = db.collection('tareas').doc(invitacion.tareaId);
        final snap = await planRef.get();
        final datos = snap.data();
        if (!snap.exists || datos == null) {
          throw const AmistadException('Este plan ya no existe.');
        }
        final plan = Tarea.fromMap(snap.id, datos);
        if (plan.creadaPor != yo.id) {
          throw const AmistadException(
            'Solo puedes cambiar los planes que has creado tú.',
          );
        }
        if (!plan.horaFinal.isAfter(ahora)) {
          throw const AmistadException('Este plan ya ha pasado.');
        }
        final pictograma = invitacion.cambiaActividad
            ? await _pictogramaDe(invitacion.actividadFinal)
            : null;
        final cambiado = planConAlternativa(
          plan,
          invitacion,
          pictogramaId: pictograma,
        );
        lote.update(planRef, {
          if (invitacion.cambiaActividad) 'nombre': cambiado.nombre,
          if (invitacion.cambiaActividad)
            'pasos': [for (final p in cambiado.pasos) p.toMap()],
          if (invitacion.cambiaLugar) 'aulaId': cambiado.aulaId,
          if (invitacion.cambiaLugar) 'ubicacion': cambiado.ubicacion,
          if (invitacion.cambiaLugar) 'esTiempoLibre': true,
          'alumnoIds': FieldValue.arrayUnion([invitacion.invitadoId]),
        });
        otros = plan.alumnoIds
            .where((id) => id != yo.id && id != invitacion.invitadoId)
            .toList();
      }
      lote.update(db.collection(_colInvitaciones).doc(invitacion.id), {
        'estado': estado.name,
        'fechaRespuesta': FieldValue.serverTimestamp(),
        if (aceptar) 'tareaNombre': nueva.tareaNombre,
        if (aceptar) 'lugar': nueva.lugar,
      });
      await lote.commit();
    }

    await _avisar(
      de: yo,
      paraId: invitacion.invitadoId,
      tipo: Notificacion.tipoAvisoPlan,
      titulo: aceptar
          ? '${yo.nombre} ha aceptado tu propuesta'
          : '${yo.nombre} ha dicho «ahora no»',
      mensaje: aceptar
          ? '${yo.nombre} ha aceptado tu propuesta: '
                '${invitacion.textoPlanFinal}. ¡Ya lo tienes en tu agenda!'
          : '${yo.nombre} ha dicho «ahora no» a tu propuesta: '
                '${invitacion.textoPlanFinal}.',
      referenciaId: invitacion.id,
      idTarea: invitacion.tareaId,
    );
    for (final id in otros) {
      await _avisar(
        de: yo,
        paraId: id,
        tipo: Notificacion.tipoAvisoPlan,
        titulo: 'Ha cambiado el plan',
        mensaje:
            '${yo.nombre} y ${invitacion.invitadoNombre} han cambiado el plan: '
            'ahora es ${invitacion.textoPlanFinal}.',
        referenciaId: invitacion.id,
        idTarea: invitacion.tareaId,
      );
    }
    return nueva;
  }

  Future<String?> _pictogramaDe(String actividad) async {
    try {
      return await _buscarPictograma(actividad);
    } catch (e) {
      // Sin dibujo propio, la agenda lo busca por el nombre
      debugPrint('No se encontró dibujo para "$actividad": $e');
      return null;
    }
  }

  // -------------------------------------------------------------- avisos

  Future<void> _avisar({
    required Usuario de,
    required String paraId,
    required String tipo,
    required String titulo,
    required String mensaje,
    required String referenciaId,
    String idTarea = '',
  }) async {
    try {
      final ahora = _ahora();
      await _notificaciones.guardarNotificacionEnBD(
        Notificacion(
          idNotificacion: '',
          idTarea: idTarea,
          idAlumnos: [paraId],
          fecha: ahora,
          titulo: titulo,
          mensaje: mensaje,
          emisorId: de.id,
          emisorNombre: de.nombre,
          tipo: tipo,
          referenciaId: referenciaId,
        ),
      );
    } catch (e) {
      // La petición ya está guardada y le saldrá en Mi tiempo libre aunque falle el aviso
      debugPrint('No se pudo enviar el aviso de $tipo: $e');
    }
  }

  void dispose() => _cambios.close();
}
