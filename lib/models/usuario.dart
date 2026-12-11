import 'package:cloud_firestore/cloud_firestore.dart';
import 'pictograma_clave.dart';

import 'estado_acceso_tiempo_libre.dart';
import 'tarea_favorita.dart';
import 'ajustes_letra.dart';
import 'ajustes_motricidad.dart';

/// El exalumno usa la agenda igual que un alumno, pero es autónomo: no
/// necesita consentimientos de la familia (un familiar vinculado es opcional).
enum RolUsuario { familiar, administrador, profesor, alumno, exalumno }

enum EstadoCuenta { activa, suspendida, baja }

/// Permisos granulares de acceso en la plataforma educativa.
enum PermisoUsuario {
  gestionarUsuarios(
    nombre: 'Gestión de usuarios',
    descripcion: 'Alta, baja y modificación de cuentas de usuario.',
  ),
  gestionarRolesYPermisos(
    nombre: 'Gestión de roles y permisos',
    descripcion:
        'Control de accesos, asignación de perfiles y permisos en el sistema.',
  ),
  gestionarAulas(
    nombre: 'Gestión de aulas',
    descripcion:
        'Asignación de alumnos a aulas y organización de espacios escolares.',
  ),
  gestionarPictogramas(
    nombre: 'Gestión de pictogramas',
    descripcion:
        'Subir, catalogar y organizar la biblioteca de imágenes y apoyos visuales.',
  ),
  gestionarTareas(
    nombre: 'Planificación de tareas',
    descripcion:
        'Crear, programar y asignar tareas escolares individuales o grupales.',
  ),
  gestionarMenu(
    nombre: 'Gestión del menú escolar',
    descripcion:
        'Publicar, actualizar y consultar los menús del comedor escolar.',
  ),
  verSeguimiento(
    nombre: 'Panel de seguimiento',
    descripcion:
        'Consultar progreso académico, historial de emociones e incidencias.',
  ),
  gestionarPlanesB(
    nombre: 'Gestión de Planes B',
    descripcion:
        'Configurar incidencias logísticas y alternativas ante imprevistos.',
  ),
  marcarTareas(
    nombre: 'Progreso y cierre de tareas',
    descripcion: 'Marcar tareas y pasos completados y registrar emociones.',
  ),
  crearTareasPropias(
    nombre: 'Crear mis propias tareas',
    descripcion:
        'El alumno puede añadir tareas sencillas a su agenda. El profesor puede quitarlo.',
  ),
  gestionarTiempoLibre(
    nombre: 'Mi tiempo libre',
    descripcion:
        'Gestionar actividades de ocio, galería fotográfica y red de amigos.',
  ),
  autorizarActividades(
    nombre: 'Autorizaciones y consentimientos',
    descripcion:
        'Firma de autorizaciones de ocio y consentimientos RGPD/LOPDGDD.',
  ),
  pasarLista(
    nombre: 'Pasar lista',
    descripcion:
        'El alumno registra la asistencia y las ausencias de sus compañeros.',
  ),
  personalizarAgenda(
    nombre: 'Cambiar mis preferencias',
    descripcion:
        'El alumno elige la letra, los botones y los colores. El profesor puede quitarlo y hacerlo él.',
  );

  const PermisoUsuario({required this.nombre, required this.descripcion});

  final String nombre;
  final String descripcion;

  static Set<PermisoUsuario> permisosPorDefecto(RolUsuario rol) {
    switch (rol) {
      case RolUsuario.administrador:
        return PermisoUsuario.values.toSet();
      case RolUsuario.profesor:
        return {
          PermisoUsuario.gestionarTareas,
          PermisoUsuario.gestionarMenu,
          PermisoUsuario.verSeguimiento,
          PermisoUsuario.gestionarPlanesB,
          PermisoUsuario.marcarTareas,
        };
      case RolUsuario.familiar:
        return {
          PermisoUsuario.verSeguimiento,
          PermisoUsuario.gestionarPlanesB,
          PermisoUsuario.autorizarActividades,
        };
      case RolUsuario.alumno:
      case RolUsuario.exalumno:
        return {
          PermisoUsuario.marcarTareas,
          PermisoUsuario.gestionarTiempoLibre,
          PermisoUsuario.crearTareasPropias,
          PermisoUsuario.personalizarAgenda,
        };
    }
  }
}

class Usuario {
  const Usuario({
    required this.id,
    required this.nombreUsuario,
    required this.nombre,
    required this.rol,
    this.dni,
    this.telefonoContacto,
    this.fechaNacimiento,
    this.estado = EstadoCuenta.activa,
    Set<PermisoUsuario>? permisos,
    this.email,
    this.puedeEditarPerfil = false,
    this.preferenciaVisualizacion = '',
    this.preferenciaEnvios = '',
    this.comedorId,
    this.claseId,
    this.sensaciones,
    this.debeCambiarPassword = false,
    this.fotoUrl,
    this.alumnoIds = const [],
    this.tareasFavoritas = const [],
    this.accesoTiempoLibre = EstadoAccesoTiempoLibre.sinSolicitar,
    this.amigosIds = const [],
    this.modoLogin = ModoLogin.texto,
    this.temaInterfaz = '',
    this.altoContraste = false,
    this.ajustesMotricidad = const AjustesMotricidad(),
    this.ajustesLetra = const AjustesLetra(),
    this.ocultarBarraTiempo = false,
  }) : _permisos = permisos;

  /// HU 21.1: como mucho 3 favoritas, para no sobrecargar al alumno.
  static const maxTareasFavoritas = 3;

  final String id;
  final String nombreUsuario;
  final String nombre;
  final RolUsuario rol;
  final String? dni;
  final String? telefonoContacto;
  final DateTime? fechaNacimiento;
  final EstadoCuenta estado;
  final Set<PermisoUsuario>? _permisos;
  final String? email;
  final bool puedeEditarPerfil;
  final String preferenciaVisualizacion;
  final String preferenciaEnvios;
  final String? comedorId;
  final String? claseId;
  final String? sensaciones;
  final bool debeCambiarPassword;
  final String? fotoUrl; // HU 06: foto o pictograma de perfil
  final List<String> alumnoIds; // Alumnos vinculados si el rol es familiar
  final List<TareaFavorita> tareasFavoritas; // HU 21.1
  final EstadoAccesoTiempoLibre accesoTiempoLibre; // HU 45
  final List<String> amigosIds; // HU 43: red de amigos aprobados del alumno
  final ModoLogin modoLogin; // Preferencia de inicio de sesión

  /// Colores elegidos en "Mi espacio" (nombre de TemaColor; vacío = el de siempre).
  final String temaInterfaz;
  final bool altoContraste;

  /// Barrido con pulsador, tamaño y posición de los botones.
  /// No va en toMap(): se guarda aparte para que editar la ficha no lo pise.
  final AjustesMotricidad ajustesMotricidad;

  /// Tamaño y tipo de letra. Tampoco va en toMap(): se guarda aparte.
  final AjustesLetra ajustesLetra;

  /// El tutor puede quitar la barra de "Quedan X min" (por defecto se ve).
  final bool ocultarBarraTiempo;

  bool get usaLoginPictogramas => modoLogin == ModoLogin.pictogramas;

  Set<PermisoUsuario> get permisos => _permisos != null
      ? Set.unmodifiable(_permisos)
      : PermisoUsuario.permisosPorDefecto(rol);

  static const vistaSemanal = 'semanal';

  /// Si el profesor le ha activado la vista semanal de la agenda.
  bool get vistaSemanalHabilitada => preferenciaVisualizacion == vistaSemanal;

  bool get esAdministrador => rol == RolUsuario.administrador;

  /// Alumnos y exalumnos: los que tienen agenda propia.
  bool get tieneAgenda => esRolConAgenda(rol);

  static bool esRolConAgenda(RolUsuario rol) {
    return rol == RolUsuario.alumno || rol == RolUsuario.exalumno;
  }

  /// HU 45: le sale la tarde como "Mi tiempo libre" en su agenda.
  bool get puedeUsarTiempoLibre {
    return tieneAgenda &&
        estado == EstadoCuenta.activa &&
        accesoTiempoLibre == EstadoAccesoTiempoLibre.aprobado &&
        tienePermiso(PermisoUsuario.gestionarTiempoLibre);
  }

  /// HU 45: el profesorado y la administración deciden quién entra en la red.
  bool get puedeGestionarRedTiempoLibre =>
      esAdministrador || rol == RolUsuario.profesor;

  /// HU 37.2: indica si [otro] pertenece a la red cerrada y autorizada de
  /// amigos a los que este alumno puede invitar a sus actividades de ocio.
  bool puedeInvitarA(Usuario otro) {
    if (!puedeUsarTiempoLibre) return false;
    if (otro.id == id || !otro.puedeUsarTiempoLibre) return false;
    if (amigosIds.isNotEmpty && !amigosIds.contains(otro.id)) return false;
    return true;
  }

  /// Solo los alumnos dependen del consentimiento de su familia (RGPD).
  bool get necesitaConsentimientoFamiliar => rol == RolUsuario.alumno;

  bool tienePermiso(PermisoUsuario permiso) {
    if (esAdministrador) return true;
    return permisos.contains(permiso);
  }

  int? get edad {
    final f = fechaNacimiento;
    if (f == null) return null;
    final hoy = DateTime.now();
    var e = hoy.year - f.year;
    if (hoy.month < f.month || (hoy.month == f.month && hoy.day < f.day)) e--;
    return e;
  }

  Usuario copyWith({
    String? id,
    String? nombreUsuario,
    String? nombre,
    String? dni,
    String? telefonoContacto,
    DateTime? fechaNacimiento,
    RolUsuario? rol,
    EstadoCuenta? estado,
    Set<PermisoUsuario>? permisos,
    String? email,
    bool? puedeEditarPerfil,
    String? preferenciaVisualizacion,
    String? preferenciaEnvios,
    String? comedorId,
    String? claseId,
    String? sensaciones,
    bool? debeCambiarPassword,
    String? fotoUrl,
    List<String>? alumnoIds,
    List<TareaFavorita>? tareasFavoritas,
    EstadoAccesoTiempoLibre? accesoTiempoLibre,
    List<String>? amigosIds,
    ModoLogin? modoLogin,
    String? temaInterfaz,
    bool? altoContraste,
    AjustesMotricidad? ajustesMotricidad,
    AjustesLetra? ajustesLetra,
    bool? ocultarBarraTiempo,
  }) {
    return Usuario(
      id: id ?? this.id,
      nombreUsuario: nombreUsuario ?? this.nombreUsuario,
      nombre: nombre ?? this.nombre,
      dni: dni ?? this.dni,
      telefonoContacto: telefonoContacto ?? this.telefonoContacto,
      fechaNacimiento: fechaNacimiento ?? this.fechaNacimiento,
      rol: rol ?? this.rol,
      estado: estado ?? this.estado,
      permisos: permisos ?? _permisos,
      email: email ?? this.email,
      puedeEditarPerfil: puedeEditarPerfil ?? this.puedeEditarPerfil,
      preferenciaVisualizacion:
          preferenciaVisualizacion ?? this.preferenciaVisualizacion,
      preferenciaEnvios: preferenciaEnvios ?? this.preferenciaEnvios,
      comedorId: comedorId ?? this.comedorId,
      claseId: claseId ?? this.claseId,
      sensaciones: sensaciones ?? this.sensaciones,
      debeCambiarPassword: debeCambiarPassword ?? this.debeCambiarPassword,
      fotoUrl: fotoUrl ?? this.fotoUrl,
      alumnoIds: alumnoIds ?? this.alumnoIds,
      tareasFavoritas: tareasFavoritas ?? this.tareasFavoritas,
      accesoTiempoLibre: accesoTiempoLibre ?? this.accesoTiempoLibre,
      amigosIds: amigosIds ?? this.amigosIds,
      modoLogin: modoLogin ?? this.modoLogin,
      temaInterfaz: temaInterfaz ?? this.temaInterfaz,
      altoContraste: altoContraste ?? this.altoContraste,
      ajustesMotricidad: ajustesMotricidad ?? this.ajustesMotricidad,
      ajustesLetra: ajustesLetra ?? this.ajustesLetra,
      ocultarBarraTiempo: ocultarBarraTiempo ?? this.ocultarBarraTiempo,
    );
  }

  factory Usuario.fromMap(String id, Map<String, dynamic> m) {
    DateTime? parseFecha(dynamic val) {
      if (val is Timestamp) return val.toDate();
      if (val is DateTime) return val;
      if (val is String) return DateTime.tryParse(val);
      return null;
    }

    final rol = RolUsuario.values.byName(m['rol'] ?? 'alumno');

    Set<PermisoUsuario>? permisos;
    if (m['permisos'] is List) {
      permisos = (m['permisos'] as List)
          .map((p) {
            try {
              return PermisoUsuario.values.byName(p.toString());
            } catch (_) {
              return null;
            }
          })
          .whereType<PermisoUsuario>()
          .toSet();
    }
    if (permisos != null &&
        esRolConAgenda(rol) &&
        ((m['permisosVersion'] as num?) ?? 1) < 2) {
      permisos = {...permisos, PermisoUsuario.crearTareasPropias};
    }
    // Versión 3: los alumnos pueden cambiar sus preferencias salvo que el
    // profesor lo quite
    if (permisos != null &&
        esRolConAgenda(rol) &&
        ((m['permisosVersion'] as num?) ?? 1) < 3) {
      permisos = {...permisos, PermisoUsuario.personalizarAgenda};
    }

    return Usuario(
      id: id,
      nombreUsuario: m['nombreUsuario'] ?? '',
      nombre: m['nombre'] ?? '',
      dni: m['dni'],
      telefonoContacto: m['telefonoContacto'],
      fechaNacimiento: parseFecha(m['fechaNacimiento']),
      rol: rol,
      estado:
          EstadoCuenta.values.asNameMap()[m['estado']] ?? EstadoCuenta.activa,
      permisos: permisos,
      email: m['email'],
      puedeEditarPerfil: m['puedeEditarPerfil'] ?? false,
      preferenciaVisualizacion: m['preferenciaVisualizacion'] ?? '',
      preferenciaEnvios: m['preferenciaEnvios'] ?? '',
      comedorId: m['comedorId'],
      claseId: m['claseId'],
      sensaciones: m['sensaciones'],
      debeCambiarPassword: m['debeCambiarPassword'] ?? false,
      fotoUrl: m['fotoUrl'] as String?,
      alumnoIds: List<String>.from(m['alumnoIds'] ?? []),
      tareasFavoritas: (m['tareasFavoritas'] as List<dynamic>? ?? [])
          .map((f) => TareaFavorita.fromMap(Map<String, dynamic>.from(f)))
          .toList(),
      accesoTiempoLibre: EstadoAccesoTiempoLibre.desdeTexto(
        m['accesoTiempoLibre'],
      ),
      amigosIds: List<String>.from(m['amigosIds'] ?? []),
      modoLogin:
          ModoLogin.values.asNameMap()[m['modoLogin']] ?? ModoLogin.texto,
      temaInterfaz: m['temaInterfaz'] as String? ?? '',
      altoContraste: m['altoContraste'] == true,
      ajustesMotricidad: AjustesMotricidad.fromMap(m['ajustesMotricidad']),
      ajustesLetra: AjustesLetra.fromMap(m['ajustesLetra']),
      ocultarBarraTiempo: m['ocultarBarraTiempo'] == true,
    );
  }

  Map<String, dynamic> toMap() => {
    'nombreUsuario': nombreUsuario,
    'nombre': nombre,
    'dni': dni,
    'telefonoContacto': telefonoContacto,
    'fechaNacimiento': fechaNacimiento == null
        ? null
        : Timestamp.fromDate(fechaNacimiento!),
    'rol': rol.name,
    'estado': estado.name,
    'permisos': permisos.map((p) => p.name).toList(),
    'permisosVersion': 3,
    'email': email,
    'puedeEditarPerfil': puedeEditarPerfil,
    'preferenciaVisualizacion': preferenciaVisualizacion,
    'preferenciaEnvios': preferenciaEnvios,
    'comedorId': comedorId,
    'claseId': claseId,
    'sensaciones': sensaciones,
    'debeCambiarPassword': debeCambiarPassword,
    if (fotoUrl != null) 'fotoUrl': fotoUrl,
    'alumnoIds': alumnoIds,
    'tareasFavoritas': tareasFavoritas.map((f) => f.toMap()).toList(),
    'accesoTiempoLibre': accesoTiempoLibre.name,
    'amigosIds': amigosIds,
    'modoLogin': modoLogin.name,
    'temaInterfaz': temaInterfaz,
    'altoContraste': altoContraste,
  };
}
