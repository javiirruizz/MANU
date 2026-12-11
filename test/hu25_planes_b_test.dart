import 'package:flutter_test/flutter_test.dart';
import 'package:manu/models/plan_b.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/views/profesor/gestor_tareas_page.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const alumno = Usuario(
    id: 'alum_1',
    nombreUsuario: 'alumno1',
    nombre: 'Usuario Alumno 1',
    rol: RolUsuario.alumno,
  );
  const gimnasio = PlanB(
    id: 'planb_1',
    nombre: 'Juegos en el gimnasio',
    descripcion: 'Jugamos con pelotas en el gimnasio',
    pictogramaConsulta: 'Juegos en el gimnasio',
  );

  Tarea recreo({PlanB? planB, Map<String, PropuestaPlanB>? propuestas}) =>
      Tarea(
        id: 'recreo',
        nombre: 'Recreo en el patio',
        descripcion: '',
        fecha: DateTime(2026, 12, 11),
        horario: 'mañana',
        horaInicio: DateTime(2026, 12, 11, 11),
        horaFinal: DateTime(2026, 12, 11, 11, 30),
        aulaId: 'Patio',
        creadaPor: 'profe_1',
        alumnoIds: const ['alum_1'],
        planB: planB,
        planesBPropuestos: propuestas ?? const {},
      );

  Future<void> pantallaGrande(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1800, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  group('HU 25 - Programación de Planes B preventivos', () {
    test('el Plan B se guarda en la tarea y se puede quitar', () {
      final mapa = recreo(planB: gimnasio).toMap();
      final leida = Tarea.fromMap('recreo', mapa);
      expect(leida.planB?.nombre, 'Juegos en el gimnasio');

      // Sin Plan B se manda null, que lo borra de Firestore al editar
      final sinPlan = recreo().toMap();
      expect(sinPlan.containsKey('planB'), isTrue);
      expect(sinPlan['planB'], isNull);
    });

    testWidgets('el profesor asocia un Plan B al crear la tarea', (
      tester,
    ) async {
      await pantallaGrande(tester);
      Tarea? guardada;
      await tester.pumpWidget(
        MaterialApp(
          home: GestorTareasPage(
            alumnos: const [alumno],
            fechaSeleccionada: DateTime(2026, 12, 11),
            onGuardarTarea: (t, _, _) async => guardada = t,
          ),
        ),
      );

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nombre de la tarea *'),
        'Recreo en el patio',
      );
      await tester.tap(find.text('Selecciona al Alumno *'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Usuario Alumno 1').last);
      await tester.pumpAndSettle();

      final campoPlan = find.widgetWithText(
        TextFormField,
        'Actividad alternativa',
      );
      await tester.ensureVisible(campoPlan);
      await tester.enterText(campoPlan, 'Juegos en el gimnasio');

      await tester.ensureVisible(find.text('Asignar Tarea'));
      await tester.tap(find.text('Asignar Tarea'));
      await tester.pumpAndSettle();

      expect(guardada?.planB?.nombre, 'Juegos en el gimnasio');
      // El dibujo se busca solo a partir del nombre
      expect(guardada?.planB?.pictogramaConsulta, 'Juegos en el gimnasio');
    });

    testWidgets('el profesor activa a mano el Plan B con un motivo', (
      tester,
    ) async {
      await pantallaGrande(tester);
      Tarea? activada;
      String? motivo;
      await tester.pumpWidget(
        MaterialApp(
          home: GestorTareasPage(
            alumnos: const [alumno],
            tareas: [recreo(planB: gimnasio)],
            fechaSeleccionada: DateTime(2026, 12, 11),
            onActivarPlanB: (t, m, _) async {
              activada = t;
              motivo = m;
              return true;
            },
          ),
        ),
      );
      await tester.pump();

      expect(find.textContaining('Plan B: Juegos en el gimnasio'), findsOne);
      await tester.tap(find.byTooltip('Activar Plan B'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Está lloviendo'));
      await tester.pump();
      await tester.tap(find.text('Activar'));
      await tester.pumpAndSettle();

      expect(activada?.id, 'recreo');
      expect(motivo, 'Está lloviendo');
      expect(find.text('Plan B enviado a los alumnos de la tarea.'), findsOne);
    });

    testWidgets('si ya está activo, el botón lo desactiva', (tester) async {
      await pantallaGrande(tester);
      var desactivada = false;
      await tester.pumpWidget(
        MaterialApp(
          home: GestorTareasPage(
            alumnos: const [alumno],
            tareas: [
              recreo(
                planB: gimnasio,
                propuestas: {
                  'alum_1': PropuestaPlanB(
                    incidenciaId: 'manual_1',
                    motivo: 'Está lloviendo',
                    planB: gimnasio,
                    fechaPropuesta: DateTime(2026, 12, 11, 10),
                  ),
                },
              ),
            ],
            fechaSeleccionada: DateTime(2026, 12, 11),
            onDesactivarPlanB: (_) async => desactivada = true,
          ),
        ),
      );
      await tester.pump();

      expect(find.textContaining('Activo: 0 de 1'), findsOne);
      await tester.tap(find.byTooltip('Desactivar Plan B'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Desactivar'));
      await tester.pumpAndSettle();

      expect(desactivada, isTrue);
    });

    test('al aceptarlo, la alternativa sustituye a la tarea en su agenda', () {
      final propuesta = PropuestaPlanB(
        incidenciaId: 'manual_1',
        motivo: 'Está lloviendo',
        planB: gimnasio,
        fechaPropuesta: DateTime(2026, 12, 11, 10),
      );
      final propuesta1 = recreo(
        planB: gimnasio,
        propuestas: {'alum_1': propuesta},
      );
      // Primero se le propone (la ventana de la HU 27)...
      expect(propuesta1.tienePlanBPropuestoPara('alum_1'), isTrue);
      expect(propuesta1.paraAlumno('alum_1').nombre, 'Recreo en el patio');

      // ...y al aceptarla, en su agenda aparece el Plan B
      final aceptada = recreo(
        planB: gimnasio,
        propuestas: {
          'alum_1': propuesta.copyWith(estado: EstadoPropuestaPlanB.aceptado),
        },
      );
      expect(aceptada.paraAlumno('alum_1').nombre, 'Juegos en el gimnasio');
    });
  });
}
