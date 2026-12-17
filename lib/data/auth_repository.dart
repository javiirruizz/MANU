import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/clase.dart';
import '../models/perfil_acceso.dart';
import '../models/pictograma_clave.dart';
import '../models/usuario.dart';
import 'usuario_repository.dart';

class CredencialesInvalidasException implements Exception {
  const CredencialesInvalidasException();
  @override
  String toString() => 'Nombre de usuario o contraseña incorrectos.';
}

class CuentaNoActivaException implements Exception {
  const CuentaNoActivaException(this.estado);
  final EstadoCuenta estado;

  @override
  String toString() => estado == EstadoCuenta.suspendida
      ? 'Acceso denegado: tu cuenta está suspendida. Contacta con el centro.'
      : 'Acceso denegado: esta cuenta ha sido dada de baja.';
}

class AuthRepository {
  AuthRepository({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? (Firebase.apps.isNotEmpty ? FirebaseAuth.instance : null),
      _db =
          firestore ??
          (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  final FirebaseAuth? _auth;
  final FirebaseFirestore? _db;

  static const dominio = 'miagenda.app';

  /// Email interno para cuentas sin correo real.
  static String emailDe(String nombreUsuario) =>
      '${nombreUsuario.trim().toLowerCase()}@$dominio';

  /// Lista los perfiles públicos de alumnos activos para el inicio de sesión
  /// accesible mediante avatar.
  Future<List<PerfilAcceso>> listarPerfilesAlumnos() async {
    final db = _db;
    if (db == null) {
      final locales = await UsuarioRepository().getAlumnos();
      final lista = locales.map(PerfilAcceso.fromUsuario).toList();
      lista.sort(
        (a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()),
      );
      return lista;
    }

    final snap = await db.collection('perfilesLogin').get();
    final lista = snap.docs
        .map((d) => PerfilAcceso.fromMap(d.id, d.data()))
        .where((p) => p.estaActivo)
        .toList();
    lista.sort(
      (a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()),
    );
    return lista;
  }

  /// Clases para elegir al entrar (antes de iniciar sesión). Si no se
  /// pueden leer, se entra como antes: todos los alumnos juntos.
  Future<List<Clase>> listarClasesLogin() async {
    final db = _db;
    if (db == null) return const [];
    try {
      final snap = await db.collection('clases').get();
      return snap.docs.map((d) => Clase.fromMap(d.id, d.data())).toList()
        ..sort((a, b) => a.nombre.compareTo(b.nombre));
    } catch (_) {
      return const [];
    }
  }

  /// Consulta si el usuario tiene configurado el login con pictogramas.
  Future<ModoLogin> consultarModoLogin(String nombreUsuario) async {
    final nu = nombreUsuario.trim().toLowerCase();
    final db = _db;
    if (nu.isEmpty || db == null) return ModoLogin.texto;
    try {
      final doc = await db.collection('nombresUsuario').doc(nu).get();
      final modo = doc.data()?['modoLogin'] as String?;
      if (modo != null) {
        return ModoLogin.values.asNameMap()[modo] ?? ModoLogin.texto;
      }
    } catch (_) {}
    return ModoLogin.texto;
  }

  /// Busca con qué email está registrada la cuenta. Si no hay entrada
  /// (cuentas antiguas), usa el email interno.
  Future<String> _emailParaLogin(String nu) async {
    final db = _db;
    if (db != null) {
      try {
        final doc = await db.collection('nombresUsuario').doc(nu).get();
        final email = doc.data()?['email'] as String?;
        if (email != null && email.isNotEmpty) return email;
      } catch (_) {}
    }
    return emailDe(nu);
  }

  Future<Usuario> iniciarSesion(String nombreUsuario, String password) async {
    final auth = _auth;
    final db = _db;
    if (auth == null || db == null) {
      throw const CredencialesInvalidasException();
    }
    final nu = nombreUsuario.trim().toLowerCase();

    try {
      final cred = await auth.signInWithEmailAndPassword(
        email: await _emailParaLogin(nu),
        password: password,
      );
      final doc = await db.collection('usuarios').doc(cred.user!.uid).get();
      if (!doc.exists || doc.data() == null) {
        await auth.signOut();
        throw const CredencialesInvalidasException();
      }
      final usuario = Usuario.fromMap(doc.id, doc.data()!);
      if (usuario.estado != EstadoCuenta.activa) {
        await auth.signOut();
        throw CuentaNoActivaException(usuario.estado);
      }
      return usuario;
    } on FirebaseAuthException catch (e) {
      const malos = {
        'invalid-credential',
        'user-not-found',
        'wrong-password',
        'invalid-email',
      };
      if (malos.contains(e.code)) throw const CredencialesInvalidasException();
      rethrow;
    }
  }

  Future<Usuario?> restaurarSesion() async {
    final auth = _auth;
    final db = _db;
    if (auth == null || db == null) return null;
    final user = await auth.authStateChanges().first;
    if (user == null) return null;
    final doc = await db.collection('usuarios').doc(user.uid).get();
    if (!doc.exists || doc.data() == null) {
      await auth.signOut();
      return null;
    }
    final usuario = Usuario.fromMap(doc.id, doc.data()!);
    if (usuario.estado != EstadoCuenta.activa) {
      await auth.signOut();
      return null;
    }
    return usuario;
  }

  Future<void> cerrarSesion() async {
    await _auth?.signOut();
  }

  /// Cambio de contraseña obligatorio en el primer acceso.
  Future<void> cambiarPassword(String nueva) async {
    final auth = _auth;
    final db = _db;
    final user = auth?.currentUser;
    if (user == null || db == null) {
      throw StateError(
        'No hay ningún usuario autenticado para cambiar la contraseña.',
      );
    }
    await user.updatePassword(nueva);
    await db.collection('usuarios').doc(user.uid).update({
      'debeCambiarPassword': false,
    });
  }
}
