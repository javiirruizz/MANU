import 'package:flutter_test/flutter_test.dart';
import 'package:manu/data/usuario_repository.dart';
import 'package:manu/models/ajustes_letra.dart';
import 'package:manu/models/pictograma_clave.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/viewmodels/usuario_view_model.dart';

class _FakeUsuarioRepository extends UsuarioRepository {
  final List<Usuario> items = [
    const Usuario(
      id: 'admin_1',
      nombreUsuario: 'admin',
      nombre: 'Admin 1',
      rol: RolUsuario.administrador,
    ),
    const Usuario(
      id: 'profe_1',
      nombreUsuario: 'profe',
      nombre: 'Profe 1',
      rol: RolUsuario.profesor,
    ),
    const Usuario(
      id: 'alum_1',
      nombreUsuario: 'alum1',
      nombre: 'Alumno Uno',
      rol: RolUsuario.alumno,
    ),
  ];

  @override
  Future<List<Usuario>> listarUsuarios({RolUsuario? filtroRol}) async {
    if (filtroRol == null) return List.of(items);
    return items.where((u) => u.rol == filtroRol).toList();
  }

  @override
  Future<Usuario?> obtenerUsuarioPorId(String id) async =>
      items.where((u) => u.id == id).firstOrNull;

  @override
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
    if (items.any((u) => u.nombreUsuario == nu)) {
      throw NombreUsuarioDuplicadoException(nu);
    }
    if (email != null && items.any((u) => u.email == email.trim().toLowerCase())) {
      throw CorreoEnUsoException(email.trim().toLowerCase());
    }
    final creado = Usuario(
      id: 'u_${items.length + 1}',
      nombreUsuario: nu,
      nombre: nombre.trim(),
      rol: rol,
      email: email?.trim().toLowerCase(),
      modoLogin: modoLogin,
      debeCambiarPassword: debeCambiarPassword,
      ajustesLetra: ajustesLetra,
    );
    items.add(creado);
    return UsuarioCreado(creado, passwordInicial ?? 'Temp1234!');
  }

  @override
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
    final idx = items.indexWhere((u) => u.id == usuarioId);
    final actualizado = items[idx].copyWith(estado: nuevoEstado);
    items[idx] = actualizado;
    return actualizado;
  }
}

void main() {
  const admin = Usuario(
    id: 'admin_1',
    nombreUsuario: 'admin',
    nombre: 'Usuario Administrador',
    rol: RolUsuario.administrador,
  );
  const alumno = Usuario(
    id: 'alum_1',
    nombreUsuario: 'alumno1',
    nombre: 'Usuario Alumno 1',
    rol: RolUsuario.alumno,
  );

  group('HU 02.1 - Alta de nuevas cuentas', () {
    test('valida permisos y formato de usuario y correo en repositorio', () async {
      final repo = _FakeUsuarioRepository();

      expect(
        () => UsuarioRepository().crearUsuario(
          solicitante: alumno,
          nombre: 'Intento Alumno',
          nombreUsuario: 'nuevo.alum',
          rol: RolUsuario.alumno,
        ),
        throwsA(isA<AccesoDenegadoException>()),
      );

      expect(
        () => UsuarioRepository().crearUsuario(
          solicitante: admin,
          nombre: 'Malo',
          nombreUsuario: 'ab', // < 3 caracteres
          rol: RolUsuario.alumno,
        ),
        throwsA(isA<ArgumentError>()),
      );

      expect(
        () => UsuarioRepository().crearUsuario(
          solicitante: admin,
          nombre: 'Correo Malo',
          nombreUsuario: 'valido',
          rol: RolUsuario.profesor,
          email: 'sin-arroba',
        ),
        throwsA(isA<ArgumentError>()),
      );

      expect(
        () => repo.crearUsuario(
          solicitante: admin,
          nombre: 'Duplicado',
          nombreUsuario: 'profe',
          rol: RolUsuario.profesor,
        ),
        throwsA(isA<NombreUsuarioDuplicadoException>()),
      );
    });

    test('UsuarioViewModel da de alta cuentas y controla duplicados y permisos', () async {
      final repo = _FakeUsuarioRepository();
      final vm = UsuarioViewModel(repo, solicitante: admin);
      await Future<void>.delayed(Duration.zero);

      final creado = await vm.crearUsuario(
        nombre: 'Lucía Gómez',
        nombreUsuario: 'lucia.g',
        rol: RolUsuario.alumno,
        email: 'lucia@cole.es',
        modoLogin: ModoLogin.pictogramas,
      );
      expect(creado, isNotNull);
      expect(vm.mensajeExito, contains('lucia.g'));
      expect(vm.usuarios.any((u) => u.nombreUsuario == 'lucia.g'), isTrue);

      // Identificador repetido
      final dup = await vm.crearUsuario(
        nombre: 'Otra',
        nombreUsuario: 'lucia.g',
        rol: RolUsuario.alumno,
      );
      expect(dup, isNull);
      expect(vm.mensajeError, contains('en uso'));

      // Correo repetido
      final correoDup = await vm.crearUsuario(
        nombre: 'Otra Correo',
        nombreUsuario: 'otro.user',
        rol: RolUsuario.alumno,
        email: 'lucia@cole.es',
      );
      expect(correoDup, isNull);
      expect(vm.mensajeError, contains('lucia@cole.es'));

      // Alumno bloqueado para dar de alta
      vm.cambiarSolicitante(alumno);
      final bloqueado = await vm.crearUsuario(
        nombre: 'No permitido',
        nombreUsuario: 'noperm',
        rol: RolUsuario.alumno,
      );
      expect(bloqueado, isNull);
      expect(vm.mensajeError, contains('Acceso denegado'));
    });

    test('Usuario serializa y deserializa campos completos en toMap y fromMap', () {
      final u = Usuario(
        id: 'u10',
        nombreUsuario: 'mario',
        nombre: 'Mario',
        rol: RolUsuario.alumno,
        email: 'mario@cole.es',
        fechaNacimiento: DateTime(2015, 5, 20),
        claseId: 'clase_a',
        modoLogin: ModoLogin.pictogramas,
      );
      final leido = Usuario.fromMap('u10', u.toMap());
      expect(leido.nombreUsuario, 'mario');
      expect(leido.claseId, 'clase_a');
      expect(leido.modoLogin, ModoLogin.pictogramas);
      expect(leido.tieneAgenda, isTrue);
    });
  });

  group('HU 02.3 - Baja y suspensión de cuentas', () {
    test('permite suspender, dar de baja conservando historial y reactivar', () async {
      final repo = UsuarioRepository();

      final suspendido = await repo.cambiarEstado(
        solicitante: admin,
        usuarioId: 'alum_1',
        nuevoEstado: EstadoCuenta.suspendida,
      );
      expect(suspendido.estado, EstadoCuenta.suspendida);

      final deBaja = await repo.cambiarEstado(
        solicitante: admin,
        usuarioId: 'alum_1',
        nuevoEstado: EstadoCuenta.baja,
      );
      expect(deBaja.estado, EstadoCuenta.baja);

      // Conservado en el registro histórico aunque esté de baja
      final todos = await repo.listarUsuarios();
      expect(todos.any((u) => u.id == 'alum_1'), isTrue);

      final reactivado = await repo.cambiarEstado(
        solicitante: admin,
        usuarioId: 'alum_1',
        nuevoEstado: EstadoCuenta.activa,
      );
      expect(reactivado.estado, EstadoCuenta.activa);
    });

    test('impide auto-baja, baja del último admin y acciones sin permiso', () async {
      final repo = UsuarioRepository();

      expect(
        () => repo.cambiarEstado(
          solicitante: admin,
          usuarioId: 'admin_1',
          nuevoEstado: EstadoCuenta.suspendida,
        ),
        throwsA(isA<AccesoDenegadoException>()),
      );

      const otroAdmin = Usuario(
        id: 'admin_2',
        nombreUsuario: 'admin2',
        nombre: 'Admin 2',
        rol: RolUsuario.administrador,
      );
      expect(
        () => repo.cambiarEstado(
          solicitante: otroAdmin,
          usuarioId: 'admin_1',
          nuevoEstado: EstadoCuenta.baja,
        ),
        throwsA(isA<AccesoDenegadoException>()),
      );

      expect(
        () => repo.cambiarEstado(
          solicitante: alumno,
          usuarioId: 'alum_2',
          nuevoEstado: EstadoCuenta.baja,
        ),
        throwsA(isA<AccesoDenegadoException>()),
      );
    });

    test('UsuarioViewModel filtra bajas, roles y texto correctamente', () async {
      final repo = _FakeUsuarioRepository();
      final vm = UsuarioViewModel(repo, solicitante: admin);
      await Future<void>.delayed(Duration.zero);

      expect(vm.alumnos.map((u) => u.id), ['alum_1']);

      expect(await vm.cambiarEstado('alum_1', EstadoCuenta.baja), isTrue);
      // Por defecto las cuentas de baja se ocultan y salen de alumnos activos
      expect(vm.usuarios.any((u) => u.id == 'alum_1'), isFalse);
      expect(vm.alumnos, isEmpty);

      vm.alternarBajas();
      expect(vm.verBajas, isTrue);
      expect(vm.usuarios.map((u) => u.id), ['alum_1']);

      vm.alternarBajas();
      vm.filtrarPorRol(RolUsuario.profesor);
      expect(vm.usuarios.map((u) => u.id), ['profe_1']);

      vm.filtrarPorRol(null);
      vm.filtrarPorTexto('admin');
      expect(vm.usuarios.map((u) => u.id), ['admin_1']);
    });
  });
}
