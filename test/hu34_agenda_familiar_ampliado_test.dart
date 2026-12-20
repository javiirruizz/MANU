import 'package:flutter_test/flutter_test.dart';
import 'package:manu/core/app_theme.dart';
import 'package:manu/data/auth_repository.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/viewmodels/auth_view_model.dart';
import 'package:manu/views/familiar/agenda_familiar_page.dart';
import 'package:manu/views/familiar/buzon_familiar_page.dart';
import 'package:manu/views/familiar/familiar_home_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository(this.sesion);
  final Usuario sesion;

  @override
  Future<Usuario?> restaurarSesion() async => sesion;
}

String _formatearFecha(DateTime f) =>
    '${f.day.toString().padLeft(2, '0')}/${f.month.toString().padLeft(2, '0')}/${f.year}';

void main() {
  const familiarUnHijo = Usuario(
    id: 'fam_1',
    nombreUsuario: 'fam.uno',
    nombre: 'Ana Familiar',
    rol: RolUsuario.familiar,
    alumnoIds: ['alum_1'],
  );

  const familiarDosHijos = Usuario(
    id: 'fam_2',
    nombreUsuario: 'fam.dos',
    nombre: 'Luis Familiar',
    rol: RolUsuario.familiar,
    alumnoIds: ['alum_1', 'alum_2'],
  );

  const familiarIdDesconocido = Usuario(
    id: 'fam_3',
    nombreUsuario: 'fam.desconocido',
    nombre: 'Marta Familiar',
    rol: RolUsuario.familiar,
    alumnoIds: ['alum_inexistente'],
  );

  void configurarPantalla(WidgetTester tester) {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  Widget envolver(Usuario sesion, Widget child) {
    final auth = AuthViewModel(_FakeAuthRepository(sesion));
    return ChangeNotifierProvider<AuthViewModel>.value(
      value: auth,
      child: MaterialApp(
        locale: const Locale('es', 'ES'),
        supportedLocales: const [Locale('es', 'ES')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: AppTheme.build(tema: TemaColor.azul),
        home: child,
      ),
    );
  }

  group('HU 34 - Modelo Tarea para tareas domésticas', () {
    test(
      'preserva aula Casa, autor familiar, alumnos y serialización fromMap/toMap',
      () {
        final fecha = DateTime(2026, 11, 20);
        final inicio = DateTime(2026, 11, 20, 17, 0);
        final fin = DateTime(2026, 11, 20, 17, 30);

        final tareaCasa = Tarea(
          id: 't_casa_1',
          nombre: 'Lavarse los dientes',
          descripcion: 'Después de merendar',
          fecha: fecha,
          horario: 'tarde',
          horaInicio: inicio,
          horaFinal: fin,
          aulaId: 'Casa',
          creadaPor: familiarUnHijo.id,
          alumnoIds: const ['alum_1'],
        );

        expect(tareaCasa.aulaId, 'Casa');
        expect(tareaCasa.creadaPor, 'fam_1');
        expect(tareaCasa.puedeParticipar('alum_1'), isTrue);
        expect(tareaCasa.puedeParticipar('alum_2'), isFalse);
        expect(Tarea.esFueraHorarioEscolar(inicio, fin), isTrue);

        final restaurada = Tarea.fromMap('t_casa_1', tareaCasa.toMap());
        expect(restaurada.nombre, 'Lavarse los dientes');
        expect(restaurada.descripcion, 'Después de merendar');
        expect(restaurada.aulaId, 'Casa');
        expect(restaurada.creadaPor, 'fam_1');
        expect(restaurada.horario, 'tarde');
        expect(restaurada.alumnoIds, ['alum_1']);

        final editada = restaurada.copyWith(
          nombre: 'Recoger la habitación',
          horario: 'mañana',
          horaInicio: DateTime(2026, 11, 20, 9, 0),
          horaFinal: DateTime(2026, 11, 20, 9, 20),
        );
        expect(editada.nombre, 'Recoger la habitación');
        expect(editada.horario, 'mañana');
        expect(editada.creadaPor, 'fam_1');
        expect(editada.aulaId, 'Casa');
      },
    );
  });

  group('HU 34 - Acceso desde FamiliarHomePage', () {
    testWidgets(
      'muestra Agenda bajo Mi hijo o hija y navega a AgendaFamiliarPage y BuzonFamiliarPage',
      (tester) async {
        configurarPantalla(tester);

        await tester.pumpWidget(
          envolver(familiarUnHijo, const FamiliarHomePage()),
        );
        await tester.pumpAndSettle();

        expect(find.text('Panel familiar'), findsOneWidget);
        expect(find.text('Agenda'), findsOneWidget);
        expect(find.text('Avisos'), findsOneWidget);

        await tester.tap(find.text('Agenda'));
        await tester.pumpAndSettle();
        expect(find.byType(AgendaFamiliarPage), findsOneWidget);

        await tester.tap(find.byTooltip('Atrás'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Avisos'));
        await tester.pumpAndSettle();
        expect(find.byType(BuzonFamiliarPage), findsOneWidget);
      },
    );
  });

  group('HU 34 - AgendaFamiliarPage (selectores, fecha y validaciones)', () {
    testWidgets(
      'si el ID vinculado no existe en el catálogo muestra aviso sin alumnos y oculta FAB',
      (tester) async {
        configurarPantalla(tester);

        await tester.pumpWidget(
          envolver(familiarIdDesconocido, const AgendaFamiliarPage()),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('No tienes ningún alumno asignado a tu cuenta.'),
          findsOneWidget,
        );
        expect(find.text('Añadir tarea en casa'), findsNothing);
      },
    );

    testWidgets(
      'con un solo alumno muestra su nombre fijo sin desplegable y estado vacío del día',
      (tester) async {
        configurarPantalla(tester);

        await tester.pumpWidget(
          envolver(familiarUnHijo, const AgendaFamiliarPage()),
        );
        await tester.pumpAndSettle();

        expect(find.text('Agenda de'), findsOneWidget);
        expect(find.text('Usuario Alumno 1'), findsOneWidget);
        expect(find.byType(DropdownButton<String>), findsNothing);
        expect(
          find.text('No hay actividades programadas para este día.'),
          findsOneWidget,
        );
        expect(find.text('Añadir tarea en casa'), findsOneWidget);
      },
    );

    testWidgets(
      'con varios alumnos vinculados muestra desplegable y permite cambiar de hijo',
      (tester) async {
        configurarPantalla(tester);

        await tester.pumpWidget(
          envolver(familiarDosHijos, const AgendaFamiliarPage()),
        );
        await tester.pumpAndSettle();

        expect(find.byType(DropdownButton<String>), findsOneWidget);
        expect(find.text('Usuario Alumno 1'), findsOneWidget);

        await tester.tap(find.byType(DropdownButton<String>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Usuario Alumno 2').last);
        await tester.pumpAndSettle();

        expect(find.text('Usuario Alumno 2'), findsOneWidget);
        expect(find.text('Añadir tarea en casa'), findsOneWidget);
      },
    );

    testWidgets(
      'navega entre días con botones anterior/siguiente y abre el selector de fecha',
      (tester) async {
        configurarPantalla(tester);
        final hoy = DateTime.now();
        final ayer = hoy.subtract(const Duration(days: 1));
        final manana = hoy.add(const Duration(days: 1));

        await tester.pumpWidget(
          envolver(familiarUnHijo, const AgendaFamiliarPage()),
        );
        await tester.pumpAndSettle();

        expect(find.text(_formatearFecha(hoy)), findsOneWidget);

        await tester.tap(find.byTooltip('Día siguiente'));
        await tester.pumpAndSettle();
        expect(find.text(_formatearFecha(manana)), findsOneWidget);

        await tester.tap(find.byTooltip('Día anterior'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Día anterior'));
        await tester.pumpAndSettle();
        expect(find.text(_formatearFecha(ayer)), findsOneWidget);

        // Abrir el calendario y cancelar mantiene la fecha mostrada
        await tester.tap(find.text(_formatearFecha(ayer)));
        await tester.pumpAndSettle();
        expect(find.text('¿Qué día?'), findsOneWidget);
        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
        expect(find.text(_formatearFecha(ayer)), findsOneWidget);
      },
    );

    testWidgets(
      'diálogo de nueva tarea muestra sugerencias, horarios y no guarda con nombre vacío',
      (tester) async {
        configurarPantalla(tester);

        await tester.pumpWidget(
          envolver(familiarUnHijo, const AgendaFamiliarPage()),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Añadir tarea en casa'));
        await tester.pumpAndSettle();

        expect(find.text('Nueva tarea doméstica / en casa'), findsOneWidget);
        for (final sugerencia in [
          'Hacer la cama',
          'Lavarse los dientes',
          'Preparar la mochila',
          'Recoger la habitación',
        ]) {
          expect(find.text(sugerencia), findsOneWidget);
        }
        expect(find.text('17:00'), findsOneWidget);
        expect(find.text('17:30'), findsOneWidget);

        // Nombre vacío o solo espacios: no se cierra ni muestra éxito
        await tester.enterText(
          find.widgetWithText(TextField, 'Nombre de la tarea *'),
          '   ',
        );
        await tester.tap(find.text('Crear tarea'));
        await tester.pump();
        expect(find.text('Nueva tarea doméstica / en casa'), findsOneWidget);
        expect(
          find.text('Tarea doméstica añadida a la agenda.'),
          findsNothing,
        );

        // Pulsar una sugerencia rellena el campo
        await tester.tap(find.text('Preparar la mochila'));
        await tester.pump();
        final campo = tester.widget<TextField>(
          find.widgetWithText(TextField, 'Nombre de la tarea *'),
        );
        expect(campo.controller?.text, 'Preparar la mochila');
      },
    );

    testWidgets(
      'cancelar el diálogo de nueva tarea lo cierra sin mostrar confirmación',
      (tester) async {
        configurarPantalla(tester);

        await tester.pumpWidget(
          envolver(familiarUnHijo, const AgendaFamiliarPage()),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Añadir tarea en casa'));
        await tester.pumpAndSettle();
        expect(find.text('Nueva tarea doméstica / en casa'), findsOneWidget);

        await tester.tap(find.text('Cancelar'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Nueva tarea doméstica / en casa'), findsNothing);
        expect(
          find.text('Tarea doméstica añadida a la agenda.'),
          findsNothing,
        );
      },
    );

    testWidgets(
      'abre el selector de hora de fin en formato 24h y al cancelar conserva 17:30',
      (tester) async {
        configurarPantalla(tester);

        await tester.pumpWidget(
          envolver(familiarUnHijo, const AgendaFamiliarPage()),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Añadir tarea en casa'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Lavarse los dientes'));
        await tester.pump();

        // Abrir selector de hora de fin (17:30) y comprobar formato 24h sin AM/PM
        await tester.tap(find.text('17:30'));
        await tester.pumpAndSettle();
        expect(find.text('¿A qué hora termina?'), findsOneWidget);
        expect(find.text('AM'), findsNothing);
        expect(find.text('PM'), findsNothing);

        // Cancelar el selector de hora mantiene 17:30
        await tester.tap(find.text('Cancelar').last);
        await tester.pumpAndSettle();
        expect(find.text('17:30'), findsOneWidget);
      },
    );

    testWidgets(
      'permite crear una tarea doméstica desde otra sugerencia (Recoger la habitación)',
      (tester) async {
        configurarPantalla(tester);

        await tester.pumpWidget(
          envolver(familiarUnHijo, const AgendaFamiliarPage()),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Añadir tarea en casa'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Recoger la habitación'));
        await tester.pump();
        await tester.tap(find.text('Crear tarea'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(
          find.text('Tarea doméstica añadida a la agenda.'),
          findsOneWidget,
        );
        expect(find.text('Nueva tarea doméstica / en casa'), findsNothing);
      },
    );
  });
}
