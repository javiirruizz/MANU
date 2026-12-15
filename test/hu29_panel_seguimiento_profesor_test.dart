import 'package:flutter_test/flutter_test.dart';
import 'package:manu/core/app_theme.dart';
import 'package:manu/data/auth_repository.dart';
import 'package:manu/data/tarea_repository.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/models/valoracion.dart';
import 'package:manu/viewmodels/auth_view_model.dart';
import 'package:manu/views/profesor/seguimiento_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository(this.sesion);
  final Usuario sesion;

  @override
  Future<Usuario?> restaurarSesion() async => sesion;
}

class _FakeTareaRepository extends TareaRepository {
  DateTime? ultimoLunesConsultado;

  @override
  Stream<List<Tarea>> streamTareasAlumnoSemana(
    String alumnoId,
    DateTime lunes,
  ) {
    ultimoLunesConsultado = lunes;
    final inicio = DateTime(lunes.year, lunes.month, lunes.day, 9, 30);
    final fin = DateTime(lunes.year, lunes.month, lunes.day, 10, 15);
    return Stream.value([
      Tarea(
        id: 't_done',
        nombre: 'Lectura comprensiva',
        descripcion: 'Fábula',
        fecha: DateTime(lunes.year, lunes.month, lunes.day),
        horario: 'mañana',
        horaInicio: inicio,
        horaFinal: fin,
        aulaId: 'Aula 1',
        creadaPor: 'profe_1',
        alumnoIds: [alumnoId],
        completadaPor: {alumnoId: fin},
        valoraciones: {
          alumnoId: ValoracionTarea(
            emocionId: 'enfadado',
            estrellas: 2,
            fecha: fin,
          ),
        },
      ),
      Tarea(
        id: 't_pend',
        nombre: 'Cálculo',
        descripcion: 'Sumas',
        fecha: DateTime(lunes.year, lunes.month, lunes.day),
        horario: 'mañana',
        horaInicio: inicio.add(const Duration(hours: 1)),
        horaFinal: fin.add(const Duration(hours: 1)),
        aulaId: 'Aula 1',
        creadaPor: 'profe_1',
        alumnoIds: [alumnoId],
      ),
    ]);
  }

  @override
  Stream<Map<DateTime, ValoracionTarea>> streamValoracionesDiaSemana(
    String alumnoId,
    DateTime lunes,
  ) {
    final dia = DateTime(lunes.year, lunes.month, lunes.day);
    return Stream.value({
      dia: ValoracionTarea(
        emocionId: 'preocupado',
        estrellas: 3,
        fecha: dia,
      ),
    });
  }
}

void main() {
  const profe = Usuario(
    id: 'profe_1',
    nombreUsuario: 'profe.hu29',
    nombre: 'Carlos Tutor',
    rol: RolUsuario.profesor,
  );

  group('HU 29 - Panel de seguimiento del profesor y modo familia', () {
    testWidgets(
      'muestra resumen semanal, emociones, alertas de malestar y navegación entre semanas',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final repo = _FakeTareaRepository();
        final auth = AuthViewModel(_FakeAuthRepository(profe));

        await tester.pumpWidget(
          ChangeNotifierProvider<AuthViewModel>.value(
            value: auth,
            child: MaterialApp(
              theme: AppTheme.build(tema: TemaColor.azul),
              home: SeguimientoPage(tareaRepository: repo),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        expect(find.text('Panel de seguimiento'), findsOneWidget);
        expect(find.text('Completadas'), findsOneWidget);
        expect(find.text('Pendientes'), findsOneWidget);
        expect(find.text('Realizado'), findsOneWidget);
        expect(find.text('50%'), findsOneWidget);
        expect(find.text('Emociones registradas'), findsOneWidget);
        expect(
          find.textContaining('Tareas que le generan malestar:'),
          findsOneWidget,
        );
        expect(
          find.textContaining('Días que no se ha sentido bien:'),
          findsOneWidget,
        );
        expect(find.text('Preferencias'), findsOneWidget);
        expect(find.text('Botones y pulsador'), findsOneWidget);

        final lunesInicial = repo.ultimoLunesConsultado!;
        await tester.tap(find.byTooltip('Semana anterior'));
        await tester.pump();
        await tester.pump();

        expect(
          repo.ultimoLunesConsultado,
          lunesInicial.subtract(const Duration(days: 7)),
        );
        expect(find.text('Esta semana'), findsOneWidget);

        await tester.tap(find.text('Esta semana'));
        await tester.pump();
        await tester.pump();
        expect(repo.ultimoLunesConsultado, lunesInicial);

        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'en modo incrustado para familias oculta controles exclusivos de profesorado',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final repo = _FakeTareaRepository();
        final auth = AuthViewModel(_FakeAuthRepository(profe));

        await tester.pumpWidget(
          ChangeNotifierProvider<AuthViewModel>.value(
            value: auth,
            child: MaterialApp(
              theme: AppTheme.build(tema: TemaColor.azul),
              home: Scaffold(
                body: SeguimientoPage(
                  alumnoIds: const ['alum_1'],
                  incrustado: true,
                  tareaRepository: repo,
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        expect(find.text('Panel de seguimiento'), findsNothing);
        expect(find.text('Completadas'), findsOneWidget);
        expect(find.text('Preferencias'), findsNothing);
        expect(find.text('Botones y pulsador'), findsNothing);

        await tester.pumpWidget(const SizedBox());
      },
    );
  });
}
