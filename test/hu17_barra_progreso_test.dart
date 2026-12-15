import 'package:flutter_test/flutter_test.dart';
import 'package:manu/core/app_theme.dart';
import 'package:manu/data/usuario_repository.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/views/widgets/barra_progreso_tarea.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Tarea crearTarea({
    required DateTime inicio,
    required DateTime fin,
  }) {
    final dia = DateTime(inicio.year, inicio.month, inicio.day);
    return Tarea(
      id: 't_barra',
      nombre: 'Matemáticas',
      descripcion: 'Ejercicios',
      fecha: dia,
      horario: 'mañana',
      horaInicio: inicio,
      horaFinal: fin,
      aulaId: 'Aula 1',
      creadaPor: 'profe_1',
    );
  }

  group('HU 17 - Barra de progreso tranquila y texto restante', () {
    testWidgets(
      'muestra minutos, horas y "Queda 1 min" según el tiempo restante',
      (tester) async {
        final ahora = DateTime.now();

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: Scaffold(
              body: Column(
                children: [
                  BarraProgresoTarea(
                    tarea: crearTarea(
                      inicio: ahora.subtract(const Duration(minutes: 10)),
                      fin: ahora.add(const Duration(seconds: 40)),
                    ),
                  ),
                  BarraProgresoTarea(
                    tarea: crearTarea(
                      inicio: ahora.subtract(const Duration(minutes: 10)),
                      fin: ahora.add(const Duration(minutes: 80)),
                    ),
                  ),
                  BarraProgresoTarea(
                    tarea: crearTarea(
                      inicio: ahora,
                      fin: ahora.add(const Duration(hours: 2)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

        expect(find.text('Queda 1 min'), findsOneWidget);
        expect(
          find.textContaining(RegExp(r'Quedan 1 h y (19|20) min')),
          findsOneWidget,
        );
        expect(
          find.textContaining(RegExp(r'Quedan (2 h|1 h y 59 min)')),
          findsOneWidget,
        );

        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets('muestra progreso intermedio en tarea en curso y tiempo restante',
        (tester) async {
      final ahora = DateTime.now();
      final tarea = crearTarea(
        inicio: ahora.subtract(const Duration(minutes: 10)),
        fin: ahora.add(const Duration(minutes: 20)),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(tema: TemaColor.azul),
          home: Scaffold(body: BarraProgresoTarea(tarea: tarea)),
        ),
      );

      expect(
        find.textContaining(RegExp(r'Quedan (19|20) min')),
        findsOneWidget,
      );
      final barra = tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );
      expect(barra.value, greaterThan(0.2));
      expect(barra.value, lessThan(0.5));

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('muestra barra completa al acabar y vacía antes de empezar',
        (tester) async {
      final ahora = DateTime.now();
      final terminada = crearTarea(
        inicio: ahora.subtract(const Duration(minutes: 40)),
        fin: ahora.subtract(const Duration(minutes: 5)),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(tema: TemaColor.azul),
          home: Scaffold(body: BarraProgresoTarea(tarea: terminada)),
        ),
      );

      expect(find.text('¡Se acabó el tiempo!'), findsOneWidget);
      var barra = tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );
      expect(barra.value, 1.0);

      final futura = crearTarea(
        inicio: ahora.add(const Duration(minutes: 10)),
        fin: ahora.add(const Duration(minutes: 40)),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(tema: TemaColor.azul),
          home: Scaffold(body: BarraProgresoTarea(tarea: futura)),
        ),
      );

      barra = tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );
      expect(barra.value, 0.0);

      await tester.pumpWidget(const SizedBox());
    });

    test(
      'Usuario.ocultarBarraTiempo se serializa y guardarOcultarBarraTiempo completa offline',
      () async {
        const base = Usuario(
          id: 'alum_1',
          nombreUsuario: 'pablo.hu17',
          nombre: 'Pablo',
          rol: RolUsuario.alumno,
        );
        expect(base.ocultarBarraTiempo, isFalse);

        final oculta = base.copyWith(ocultarBarraTiempo: true);
        expect(oculta.ocultarBarraTiempo, isTrue);

        final restaurado = Usuario.fromMap('alum_1', {
          ...oculta.toMap(),
          'ocultarBarraTiempo': true,
        });
        expect(restaurado.ocultarBarraTiempo, isTrue);

        await expectLater(
          UsuarioRepository().guardarOcultarBarraTiempo('alum_1', true),
          completes,
        );
      },
    );
  });
}
