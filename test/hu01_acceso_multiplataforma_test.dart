import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:manu/core/app_theme.dart';
import 'package:manu/data/audio_service.dart';
import 'package:manu/data/auth_repository.dart';
import 'package:manu/models/perfil_acceso.dart';
import 'package:manu/models/pictograma_clave.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/viewmodels/auth_view_model.dart';
import 'package:manu/views/login_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _FakeAuthRepository extends AuthRepository {
  Usuario? sesionGuardada;
  ModoLogin modoRespuesta = ModoLogin.texto;
  Exception? errorLogin;
  Exception? errorCambioPassword;
  bool cerroSesion = false;
  String? passwordCambiada;
  String? ultimoUsuario;
  String? ultimoPassword;

  Usuario usuarioActivo = const Usuario(
    id: 'u_1',
    nombreUsuario: 'profe',
    nombre: 'Profesor Ana',
    rol: RolUsuario.profesor,
    debeCambiarPassword: true,
  );

  @override
  Future<List<PerfilAcceso>> listarPerfilesAlumnos() async => const [
    PerfilAcceso(
      id: 'a1',
      nombreUsuario: 'lucia',
      nombre: 'Lucía',
      fotoUrl: 'avatar:gato',
      modoLogin: ModoLogin.pictogramas,
      rol: RolUsuario.alumno,
    ),
  ];

  @override
  Future<ModoLogin> consultarModoLogin(String nombreUsuario) async =>
      modoRespuesta;

  @override
  Future<Usuario> iniciarSesion(String nombreUsuario, String password) async {
    ultimoUsuario = nombreUsuario;
    ultimoPassword = password;
    if (errorLogin != null) throw errorLogin!;
    return usuarioActivo;
  }

  @override
  Future<Usuario?> restaurarSesion() async => sesionGuardada;

  @override
  Future<void> cerrarSesion() async {
    cerroSesion = true;
  }

  @override
  Future<void> cambiarPassword(String nueva) async {
    if (errorCambioPassword != null) throw errorCambioPassword!;
    passwordCambiada = nueva;
  }
}

class _FakeAudioService extends AudioService {
  @override
  Future<void> leerTexto(String texto) async {}
}

void main() {
  group('HU 01 - Acceso multiplataforma', () {
    test('genera emails internos y mensajes accesibles de excepciones', () {
      expect(AuthRepository.emailDe('  Juan.Perez  '), 'juan.perez@miagenda.app');
      expect(
        const CredencialesInvalidasException().toString(),
        contains('incorrectos'),
      );
      expect(
        const CuentaNoActivaException(EstadoCuenta.suspendida).toString(),
        contains('suspendida'),
      );
      expect(
        const CuentaNoActivaException(EstadoCuenta.baja).toString(),
        contains('baja'),
      );
    });

    test('repositorio sin Firebase aplica fallbacks seguros', () async {
      final offlineRepo = AuthRepository();
      expect(await offlineRepo.restaurarSesion(), isNull);
      expect(await offlineRepo.consultarModoLogin(''), ModoLogin.texto);
      expect(
        () => offlineRepo.iniciarSesion('admin', '1234'),
        throwsA(isA<CredencialesInvalidasException>()),
      );
      final perfiles = await offlineRepo.listarPerfilesAlumnos();
      expect(perfiles, isNotEmpty);
    });

    test('AuthViewModel restaura sesion, gestiona errores y cierra sesion', () async {
      final repo = _FakeAuthRepository()
        ..sesionGuardada = const Usuario(
          id: 'alum_1',
          nombreUsuario: 'alum',
          nombre: 'Alumno 1',
          rol: RolUsuario.alumno,
        );
      final vm = AuthViewModel(repo);
      await Future<void>.delayed(Duration.zero);

      expect(vm.inicializando, isFalse);
      expect(vm.usuario?.id, 'alum_1');

      repo.modoRespuesta = ModoLogin.pictogramas;
      expect(await vm.comprobarModoUsuario('alum'), ModoLogin.pictogramas);
      expect(vm.modoLoginDetectado, ModoLogin.pictogramas);

      repo.errorLogin = const CuentaNoActivaException(EstadoCuenta.suspendida);
      expect(await vm.iniciarSesion('alum', '1234'), isFalse);
      expect(vm.error, contains('suspendida'));

      repo.errorLogin = FirebaseAuthException(code: 'too-many-requests');
      expect(await vm.iniciarSesion('alum', '1234'), isFalse);
      expect(vm.error, contains('Demasiados intentos'));

      repo.errorLogin = null;
      expect(await vm.iniciarSesion('profe', 'Secreta1!'), isTrue);
      expect(vm.usuario?.id, 'u_1');
      expect(vm.usuario?.debeCambiarPassword, isTrue);

      repo.errorCambioPassword = FirebaseAuthException(code: 'weak-password');
      expect(await vm.cambiarPassword('123'), isFalse);
      expect(vm.error, contains('débil'));

      repo.errorCambioPassword = null;
      expect(await vm.cambiarPassword('NuevaSegura1!'), isTrue);
      expect(repo.passwordCambiada, 'NuevaSegura1!');
      expect(vm.usuario?.debeCambiarPassword, isFalse);

      vm.actualizarFotoLocal('avatar:buho');
      expect(vm.usuario?.fotoUrl, 'avatar:buho');

      await vm.cerrarSesion();
      expect(repo.cerroSesion, isTrue);
      expect(vm.usuario, isNull);
      expect(vm.modoLoginDetectado, ModoLogin.texto);
    });

    testWidgets(
      'LoginPage manual valida campos, muestra error accesible y funciona en escritorio y movil',
      (tester) async {
        final repo = _FakeAuthRepository();
        final audio = _FakeAudioService();

        Future<void> montar(Size tamano) async {
          tester.view.physicalSize = tamano;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            ChangeNotifierProvider<AuthViewModel>(
              create: (_) => AuthViewModel(repo),
              child: MaterialApp(
                theme: AppTheme.light,
                home: LoginPage(authRepository: repo, audioService: audio),
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        // Vista escritorio
        await montar(const Size(1280, 800));
        await tester.tap(find.byKey(const Key('login_boton_manual')));
        await tester.pumpAndSettle();

        expect(find.text('Nombre de usuario'), findsOneWidget);
        expect(find.text('Contraseña'), findsOneWidget);

        await tester.tap(find.text('ENTRAR'));
        await tester.pump();
        expect(find.text('Escribe tu nombre de usuario.'), findsOneWidget);

        await tester.enterText(find.byType(TextField).first, 'profe');
        await tester.pump(const Duration(milliseconds: 400));

        // Credenciales incorrectas -> mensaje accesible
        repo.errorLogin = const CredencialesInvalidasException();
        await tester.enterText(find.byType(TextField).last, 'mal');
        await tester.tap(find.text('ENTRAR'));
        await tester.pumpAndSettle();
        expect(
          find.text('Nombre de usuario o contraseña incorrectos.'),
          findsOneWidget,
        );

        // Adaptacion movil / ventana compacta con acceso valido
        await montar(const Size(540, 860));
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const Key('login_boton_manual')));
        await tester.pumpAndSettle();

        repo.errorLogin = null;
        await tester.enterText(find.byType(TextField).first, 'profe');
        await tester.pump(const Duration(milliseconds: 400));
        await tester.enterText(find.byType(TextField).last, 'ok1234');
        await tester.tap(find.text('ENTRAR'));
        await tester.pumpAndSettle();

        expect(repo.ultimoUsuario, 'profe');
        expect(repo.ultimoPassword, 'ok1234');
      },
    );
  });
}
