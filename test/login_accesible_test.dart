import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:manu/core/app_theme.dart';
import 'package:manu/data/audio_service.dart';
import 'package:manu/data/auth_repository.dart';
import 'package:manu/models/avatar_animal.dart';
import 'package:manu/models/perfil_acceso.dart';
import 'package:manu/models/pictograma_clave.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/viewmodels/auth_view_model.dart';
import 'package:manu/views/login_page.dart';

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository(this._perfiles);

  final List<PerfilAcceso> _perfiles;
  String? ultimoUsuarioLogin;
  String? ultimoPasswordLogin;
  bool fallarLogin = false;

  @override
  Future<List<PerfilAcceso>> listarPerfilesAlumnos() async {
    final lista = _perfiles.where((p) => p.estaActivo).toList()
      ..sort((a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()));
    return lista;
  }

  @override
  Future<ModoLogin> consultarModoLogin(String nombreUsuario) async {
    for (final p in _perfiles) {
      if (p.nombreUsuario == nombreUsuario.trim().toLowerCase()) {
        return p.modoLogin;
      }
    }
    return ModoLogin.texto;
  }

  @override
  Future<Usuario> iniciarSesion(String nombreUsuario, String password) async {
    ultimoUsuarioLogin = nombreUsuario;
    ultimoPasswordLogin = password;
    if (fallarLogin) {
      throw const CredencialesInvalidasException();
    }
    return Usuario(
      id: 'u_1',
      nombreUsuario: nombreUsuario,
      nombre: nombreUsuario,
      rol: RolUsuario.alumno,
      modoLogin: ModoLogin.pictogramas,
    );
  }

  @override
  Future<Usuario?> restaurarSesion() async => null;
}

class _FakeAudioService extends AudioService {
  final List<String> textosLeidos = [];

  @override
  Future<void> leerTexto(String texto) async {
    textosLeidos.add(texto);
  }
}

List<PerfilAcceso> _generarAlumnos(int cantidad) {
  return List.generate(cantidad, (i) {
    final numero = (i + 1).toString().padLeft(2, '0');
    final animal = AvatarAnimal.todos[i % AvatarAnimal.todos.length];
    return PerfilAcceso(
      id: 'alum_$numero',
      nombreUsuario: 'alumno$numero',
      nombre: 'Alumno $numero',
      fotoUrl: animal.valor,
      modoLogin: ModoLogin.pictogramas,
      rol: RolUsuario.alumno,
      estado: EstadoCuenta.activa,
    );
  });
}

Widget _envolver({
  required _FakeAuthRepository repo,
  _FakeAudioService? audio,
}) {
  return ChangeNotifierProvider<AuthViewModel>(
    create: (_) => AuthViewModel(repo),
    child: MaterialApp(
      theme: AppTheme.light,
      home: LoginPage(authRepository: repo, audioService: audio),
    ),
  );
}

void main() {
  group('PerfilAcceso', () {
    test('serializa y filtra solo alumnos y exalumnos activos', () {
      const alumno = Usuario(
        id: 'a1',
        nombreUsuario: 'lucia',
        nombre: 'Lucía',
        rol: RolUsuario.alumno,
        fotoUrl: 'avatar:gato',
        modoLogin: ModoLogin.pictogramas,
      );
      final perfil = PerfilAcceso.fromUsuario(alumno);
      final mapa = perfil.toMap();
      final leido = PerfilAcceso.fromMap('a1', mapa);

      expect(leido.id, 'a1');
      expect(leido.nombreUsuario, 'lucia');
      expect(leido.nombre, 'Lucía');
      expect(leido.fotoUrl, 'avatar:gato');
      expect(leido.modoLogin, ModoLogin.pictogramas);
      expect(leido.estaActivo, isTrue);

      final suspendido = PerfilAcceso.fromMap('a2', {
        ...mapa,
        'estado': EstadoCuenta.suspendida.name,
      });
      expect(suspendido.estaActivo, isFalse);

      final profesor = PerfilAcceso.fromMap('p1', {
        ...mapa,
        'rol': RolUsuario.profesor.name,
      });
      expect(profesor.estaActivo, isFalse);

      final exalumno = PerfilAcceso.fromMap('e1', {
        ...mapa,
        'rol': RolUsuario.exalumno.name,
      });
      expect(exalumno.estaActivo, isTrue);
    });
  });

  group('LoginPage accesible con avatares', () {
    testWidgets('muestra avatares sin scroll cuando caben en pantalla', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final repo = _FakeAuthRepository(_generarAlumnos(4));
      await tester.pumpWidget(_envolver(repo: repo));
      await tester.pumpAndSettle();

      expect(find.text('¿Quién eres? Pulsa tu avatar'), findsOneWidget);
      expect(find.text('Alumno 01'), findsOneWidget);
      expect(find.text('Alumno 04'), findsOneWidget);
      expect(find.byType(Scrollable), findsNothing);
      expect(find.byKey(const Key('login_flecha_siguiente')), findsNothing);
    });

    testWidgets(
      'pagina con flechas accesibles y sin scroll cuando hay muchos alumnos',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final repo = _FakeAuthRepository(_generarAlumnos(16));
        await tester.pumpWidget(_envolver(repo: repo));
        await tester.pumpAndSettle();

        expect(find.byType(Scrollable), findsNothing);
        expect(find.text('Alumno 01'), findsOneWidget);
        expect(find.text('Alumno 16'), findsNothing);
        expect(find.text('1 / 2'), findsOneWidget);

        await tester.tap(find.byKey(const Key('login_flecha_siguiente')));
        await tester.pumpAndSettle();

        expect(find.text('2 / 2'), findsOneWidget);
        expect(find.text('Alumno 16'), findsOneWidget);
        expect(find.text('Alumno 01'), findsNothing);

        await tester.tap(find.byKey(const Key('login_flecha_anterior')));
        await tester.pumpAndSettle();

        expect(find.text('1 / 2'), findsOneWidget);
        expect(find.text('Alumno 01'), findsOneWidget);
      },
    );

    testWidgets('no desborda ni usa scroll en ventana compacta (800x600)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final repo = _FakeAuthRepository(_generarAlumnos(14));
      await tester.pumpWidget(_envolver(repo: repo));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(Scrollable), findsNothing);
      expect(find.byKey(const Key('login_flecha_siguiente')), findsOneWidget);

      await tester.tap(find.text('Alumno 01'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(SingleChildScrollView), findsNothing);
    });

    testWidgets(
      'al elegir avatar con pictogramas permite introducir clave de 4 pictogramas y entrar',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final repo = _FakeAuthRepository([
          const PerfilAcceso(
            id: 'a1',
            nombreUsuario: 'mateo',
            nombre: 'Mateo',
            fotoUrl: 'avatar:leon',
            modoLogin: ModoLogin.pictogramas,
            rol: RolUsuario.alumno,
          ),
        ]);
        final audio = _FakeAudioService();

        await tester.pumpWidget(_envolver(repo: repo, audio: audio));
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Escuchar ayuda'));
        expect(audio.textosLeidos, isNotEmpty);

        // Seleccionar el avatar de Mateo
        await tester.tap(find.text('Mateo'));
        await tester.pumpAndSettle();

        expect(find.text('Mateo'), findsOneWidget);
        expect(find.text('Elige tus 4 pictogramas secretos'), findsOneWidget);
        expect(find.byType(SingleChildScrollView), findsNothing);

        // Si intenta entrar sin 4 pictogramas, muestra aviso
        await tester.tap(find.byKey(const Key('login_boton_entrar')));
        await tester.pumpAndSettle();
        expect(find.text('Pulsa 4 pictogramas para entrar.'), findsOneWidget);
        expect(repo.ultimoUsuarioLogin, isNull);

        // Pulsar 4 pictogramas: Sol, Casa, Perro, Estrella
        await tester.tap(find.text('Sol'));
        await tester.pump();
        await tester.tap(find.text('Casa'));
        await tester.pump();
        await tester.tap(find.text('Perro'));
        await tester.pump();
        await tester.tap(find.text('Estrella'));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('login_boton_entrar')));
        await tester.pumpAndSettle();

        expect(repo.ultimoUsuarioLogin, 'mateo');
        expect(repo.ultimoPasswordLogin, 'picto_sol_casa_perro_estrella');
      },
    );

    testWidgets(
      'permite volver a elegir otro avatar y cambiar al acceso manual para adultos',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final repo = _FakeAuthRepository(_generarAlumnos(2));
        await tester.pumpWidget(_envolver(repo: repo));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Alumno 01'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('login_volver_avatares')), findsOneWidget);

        await tester.tap(find.byKey(const Key('login_volver_avatares')));
        await tester.pumpAndSettle();
        expect(find.text('¿Quién eres? Pulsa tu avatar'), findsOneWidget);

        await tester.tap(find.byKey(const Key('login_boton_manual')));
        await tester.pumpAndSettle();
        expect(find.text('Nombre de usuario'), findsOneWidget);

        await tester.tap(find.byKey(const Key('login_volver_desde_manual')));
        await tester.pumpAndSettle();
        expect(find.text('¿Quién eres? Pulsa tu avatar'), findsOneWidget);
      },
    );
  });
}
