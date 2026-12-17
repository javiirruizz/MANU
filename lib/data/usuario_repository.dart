import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/estado_acceso_tiempo_libre.dart';
import '../models/perfil_acceso.dart';
import '../models/tarea_favorita.dart';
import '../models/pictograma_clave.dart';
import '../models/usuario.dart';
import 'auth_repository.dart';
import '../models/ajustes_letra.dart';
import '../models/ajustes_motricidad.dart';

class AccesoDenegadoException implements Exception {
  const AccesoDenegadoException(this.mensaje);
  final String mensaje;

  @override
  String toString() => mensaje;
}

class NombreUsuarioDuplicadoException implements Exception {
  const NombreUsuarioDuplicadoException(this.nombreUsuario);
  final String nombreUsuario;

  @override
  String toString() => 'El nombre de usuario "$nombreUsuario" ya está en uso.';
}

class UsuarioCreado {
  const UsuarioCreado(this.usuario, this.passwordTemporal);
  final Usuario usuario;
  final String passwordTemporal;
}

class CorreoEnUsoException implements Exception {
  const CorreoEnUsoException(this.correo);
  final String correo;

  @override
  String toString() => 'El correo "$correo" ya está asociado a otra cuenta.';
}

class UsuarioRepository {
  UsuarioRepository({FirebaseFirestore? firestore})
    : _db =
          firestore ??
          (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  final FirebaseFirestore? _db;

  static final List<Usuario> _usuariosIniciales = [
    const Usuario(
      id: 'admin_1',
      nombreUsuario: 'admin',
      nombre: 'Usuario Administrador',
      dni: '00000001A',
      telefonoContacto: '600000001',
      rol: RolUsuario.administrador,
      puedeEditarPerfil: true,
    ),
    const Usuario(
      id: 'profe_1',
      nombreUsuario: 'profesor',
      nombre: 'Usuario Profesor',
      dni: '00000002B',
      telefonoContacto: '600000002',
      rol: RolUsuario.profesor,
      puedeEditarPerfil: true,
    ),
    const Usuario(
      id: 'fam_1',
      nombreUsuario: 'familiar',
      nombre: 'Usuario Familiar',
      dni: '00000003C',
      telefonoContacto: '600000003',
      rol: RolUsuario.familiar,
      puedeEditarPerfil: false,
      alumnoIds: ['alum_1'],
    ),
    const Usuario(
      id: 'alum_1',
      nombreUsuario: 'alumno1',
      nombre: 'Usuario Alumno 1',
      email: 'alumno1@ejemplo.com',
      dni: '00000004D',
      telefonoContacto: '600000004',
      rol: RolUsuario.alumno,
      puedeEditarPerfil: false,
    ),
    const Usuario(
      id: 'alum_2',
      nombreUsuario: 'alumno2',
      nombre: 'Usuario Alumno 2',
      dni: '00000005E',
      telefonoContacto: '600000005',
      rol: RolUsuario.alumno,
      puedeEditarPerfil: false,
    ),
  ];

  final List<Usuario> _usuariosLocales = List.of(_usuariosIniciales);

  /// Alumnos y exalumnos (todos los que tienen agenda).
  Future<List<Usuario>> getAlumnos({bool soloActivos = true}) async {
    final lista = (await listarUsuarios()).where((u) => u.tieneAgenda).toList();
    if (!soloActivos) return lista;
    return lista.where((u) => u.estado == EstadoCuenta.activa).toList();
  }

  /// HU 06: guarda la foto de perfil (solo cambia ese campo).
  Future<void> actualizarFotoPerfil(String usuarioId, String url) async {
    final idx = _usuariosLocales.indexWhere((u) => u.id == usuarioId);
    if (idx != -1) {
      _usuariosLocales[idx] = _usuariosLocales[idx].copyWith(fotoUrl: url);
    }
    final db = _db;
    if (db == null) return;
    await db.collection('usuarios').doc(usuarioId).update({'fotoUrl': url});
    final perfilDoc = await db.collection('perfilesLogin').doc(usuarioId).get();
    if (perfilDoc.exists) {
      await perfilDoc.reference.update({'fotoUrl': url});
    }
  }

  Future<void> _sincronizarPerfilLogin(Usuario u) async {
    final db = _db;
    if (db == null) return;
    final ref = db.collection('perfilesLogin').doc(u.id);
    if (u.tieneAgenda && u.estado == EstadoCuenta.activa) {
      await ref.set(PerfilAcceso.fromUsuario(u).toMap());
    } else {
      await ref.delete();
    }
  }

  /// Sincroniza en `perfilesLogin` las cuentas de alumnos existentes que se
  /// crearon antes de existir esta colección pública.
  Future<void> sincronizarPerfilesLoginExistentes(
    List<Usuario> usuarios,
  ) async {
    final db = _db;
    if (db == null) return;
    final existentesSnap = await db.collection('perfilesLogin').get();
    final existentes = {for (final d in existentesSnap.docs) d.id: d.data()};
    for (final u in usuarios) {
      if (u.tieneAgenda && u.estado == EstadoCuenta.activa) {
        final actual = existentes[u.id];
        final esperado = PerfilAcceso.fromUsuario(u).toMap();
        if (actual == null ||
            actual['nombre'] != esperado['nombre'] ||
            actual['nombreUsuario'] != esperado['nombreUsuario'] ||
            actual['fotoUrl'] != esperado['fotoUrl'] ||
            actual['modoLogin'] != esperado['modoLogin'] ||
            actual['rol'] != esperado['rol'] ||
            actual['estado'] != esperado['estado'] ||
            actual['claseId'] != esperado['claseId']) {
          await db.collection('perfilesLogin').doc(u.id).set(esperado);
        }
      } else if (existentes.containsKey(u.id)) {
        await db.collection('perfilesLogin').doc(u.id).delete();
      }
    }
  }

  /// Guarda los colores que ha elegido el usuario en "Mi espacio".
  Future<void> guardarPreferenciaTema(
    String usuarioId, {
    required String tema,
    required bool altoContraste,
  }) async {
    final idx = _usuariosLocales.indexWhere((u) => u.id == usuarioId);
    if (idx != -1) {
      _usuariosLocales[idx] = _usuariosLocales[idx].copyWith(
        temaInterfaz: tema,
        altoContraste: altoContraste,
      );
    }
    await _db?.collection('usuarios').doc(usuarioId).update({
      'temaInterfaz': tema,
      'altoContraste': altoContraste,
    });
  }

  /// Guarda cómo puede ver su agenda el alumno ('' = solo diaria, 'semanal').
  Future<void> actualizarPreferenciaVisualizacion(
    String usuarioId,
    String valor,
  ) async {
    final idx = _usuariosLocales.indexWhere((u) => u.id == usuarioId);
    if (idx != -1) {
      _usuariosLocales[idx] = _usuariosLocales[idx].copyWith(
        preferenciaVisualizacion: valor,
      );
    }
    final db = _db;
    if (db == null) return;
    await db.collection('usuarios').doc(usuarioId).update({
      'preferenciaVisualizacion': valor,
    });
  }

  /// Guarda los ajustes de movimiento de un alumno (barrido, tamaño y
  /// posición de los botones). Lo usan el propio alumno y su profesor.
  Future<void> guardarAjustesMotricidad(
    String usuarioId,
    AjustesMotricidad ajustes,
  ) async {
    final idx = _usuariosLocales.indexWhere((u) => u.id == usuarioId);
    if (idx != -1) {
      _usuariosLocales[idx] = _usuariosLocales[idx].copyWith(
        ajustesMotricidad: ajustes,
      );
    }
    final db = _db;
    if (db == null) return;
    await db.collection('usuarios').doc(usuarioId).update({
      'ajustesMotricidad': ajustes.toMap(),
    });
  }

  /// Tamaño y tipo de letra de un usuario. Lo usan el propio alumno y su
  /// profesor.
  Future<void> guardarAjustesLetra(
    String usuarioId,
    AjustesLetra ajustes,
  ) async {
    _cambiarLocal(usuarioId, (u) => u.copyWith(ajustesLetra: ajustes));
    await _db?.collection('usuarios').doc(usuarioId).update({
      'ajustesLetra': ajustes.toMap(),
    });
  }

  /// El tutor muestra u oculta la barra de tiempo de las tareas del alumno.
  Future<void> guardarOcultarBarraTiempo(String alumnoId, bool ocultar) async {
    _cambiarLocal(alumnoId, (u) => u.copyWith(ocultarBarraTiempo: ocultar));
    await _db?.collection('usuarios').doc(alumnoId).update({
      'ocultarBarraTiempo': ocultar,
    });
  }

  /// El tutor deja (o no) que el alumno cambie él mismo sus preferencias.
  /// Devuelve el alumno con los permisos nuevos.
  Future<Usuario> permitirPersonalizar(Usuario alumno, bool permitir) async {
    final permisos = {...alumno.permisos};
    if (permitir) {
      permisos.add(PermisoUsuario.personalizarAgenda);
    } else {
      permisos.remove(PermisoUsuario.personalizarAgenda);
    }
    final actualizado = alumno.copyWith(permisos: permisos);
    _cambiarLocal(alumno.id, (_) => actualizado);
    await _db?.collection('usuarios').doc(alumno.id).update({
      'permisos': permisos.map((p) => p.name).toList(),
      'permisosVersion': 3,
    });
    return actualizado;
  }

  void _cambiarLocal(String usuarioId, Usuario Function(Usuario) cambio) {
    final idx = _usuariosLocales.indexWhere((u) => u.id == usuarioId);
    if (idx != -1) _usuariosLocales[idx] = cambio(_usuariosLocales[idx]);
  }

  /// HU 21.1: guarda las tareas favoritas del alumno (como mucho 3).
  Future<void> guardarTareasFavoritas(
    String usuarioId,
    List<TareaFavorita> favoritas,
  ) async {
    if (favoritas.length > Usuario.maxTareasFavoritas) {
      throw ArgumentError(
        'Solo se pueden anclar ${Usuario.maxTareasFavoritas} tareas favoritas.',
      );
    }

    final idx = _usuariosLocales.indexWhere((u) => u.id == usuarioId);
    if (idx != -1) {
      _usuariosLocales[idx] = _usuariosLocales[idx].copyWith(
        tareasFavoritas: favoritas,
      );
    }

    await _db?.collection('usuarios').doc(usuarioId).update({
      'tareasFavoritas': favoritas.map((f) => f.toMap()).toList(),
    });
  }

  /// HU 45: solo el profesorado o la administración da o quita el acceso
  /// (el alumno no lo pide).
  Future<void> cambiarAccesoTiempoLibre({
    required Usuario solicitante,
    required String usuarioId,
    required EstadoAccesoTiempoLibre nuevoEstado,
  }) async {
    if (!solicitante.puedeGestionarRedTiempoLibre) {
      throw const AccesoDenegadoException(
        'Acceso denegado: solo el profesorado y la administración gestionan la red Mi tiempo libre.',
      );
    }

    final usuario = await obtenerUsuarioPorId(usuarioId);
    if (usuario == null || !usuario.tieneAgenda) {
      throw ArgumentError(
        'Solo los alumnos y exalumnos pueden formar parte de Mi tiempo libre.',
      );
    }

    await _guardarAccesoTiempoLibre(usuarioId, nuevoEstado, solicitante.id);
  }

  /// HU 46: al quitar el consentimiento de red social, el alumno sale de
  /// Mi tiempo libre en ese mismo momento.
  Future<void> bloquearTiempoLibrePorConsentimiento(
    String usuarioId,
    String porId,
  ) async {
    final usuario = await obtenerUsuarioPorId(usuarioId);
    if (usuario == null ||
        usuario.accesoTiempoLibre != EstadoAccesoTiempoLibre.aprobado) {
      return;
    }
    await _guardarAccesoTiempoLibre(
      usuarioId,
      EstadoAccesoTiempoLibre.denegado,
      porId,
    );
  }

  Future<void> _guardarAccesoTiempoLibre(
    String usuarioId,
    EstadoAccesoTiempoLibre estado,
    String porId,
  ) async {
    final idx = _usuariosLocales.indexWhere((u) => u.id == usuarioId);
    if (idx != -1) {
      _usuariosLocales[idx] = _usuariosLocales[idx].copyWith(
        accesoTiempoLibre: estado,
      );
    }

    await _db?.collection('usuarios').doc(usuarioId).update({
      'accesoTiempoLibre': estado.name,
      'accesoTiempoLibrePor': porId,
      'accesoTiempoLibreEn': FieldValue.serverTimestamp(),
    });
  }

  /// HU 45: alumnos y exalumnos en tiempo real, para la red Mi tiempo libre.
  Stream<List<Usuario>> streamUsuariosConAgenda() {
    final db = _db;
    if (db == null) {
      return Stream.value(
        _usuariosLocales.where((u) => u.tieneAgenda).toList(),
      );
    }
    final roles = [RolUsuario.alumno.name, RolUsuario.exalumno.name];
    return db
        .collection('usuarios')
        .where('rol', whereIn: roles)
        .snapshots()
        .map(
          (s) => s.docs.map((d) => Usuario.fromMap(d.id, d.data())).toList(),
        );
  }

  /// Datos de un usuario en tiempo real.
  Stream<Usuario?> streamUsuario(String id) {
    final db = _db;
    if (db == null) {
      return Stream.value(
        _usuariosLocales.where((u) => u.id == id).firstOrNull,
      );
    }
    return db
        .collection('usuarios')
        .doc(id)
        .snapshots()
        .map(
          (d) => d.exists && d.data() != null
              ? Usuario.fromMap(d.id, d.data()!)
              : null,
        );
  }

  Future<List<Usuario>> listarUsuarios({RolUsuario? filtroRol}) async {
    final db = _db;
    if (db != null) {
      Query query = db.collection('usuarios');
      if (filtroRol != null) {
        query = query.where('rol', isEqualTo: filtroRol.name);
      }
      final snap = await query.get();
      if (snap.docs.isNotEmpty) {
        return snap.docs
            .map(
              (d) => Usuario.fromMap(
                d.id,
                Map<String, dynamic>.from(d.data() as Map),
              ),
            )
            .toList();
      }
    }
    if (filtroRol != null) {
      return _usuariosLocales.where((u) => u.rol == filtroRol).toList();
    }
    return List.unmodifiable(_usuariosLocales);
  }

  Future<Usuario?> obtenerUsuarioPorId(String id) async {
    final db = _db;
    if (db != null) {
      final doc = await db.collection('usuarios').doc(id).get();
      if (doc.exists && doc.data() != null) {
        return Usuario.fromMap(doc.id, doc.data()!);
      }
    }
    try {
      return _usuariosLocales.firstWhere((u) => u.id == id);
    } catch (_) {
      return null;
    }
  }

  void verificarAcceso({
    required Usuario usuario,
    required PermisoUsuario permisoRequerido,
    String? accion,
  }) {
    if (!usuario.tienePermiso(permisoRequerido)) {
      final detalle = accion != null ? ' para realizar: $accion' : '';
      throw AccesoDenegadoException(
        'Acceso denegado: el usuario "${usuario.nombre}" con rol '
        '"${usuario.rol.name}" no tiene el permiso '
        '"${permisoRequerido.nombre}"$detalle.',
      );
    }
  }

  bool puedeEjecutarAccion({
    required Usuario usuario,
    required PermisoUsuario permisoRequerido,
  }) => usuario.tienePermiso(permisoRequerido);

  Future<FirebaseApp> _appSecundaria() async {
    try {
      return Firebase.app('secundaria');
    } catch (_) {
      return Firebase.initializeApp(
        name: 'secundaria',
        options: Firebase.app().options,
      );
    }
  }

  String _generarPasswordTemporal([int longitud = 8]) {
    const chars = 'abcdefghjkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = Random.secure();
    return List.generate(
      longitud,
      (_) => chars[r.nextInt(chars.length)],
    ).join();
  }

  Future<UsuarioCreado> crearUsuario({
    required Usuario solicitante,
    required String nombre,
    required String nombreUsuario,
    required RolUsuario rol,
    String? dni,
    String? email,
    String? telefonoContacto,
    DateTime? fechaNacimiento,
    String? claseId,
    List<String> alumnoIds = const [],
    ModoLogin modoLogin = ModoLogin.texto,
    String? passwordInicial,
    bool debeCambiarPassword = true,
    String? fotoUrl,
    AjustesLetra ajustesLetra = const AjustesLetra(),
  }) async {
    verificarAcceso(
      usuario: solicitante,
      permisoRequerido: PermisoUsuario.gestionarUsuarios,
      accion: 'dar de alta una cuenta',
    );

    final nu = nombreUsuario.trim().toLowerCase();
    if (!RegExp(r'^[a-z0-9._-]{3,30}$').hasMatch(nu)) {
      throw ArgumentError(
        'El nombre de usuario debe tener entre 3 y 30 caracteres: '
        'letras sin tildes, números, punto, guion o guion bajo.',
      );
    }

    final correo = (email == null || email.trim().isEmpty)
        ? null
        : email.trim().toLowerCase();
    if (correo != null &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(correo)) {
      throw ArgumentError('El correo no tiene un formato válido.');
    }

    final db = _db;
    if (db != null) {
      final existe = await db.collection('nombresUsuario').doc(nu).get();
      if (existe.exists) throw NombreUsuarioDuplicadoException(nu);
    }

    final emailAuth = correo ?? AuthRepository.emailDe(nu);
    final password = passwordInicial ?? _generarPasswordTemporal();

    final auth = FirebaseAuth.instanceFor(app: await _appSecundaria());
    final UserCredential cred;
    try {
      cred = await auth.createUserWithEmailAndPassword(
        email: emailAuth,
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      if (e.code == 'email-already-in-use') {
        throw correo != null
            ? CorreoEnUsoException(correo)
            : NombreUsuarioDuplicadoException(nu);
      }
      rethrow;
    }

    final usuario = Usuario(
      id: cred.user!.uid,
      nombreUsuario: nu,
      nombre: nombre.trim(),
      rol: rol,
      email: correo,
      dni: (dni == null || dni.trim().isEmpty) ? null : dni.trim(),
      telefonoContacto:
          (telefonoContacto == null || telefonoContacto.trim().isEmpty)
          ? null
          : telefonoContacto.trim(),
      fechaNacimiento: fechaNacimiento,
      claseId: rol == RolUsuario.alumno ? claseId : null,
      debeCambiarPassword: debeCambiarPassword,
      fotoUrl: fotoUrl,
      alumnoIds: rol == RolUsuario.familiar ? alumnoIds : const [],
      modoLogin: modoLogin,
      ajustesLetra: ajustesLetra,
    );

    try {
      _usuariosLocales.add(usuario);
      await db?.collection('usuarios').doc(usuario.id).set(usuario.toMap());
      await db?.collection('nombresUsuario').doc(nu).set({
        'email': emailAuth,
        'uid': usuario.id,
        'modoLogin': modoLogin.name,
      });
      await _sincronizarPerfilLogin(usuario);
    } catch (_) {
      await cred.user!.delete();
      rethrow;
    } finally {
      await auth.signOut();
    }

    return UsuarioCreado(usuario, password);
  }

  Future<Usuario> modificarUsuario({
    required Usuario solicitante,
    required String usuarioId,
    required String nombre,
    required String nombreUsuario,
    String? dni,
    String? telefonoContacto,
    DateTime? fechaNacimiento,
    bool limpiarFechaNacimiento = false,
    String? claseId,
    bool limpiarClase = false,
    List<String>? alumnoIds,
    String? fotoUrl,
    bool limpiarFotoUrl = false,
  }) async {
    verificarAcceso(
      usuario: solicitante,
      permisoRequerido: PermisoUsuario.gestionarUsuarios,
      accion: 'modificar datos de usuario',
    );

    final actual = await obtenerUsuarioPorId(usuarioId);
    if (actual == null) {
      throw ArgumentError('Usuario con id $usuarioId no encontrado.');
    }

    final nombreLimpio = nombre.trim();
    if (nombreLimpio.isEmpty) {
      throw ArgumentError('El nombre no puede estar vacío.');
    }

    final nu = nombreUsuario.trim().toLowerCase();
    final oldNu = actual.nombreUsuario.trim().toLowerCase();
    if (!RegExp(r'^[a-z0-9._-]{3,30}$').hasMatch(nu)) {
      throw ArgumentError(
        'El nombre de usuario debe tener entre 3 y 30 caracteres: '
        'letras sin tildes, números, punto, guion o guion bajo.',
      );
    }

    if (nu != oldNu) {
      final todos = await listarUsuarios();
      final duplicado = todos.any(
        (u) => u.id != usuarioId && u.nombreUsuario.toLowerCase() == nu,
      );
      if (duplicado) {
        throw NombreUsuarioDuplicadoException(nu);
      }
    }

    final actualizado = Usuario(
      id: actual.id,
      nombreUsuario: nu,
      nombre: nombreLimpio,
      rol: actual.rol,
      estado: actual.estado,
      dni: dni == null ? actual.dni : (dni.trim().isEmpty ? null : dni.trim()),
      telefonoContacto: telefonoContacto == null
          ? actual.telefonoContacto
          : (telefonoContacto.trim().isEmpty ? null : telefonoContacto.trim()),
      fechaNacimiento: limpiarFechaNacimiento
          ? null
          : (fechaNacimiento ?? actual.fechaNacimiento),
      permisos: actual.permisos,
      email: actual.email,
      puedeEditarPerfil: actual.puedeEditarPerfil,
      preferenciaVisualizacion: actual.preferenciaVisualizacion,
      preferenciaEnvios: actual.preferenciaEnvios,
      comedorId: actual.comedorId,
      claseId: limpiarClase ? null : (claseId ?? actual.claseId),
      sensaciones: actual.sensaciones,
      debeCambiarPassword: actual.debeCambiarPassword,
      fotoUrl: limpiarFotoUrl ? null : (fotoUrl ?? actual.fotoUrl),
      alumnoIds: actual.rol == RolUsuario.familiar
          ? (alumnoIds ?? actual.alumnoIds)
          : const [],
      modoLogin: actual.modoLogin,
      // Lo que no se edita aquí se conserva tal cual
      tareasFavoritas: actual.tareasFavoritas,
      accesoTiempoLibre: actual.accesoTiempoLibre,
      amigosIds: actual.amigosIds,
      temaInterfaz: actual.temaInterfaz,
      altoContraste: actual.altoContraste,
      ajustesMotricidad: actual.ajustesMotricidad,
      ajustesLetra: actual.ajustesLetra,
      ocultarBarraTiempo: actual.ocultarBarraTiempo,
    );

    final idx = _usuariosLocales.indexWhere((u) => u.id == usuarioId);
    if (idx != -1) {
      _usuariosLocales[idx] = actualizado;
    } else {
      _usuariosLocales.add(actualizado);
    }

    final db = _db;
    await db
        ?.collection('usuarios')
        .doc(usuarioId)
        .update(actualizado.toMap());
    if (db != null && nu != oldNu) {
      final docAntiguo = oldNu.isNotEmpty
          ? await db.collection('nombresUsuario').doc(oldNu).get()
          : null;
      final emailAuth =
          (docAntiguo?.data()?['email'] as String?) ??
          (actual.email != null && actual.email!.isNotEmpty
              ? actual.email!
              : AuthRepository.emailDe(oldNu.isNotEmpty ? oldNu : nu));
      await db.collection('nombresUsuario').doc(nu).set({
        'email': emailAuth,
        'uid': actual.id,
        'modoLogin': actual.modoLogin.name,
      });
      if (oldNu.isNotEmpty) {
        await db.collection('nombresUsuario').doc(oldNu).delete();
      }
    }
    await _sincronizarPerfilLogin(actualizado);

    return actualizado;
  }

  /// Asigna o desasigna una clase a un alumno.
  Future<void> asignarClase({
    required Usuario solicitante,
    required String alumnoId,
    required String? claseId,
  }) async {
    verificarAcceso(
      usuario: solicitante,
      permisoRequerido: PermisoUsuario.gestionarUsuarios,
      accion: 'asignar clase a un alumno',
    );

    final idx = _usuariosLocales.indexWhere((u) => u.id == alumnoId);
    if (idx != -1) {
      _usuariosLocales[idx] = _usuariosLocales[idx].copyWith(claseId: claseId);
    }

    await _db?.collection('usuarios').doc(alumnoId).update({
      'claseId': claseId,
    });
    // Al entrar se elige primero la clase: el perfil público la necesita
    final perfil = _db?.collection('perfilesLogin').doc(alumnoId);
    if (perfil != null && (await perfil.get()).exists) {
      await perfil.update({'claseId': claseId});
    }
  }

  /// Envía el enlace de restablecimiento al correo real del usuario.
  Future<String> restablecerPassword({
    required Usuario solicitante,
    required String usuarioId,
  }) async {
    verificarAcceso(
      usuario: solicitante,
      permisoRequerido: PermisoUsuario.gestionarUsuarios,
      accion: 'restablecer contraseña de usuario',
    );

    final actual = await obtenerUsuarioPorId(usuarioId);
    if (actual == null) {
      throw ArgumentError('Usuario con id $usuarioId no encontrado.');
    }

    final correo = actual.email;
    if (correo == null || correo.isEmpty) {
      throw ArgumentError(
        'Esta cuenta no tiene correo de recuperación asociado.',
      );
    }

    if (_db != null) {
      final auth = FirebaseAuth.instance;
      await auth.setLanguageCode('es');
      try {
        await auth.sendPasswordResetEmail(email: correo);
      } on FirebaseAuthException catch (e) {
        throw ArgumentError('No se pudo enviar el correo (${e.code}).');
      }
    }
    return correo;
  }

  Future<Usuario> cambiarEstado({
    required Usuario solicitante,
    required String usuarioId,
    required EstadoCuenta nuevoEstado,
  }) async {
    verificarAcceso(
      usuario: solicitante,
      permisoRequerido: PermisoUsuario.gestionarUsuarios,
      accion: 'suspender o dar de baja una cuenta',
    );

    if (solicitante.id == usuarioId && nuevoEstado != EstadoCuenta.activa) {
      throw const AccesoDenegadoException(
        'No puedes suspender ni dar de baja tu propia cuenta.',
      );
    }

    final actual = await obtenerUsuarioPorId(usuarioId);
    if (actual == null) {
      throw ArgumentError('Usuario con id $usuarioId no encontrado.');
    }

    if (actual.rol == RolUsuario.administrador &&
        nuevoEstado != EstadoCuenta.activa) {
      final todos = await listarUsuarios();
      final adminsActivos = todos
          .where(
            (u) =>
                u.rol == RolUsuario.administrador &&
                u.estado == EstadoCuenta.activa,
          )
          .length;
      if (adminsActivos <= 1) {
        throw const AccesoDenegadoException(
          'Operación no permitida: debe existir al menos un administrador activo.',
        );
      }
    }

    final actualizado = actual.copyWith(estado: nuevoEstado);

    final idx = _usuariosLocales.indexWhere((u) => u.id == usuarioId);
    if (idx != -1) _usuariosLocales[idx] = actualizado;

    await _db?.collection('usuarios').doc(usuarioId).update({
      'estado': nuevoEstado.name,
      'estadoActualizadoEn': FieldValue.serverTimestamp(),
    });
    await _sincronizarPerfilLogin(actualizado);

    return actualizado;
  }

  // ---------------------------------------------------------------------
  // Roles y permisos
  // ---------------------------------------------------------------------

  Future<Usuario> cambiarRol({
    required Usuario solicitante,
    required String usuarioId,
    required RolUsuario nuevoRol,
    bool resetearPermisos = true,
  }) async {
    verificarAcceso(
      usuario: solicitante,
      permisoRequerido: PermisoUsuario.gestionarRolesYPermisos,
      accion: 'modificar rol de usuario',
    );

    final actual = await obtenerUsuarioPorId(usuarioId);
    if (actual == null) {
      throw ArgumentError('Usuario con id $usuarioId no encontrado.');
    }

    if (actual.rol == RolUsuario.administrador &&
        nuevoRol != RolUsuario.administrador) {
      final todos = await listarUsuarios();
      final numAdmins = todos
          .where((u) => u.rol == RolUsuario.administrador)
          .length;
      if (numAdmins <= 1) {
        throw const AccesoDenegadoException(
          'Operación no permitida: debe existir al menos un administrador.',
        );
      }
    }

    final nuevosPermisos = resetearPermisos
        ? PermisoUsuario.permisosPorDefecto(nuevoRol)
        : actual.permisos;

    final actualizado = actual.copyWith(
      rol: nuevoRol,
      permisos: nuevosPermisos,
    );
    final idx = _usuariosLocales.indexWhere((u) => u.id == usuarioId);
    if (idx != -1) {
      _usuariosLocales[idx] = actualizado;
    } else {
      _usuariosLocales.add(actualizado);
    }
    await _db
        ?.collection('usuarios')
        .doc(usuarioId)
        .update(actualizado.toMap());
    await _sincronizarPerfilLogin(actualizado);
    return actualizado;
  }

  Future<Usuario> actualizarPermisos({
    required Usuario solicitante,
    required String usuarioId,
    required Set<PermisoUsuario> nuevosPermisos,
  }) async {
    verificarAcceso(
      usuario: solicitante,
      permisoRequerido: PermisoUsuario.gestionarRolesYPermisos,
      accion: 'modificar permisos de usuario',
    );

    final actual = await obtenerUsuarioPorId(usuarioId);
    if (actual == null) {
      throw ArgumentError('Usuario con id $usuarioId no encontrado.');
    }

    final actualizado = actual.copyWith(
      permisos: Set.unmodifiable(nuevosPermisos),
    );
    final idx = _usuariosLocales.indexWhere((u) => u.id == usuarioId);
    if (idx != -1) {
      _usuariosLocales[idx] = actualizado;
    } else {
      _usuariosLocales.add(actualizado);
    }
    await _db
        ?.collection('usuarios')
        .doc(usuarioId)
        .update(actualizado.toMap());
    await _sincronizarPerfilLogin(actualizado);
    return actualizado;
  }

  Future<Usuario> concederPermiso({
    required Usuario solicitante,
    required String usuarioId,
    required PermisoUsuario permiso,
  }) async {
    final actual = await obtenerUsuarioPorId(usuarioId);
    if (actual == null) {
      throw ArgumentError('Usuario con id $usuarioId no encontrado.');
    }
    return actualizarPermisos(
      solicitante: solicitante,
      usuarioId: usuarioId,
      nuevosPermisos: {...actual.permisos, permiso},
    );
  }

  Future<Usuario> revocarPermiso({
    required Usuario solicitante,
    required String usuarioId,
    required PermisoUsuario permiso,
  }) async {
    final actual = await obtenerUsuarioPorId(usuarioId);
    if (actual == null) {
      throw ArgumentError('Usuario con id $usuarioId no encontrado.');
    }
    return actualizarPermisos(
      solicitante: solicitante,
      usuarioId: usuarioId,
      nuevosPermisos: actual.permisos.where((p) => p != permiso).toSet(),
    );
  }

  /// Convierte a un alumno en encargado de pasar lista (o le quita el rol).
  Future<Usuario> establecerPasarLista({
    required Usuario solicitante,
    required String usuarioId,
    required bool activo,
  }) async {
    verificarAcceso(
      usuario: solicitante,
      permisoRequerido: PermisoUsuario.gestionarTareas,
      accion: 'asignar el encargado de pasar lista',
    );

    final actual = await obtenerUsuarioPorId(usuarioId);
    if (actual == null) {
      throw ArgumentError('Usuario con id $usuarioId no encontrado.');
    }
    if (actual.rol != RolUsuario.alumno) {
      throw ArgumentError('Solo un alumno puede pasar lista.');
    }

    final permisos = {...actual.permisos};
    if (activo) {
      permisos.add(PermisoUsuario.pasarLista);
    } else {
      permisos.remove(PermisoUsuario.pasarLista);
    }
    final actualizado = actual.copyWith(permisos: permisos);

    final idx = _usuariosLocales.indexWhere((u) => u.id == usuarioId);
    if (idx != -1) _usuariosLocales[idx] = actualizado;

    await _db?.collection('usuarios').doc(usuarioId).update({
      'permisos': permisos.map((p) => p.name).toList(),
      'permisosVersion': 3,
    });
    return actualizado;
  }
}
