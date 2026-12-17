import 'pictograma_clave.dart';
import 'usuario.dart';

/// Perfil público mínimo de un alumno para elegir su avatar al iniciar sesión.
///
/// No incluye datos personales sensibles (DNI, teléfono, correo o fecha de
/// nacimiento), de modo que pueda leerse antes de autenticar al alumno.
class PerfilAcceso {
  const PerfilAcceso({
    required this.id,
    required this.nombreUsuario,
    required this.nombre,
    this.fotoUrl,
    this.modoLogin = ModoLogin.texto,
    this.rol = RolUsuario.alumno,
    this.estado = EstadoCuenta.activa,
    this.claseId,
  });

  final String id;
  final String nombreUsuario;
  final String nombre;
  final String? fotoUrl;
  final ModoLogin modoLogin;
  final RolUsuario rol;
  final EstadoCuenta estado;

  /// Clase del alumno: al entrar, primero se elige la clase (su animal).
  final String? claseId;

  bool get estaActivo =>
      estado == EstadoCuenta.activa && Usuario.esRolConAgenda(rol);

  bool get usaLoginPictogramas => modoLogin == ModoLogin.pictogramas;

  factory PerfilAcceso.fromUsuario(Usuario u) => PerfilAcceso(
    id: u.id,
    nombreUsuario: u.nombreUsuario,
    nombre: u.nombre,
    fotoUrl: u.fotoUrl,
    modoLogin: u.modoLogin,
    rol: u.rol,
    estado: u.estado,
    claseId: u.claseId,
  );

  factory PerfilAcceso.fromMap(
    String id,
    Map<String, dynamic> m,
  ) => PerfilAcceso(
    id: id,
    nombreUsuario: (m['nombreUsuario'] ?? '') as String,
    nombre: (m['nombre'] ?? '') as String,
    fotoUrl: m['fotoUrl'] as String?,
    modoLogin: ModoLogin.values.asNameMap()[m['modoLogin']] ?? ModoLogin.texto,
    rol: RolUsuario.values.asNameMap()[m['rol']] ?? RolUsuario.alumno,
    estado: EstadoCuenta.values.asNameMap()[m['estado']] ?? EstadoCuenta.activa,
    claseId: m['claseId'] as String?,
  );

  Map<String, dynamic> toMap() => {
    'nombreUsuario': nombreUsuario,
    'nombre': nombre,
    if (fotoUrl != null) 'fotoUrl': fotoUrl,
    'modoLogin': modoLogin.name,
    'rol': rol.name,
    'estado': estado.name,
    if (claseId != null) 'claseId': claseId,
  };
}
