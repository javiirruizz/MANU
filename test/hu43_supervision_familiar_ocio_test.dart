import 'package:flutter_test/flutter_test.dart';
import 'package:manu/core/app_theme.dart';
import 'package:manu/data/auth_repository.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/viewmodels/auth_view_model.dart';
import 'package:manu/views/familiar/familiar_home_page.dart';
import 'package:manu/views/familiar/supervision_ocio_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository(this.sesion);
  final Usuario sesion;

  @override
  Future<Usuario?> restaurarSesion() async => sesion;
}

void main() {
  const familiarSinAlumnos = Usuario(
    id: 'fam_0',
    nombreUsuario: 'fam.sin',
    nombre: 'Rosa Madre',
    rol: RolUsuario.familiar,
  );

  const familiarVinculado = Usuario(
    id: 'fam_1',
    nombreUsuario: 'fam.1',
    nombre: 'Ana Familiar',
    rol: RolUsuario.familiar,
    alumnoIds: ['alum_1'],
  );

  group('HU 43 - Supervisión familiar del ocio en modo solo lectura', () {
    testWidgets(
      'FamiliarHomePage ofrece acceso directo a Supervisión de Ocio y navega a SupervisionOcioPage',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final auth = AuthViewModel(_FakeAuthRepository(familiarVinculado));

        await tester.pumpWidget(
          ChangeNotifierProvider<AuthViewModel>.value(
            value: auth,
            child: MaterialApp(
              theme: AppTheme.build(tema: TemaColor.azul),
              home: const FamiliarHomePage(),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Supervisión de Ocio'), findsOneWidget);
        await tester.tap(find.text('Supervisión de Ocio'));
        await tester.pump();
        await tester.pump();
        await tester.pump();

        expect(find.byType(SupervisionOcioPage), findsOneWidget);
      },
    );

    testWidgets(
      'SupervisionOcioPage avisa si no hay alumnos asignados al familiar',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final auth = AuthViewModel(_FakeAuthRepository(familiarSinAlumnos));

        await tester.pumpWidget(
          ChangeNotifierProvider<AuthViewModel>.value(
            value: auth,
            child: MaterialApp(
              theme: AppTheme.build(tema: TemaColor.azul),
              home: const SupervisionOcioPage(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        expect(
          find.text('No tienes ningún alumno asignado a tu cuenta.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'SupervisionOcioPage muestra banner de solo lectura, red de amigos, chips y ningún botón de edición',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final auth = AuthViewModel(_FakeAuthRepository(familiarVinculado));

        await tester.pumpWidget(
          ChangeNotifierProvider<AuthViewModel>.value(
            value: auth,
            child: MaterialApp(
              theme: AppTheme.build(tema: TemaColor.azul),
              home: const SupervisionOcioPage(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();
        await tester.pump();

        expect(
          find.text(
            'Vista de solo lectura: puedes consultar la red de amigos aprobados '
            'y sus experiencias de ocio sin alterar la agenda del alumno.',
          ),
          findsOneWidget,
        );
        expect(find.text('Red de amigos aprobados'), findsOneWidget);
        expect(find.text('Planes de ocio y emociones'), findsOneWidget);
        expect(find.text('Solo ocio'), findsOneWidget);
        expect(find.text('Todas recientes'), findsOneWidget);

        // Cambiar de filtro funciona sin errores y sigue siendo de solo lectura
        await tester.tap(find.text('Todas recientes'));
        await tester.pump();

        expect(find.byType(FloatingActionButton), findsNothing);
        expect(find.byIcon(Icons.delete_outline), findsNothing);
        expect(find.byIcon(Icons.edit), findsNothing);
      },
    );
  });
}
