import 'package:flutter_test/flutter_test.dart';
import 'package:manu/core/app_theme.dart';
import 'package:manu/data/auth_repository.dart';
import 'package:manu/data/usuario_repository.dart';
import 'package:manu/models/avatar_animal.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/viewmodels/auth_view_model.dart';
import 'package:manu/views/widgets/avatar_usuario.dart';
import 'package:manu/views/widgets/perfil_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository(this.sesion);
  final Usuario sesion;

  @override
  Future<Usuario?> restaurarSesion() async => sesion;
}

void main() {
  const alumno = Usuario(
    id: 'alum_hu06',
    nombreUsuario: 'sofia.hu06',
    nombre: 'Sofía Martínez',
    rol: RolUsuario.alumno,
  );

  group('HU 06 - Avatares de animal y repositorio', () {
    test('AvatarAnimal contiene 12 avatares y resuelve valores válidos', () {
      expect(AvatarAnimal.todos.length, 12);

      const perro = AvatarAnimal.todos;
      expect(perro.first.valor, 'avatar:perro');

      final encontrado = AvatarAnimal.desde('avatar:gato');
      expect(encontrado, isNotNull);
      expect(encontrado!.nombre, 'Gato');
      expect(encontrado.dibujo, '🐱');

      expect(AvatarAnimal.desde('avatar:desconocido'), isNull);
      expect(AvatarAnimal.desde('https://ejemplo.com/foto.png'), isNull);
      expect(AvatarAnimal.desde(null), isNull);
    });

    test(
      'UsuarioRepository.actualizarFotoPerfil no falla sin Firebase y AuthViewModel actualiza la foto local',
      () async {
        final usuarioRepo = UsuarioRepository();
        await expectLater(
          usuarioRepo.actualizarFotoPerfil(alumno.id, 'avatar:panda'),
          completes,
        );

        final auth = AuthViewModel(_FakeAuthRepository(alumno));
        await Future<void>.delayed(Duration.zero);

        var notificaciones = 0;
        auth.addListener(() => notificaciones++);

        auth.actualizarFotoLocal('avatar:panda');
        expect(auth.usuario?.fotoUrl, 'avatar:panda');
        expect(notificaciones, 1);

        // El método notifica en cada actualización explícita de la foto
        auth.actualizarFotoLocal('avatar:panda');
        expect(notificaciones, 2);
      },
    );
  });

  group('HU 06 - AvatarUsuario y diálogo de perfil', () {
    testWidgets(
      'AvatarUsuario muestra DibujoAnimal cuando hay avatar o inicial si no hay foto',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: const Scaffold(
              body: Column(
                children: [
                  AvatarUsuario(nombre: 'Sofía', fotoUrl: 'avatar:koala'),
                  AvatarUsuario(nombre: 'mateo'),
                ],
              ),
            ),
          ),
        );

        expect(find.byType(DibujoAnimal), findsOneWidget);
        expect(find.text('🐨'), findsOneWidget);
        expect(find.text('M'), findsOneWidget);
      },
    );

    testWidgets(
      'mostrarPerfil permite elegir un avatar animal y actualiza AuthViewModel',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final auth = AuthViewModel(_FakeAuthRepository(alumno));
        await tester.pumpWidget(
          ChangeNotifierProvider<AuthViewModel>.value(
            value: auth,
            child: MaterialApp(
              theme: AppTheme.build(tema: TemaColor.azul),
              home: Scaffold(
                body: Builder(
                  builder: (context) => ElevatedButton(
                    onPressed: () => mostrarPerfil(context),
                    child: const Text('Abrir perfil'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        await tester.tap(find.text('Abrir perfil'));
        await tester.pump();

        expect(find.text('Elige tu animal'), findsOneWidget);
        expect(find.text('Sofía Martínez'), findsOneWidget);

        await tester.tap(find.byTooltip('Perro'));
        await tester.pump();
        await tester.pump();

        expect(auth.usuario?.fotoUrl, 'avatar:perro');
        expect(find.text('¡Foto actualizada!'), findsOneWidget);
      },
    );
  });
}
