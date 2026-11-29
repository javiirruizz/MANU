import 'package:flutter_test/flutter_test.dart';
import 'package:manu/data/tarea_repository.dart';
import 'package:manu/models/paso.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/models/valoracion.dart';
import 'package:manu/views/familiar/progreso_familiar_page.dart';
import 'package:manu/views/profesor/seguimiento_page.dart';
import 'package:material_ui/material_ui.dart';

/// Tareas de la semana sin Firebase.
class _FakeTareaRepository extends TareaRepository {
  _FakeTareaRepository(this.tareas);

  final List<Tarea> tareas;

  @override
  Stream<List<Tarea>> streamTareasAlumnoSemana(
    String alumnoId,
    DateTime lunes,
  ) => Stream.value(
    tareas.where((t) => t.alumnoIds.contains(alumnoId)).toList(),
  );

  @override
  Stream<Map<DateTime, ValoracionTarea>> streamValoracionesDiaSemana(
    String alumnoId,
    DateTime lunes,
  ) => Stream.value(const {});
}

void main() {
  final hoy = DateTime.now();
  final dia = DateTime(hoy.year, hoy.month, hoy.day);

  // alum_1 es el hijo del familiar de ejemplo del repositorio local
  final asamblea = Tarea(
    id: 'asamblea',
    nombre: 'Asamblea',
    descripcion: '',
    fecha: dia,
    horario: 'mañana',
    horaInicio: dia.add(const Duration(hours: 9)),
    horaFinal: dia.add(const Duration(hours: 10)),
    aulaId: 'Aula 1',
    creadaPor: 'profe_1',
    alumnoIds: const ['alum_1'],
    completadaPor: {'alum_1': dia.add(const Duration(hours: 10))},
  );
  final mochila = Tarea(
    id: 'mochila',
    nombre: 'Preparar la mochila',
    descripcion: '',
    fecha: dia,
    horario: 'tarde',
    horaInicio: dia.add(const Duration(hours: 18)),
    horaFinal: dia.add(const Duration(hours: 19)),
    aulaId: 'Casa',
    creadaPor: 'fam_1',
    alumnoIds: const ['alum_1'],
    pasos: const [
      Paso(id: 'p1', descripcion: 'Coger la mochila', orden: 1),
      Paso(id: 'p2', descripcion: 'Meter el estuche', orden: 2),
      Paso(id: 'p3', descripcion: 'Cerrar la cremallera', orden: 3),
    ],
    pasosHechos: const {
      'alum_1': ['p1'],
    },
  );

  Future<void> montarPanel(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SeguimientoPage(
            alumnoIds: const ['alum_1'],
            incrustado: true,
            tareaRepository: _FakeTareaRepository([asamblea, mochila]),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('HU 30 - Panel de progreso para familiares', () {
    testWidgets('la pantalla "Progreso / Historial" avisa de que es de solo '
        'lectura', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        const MaterialApp(home: ProgresoFamiliarPage(alumnoIds: ['alum_1'])),
      );
      await tester.pumpAndSettle();

      expect(find.text('Progreso / Historial'), findsOneWidget);
      expect(find.textContaining('Solo lectura'), findsOneWidget);
      expect(find.text('Usuario Alumno 1'), findsOneWidget);
      expect(find.text('Usuario Alumno 2'), findsNothing);
    });

    testWidgets('el familiar solo ve el progreso de su hijo', (tester) async {
      await montarPanel(tester);

      expect(find.text('Usuario Alumno 1'), findsOneWidget);
      expect(find.text('Usuario Alumno 2'), findsNothing);
      // Dentro de su pestaña, sin la barra de título del profesor
      expect(find.text('Panel de seguimiento'), findsNothing);
    });

    testWidgets('se ven las tareas escolares del día y su estado', (
      tester,
    ) async {
      await montarPanel(tester);

      expect(find.text('Asamblea'), findsOneWidget);
      expect(find.text('Preparar la mochila'), findsOneWidget);
      expect(find.text('Hecha'), findsOneWidget);
      expect(find.text('Pendiente'), findsOneWidget);
      // De dónde viene cada tarea y cómo van los pasos
      expect(find.text('Colegio'), findsOneWidget);
      expect(find.text('Casa'), findsOneWidget);
      expect(find.text('1 de 3 pasos'), findsOneWidget);
    });

    testWidgets('es de solo lectura: no se puede borrar ni completar nada', (
      tester,
    ) async {
      await montarPanel(tester);

      expect(find.byIcon(Icons.delete_outline), findsNothing);
      expect(find.byIcon(Icons.edit_outlined), findsNothing);
      expect(find.byType(Checkbox), findsNothing);
      expect(find.bySemanticsLabel('Marcar como hecha'), findsNothing);
      expect(find.bySemanticsLabel('Marcar paso como hecho'), findsNothing);
    });
  });
}
