import 'package:flutter_test/flutter_test.dart';
import 'package:manu/data/tarea_repository.dart';
import 'package:manu/models/plan_b.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/models/valoracion.dart';
import 'package:manu/models/valoracion_plan_b.dart';
import 'package:manu/viewmodels/auth_view_model.dart';
import 'package:manu/views/profesor/seguimiento_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Tareas de la semana sin Firebase; apunta las fichas que se guardan.
class _FakeTareaRepository extends TareaRepository {
  _FakeTareaRepository(this.tareas);

  final List<Tarea> tareas;
  final guardadas = <ValoracionPlanB>[];

  @override
  Stream<List<Tarea>> streamTareasAlumnoSemana(
    String alumnoId,
    DateTime lunes,
  ) => Stream.value(tareas);

  @override
  Stream<Map<DateTime, ValoracionTarea>> streamValoracionesDiaSemana(
    String alumnoId,
    DateTime lunes,
  ) => Stream.value(const {});

  @override
  Future<void> guardarValoracionPlanB({
    required String tareaId,
    required String alumnoId,
    required ValoracionPlanB valoracion,
  }) async => guardadas.add(valoracion);
}

class _FakeAuthViewModel extends ChangeNotifier implements AuthViewModel {
  _FakeAuthViewModel(this.usuario);

  @override
  final Usuario? usuario;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final hoy = DateTime.now();
  final dia = DateTime(hoy.year, hoy.month, hoy.day);
  const gimnasio = PlanB(
    id: 'planb_1',
    nombre: 'Juegos en el gimnasio',
    descripcion: '',
  );
  const profesora = Usuario(
    id: 'profe_1',
    nombreUsuario: 'profe1',
    nombre: 'Yaiza',
    rol: RolUsuario.profesor,
  );
  const familiar = Usuario(
    id: 'fam_1',
    nombreUsuario: 'familiar',
    nombre: 'Mateo',
    rol: RolUsuario.familiar,
    alumnoIds: ['alum_1'],
  );

  Tarea recreo({
    EstadoPropuestaPlanB estado = EstadoPropuestaPlanB.aceptado,
    Map<String, Map<String, ValoracionPlanB>> valoraciones = const {},
  }) => Tarea(
    id: 'recreo',
    nombre: 'Recreo en el patio',
    descripcion: '',
    fecha: dia,
    horario: 'mañana',
    horaInicio: dia.add(const Duration(hours: 11)),
    horaFinal: dia.add(const Duration(hours: 11, minutes: 30)),
    aulaId: 'Patio',
    creadaPor: 'profe_1',
    alumnoIds: const ['alum_1'],
    planB: gimnasio,
    planesBPropuestos: {
      'alum_1': PropuestaPlanB(
        incidenciaId: 'manual_1',
        motivo: 'Está lloviendo',
        planB: gimnasio,
        estado: estado,
        fechaPropuesta: dia.add(const Duration(hours: 10)),
      ),
    },
    valoracionesPlanB: valoraciones,
  );

  ValoracionPlanB ficha(int puntuacion, String autorId, String rol) =>
      ValoracionPlanB(
        puntuacion: puntuacion,
        observaciones: 'Se adaptó bien',
        autorId: autorId,
        autorNombre: autorId,
        autorRol: rol,
        planBNombre: 'Juegos en el gimnasio',
        fecha: dia,
      );

  Future<_FakeTareaRepository> montar(
    WidgetTester tester, {
    required Usuario? yo,
    required Tarea tarea,
  }) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = _FakeTareaRepository([tarea]);
    final panel = MaterialApp(
      home: Scaffold(
        body: SeguimientoPage(
          alumnoIds: const ['alum_1'],
          incrustado: true,
          tareaRepository: repo,
        ),
      ),
    );
    await tester.pumpWidget(
      yo == null
          ? panel
          : ChangeNotifierProvider<AuthViewModel>(
              create: (_) => _FakeAuthViewModel(yo),
              child: panel,
            ),
    );
    await tester.pumpAndSettle();
    return repo;
  }

  group('HU 28 - Calificación de la efectividad del Plan B', () {
    test('las fichas se leen de la tarea pero no se pisan al editarla', () {
      final mapa = recreo().toMap();
      expect(mapa.containsKey('valoracionesPlanB'), isFalse);

      mapa['valoracionesPlanB'] = {
        'profe_1': {'alum_1': ficha(4, 'profe_1', 'profesor').toMap()},
        'fam_1': {'alum_1': ficha(2, 'fam_1', 'familiar').toMap()},
      };
      final leida = Tarea.fromMap('recreo', mapa);
      expect(leida.valoracionesPlanBDe('alum_1').length, 2);
      expect(leida.valoracionPlanBDe('fam_1', 'alum_1')?.puntuacion, 2);
      expect(leida.mediaValoracionesPlanB, 3);
    });

    testWidgets('el tutor ve el Plan B en el resumen diario y lo valora', (
      tester,
    ) async {
      final repo = await montar(tester, yo: profesora, tarea: recreo());

      expect(find.text('Plan B: Juegos en el gimnasio'), findsOneWidget);
      await tester.tap(find.text('Valorar Plan B'));
      await tester.pumpAndSettle();

      // La ficha de evaluación
      expect(find.textContaining('hizo «Juegos en el gimnasio»'), findsOne);
      expect(find.text('Motivo: Está lloviendo'), findsOneWidget);

      await tester.tap(find.byTooltip('Funcionó bien'));
      await tester.pump();
      await tester.enterText(
        find.byType(TextField).last,
        'Al principio protestó, pero luego jugó tranquilo',
      );
      await tester.tap(find.text('Guardar valoración'));
      await tester.pumpAndSettle();

      expect(repo.guardadas.single.puntuacion, 4);
      expect(repo.guardadas.single.autorRol, 'profesor');
      expect(
        repo.guardadas.single.observaciones,
        'Al principio protestó, pero luego jugó tranquilo',
      );
    });

    testWidgets('la familia también valora y ve lo que puso el tutor', (
      tester,
    ) async {
      final repo = await montar(
        tester,
        yo: familiar,
        tarea: recreo(
          valoraciones: {
            'profe_1': {'alum_1': ficha(5, 'profe_1', 'profesor')},
          },
        ),
      );

      // Con una ficha ya hecha, el botón enseña la media
      await tester.tap(find.text('5,0 · 1 valoración'));
      await tester.pumpAndSettle();
      expect(find.text('Lo que han valorado otros'), findsOneWidget);
      expect(find.text('profe_1 · Colegio'), findsOneWidget);

      await tester.tap(find.byTooltip('Regular'));
      await tester.pump();
      await tester.tap(find.text('Guardar valoración'));
      await tester.pumpAndSettle();

      expect(repo.guardadas.single.puntuacion, 3);
      expect(repo.guardadas.single.autorRol, 'familiar');
    });

    testWidgets('si el Plan B aún no se ha aceptado no se puede valorar', (
      tester,
    ) async {
      await montar(
        tester,
        yo: profesora,
        tarea: recreo(estado: EstadoPropuestaPlanB.propuesto),
      );
      expect(
        find.text('Plan B: Juegos en el gimnasio (sin aceptar)'),
        findsOneWidget,
      );
      expect(find.text('Valorar Plan B'), findsNothing);
    });

    testWidgets('sin poner puntuación no se puede guardar', (tester) async {
      await montar(tester, yo: profesora, tarea: recreo());
      await tester.tap(find.text('Valorar Plan B'));
      await tester.pumpAndSettle();

      final guardar = tester.widget<ButtonStyleButton>(
        find.ancestor(
          of: find.text('Guardar valoración'),
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        ),
      );
      expect(guardar.onPressed, isNull);
    });
  });
}
