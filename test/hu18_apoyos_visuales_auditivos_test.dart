import 'package:flutter_test/flutter_test.dart';
import 'package:manu/core/app_theme.dart';
import 'package:manu/data/agenda_repository.dart';
import 'package:manu/data/audio_service.dart';
import 'package:manu/data/avisos_tareas_service.dart';
import 'package:manu/data/tarea_repository.dart';
import 'package:manu/models/paso.dart';
import 'package:manu/models/plan_b.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/viewmodels/agenda_view_model.dart';
import 'package:manu/viewmodels/auth_view_model.dart';
import 'package:manu/views/tarea_detalle_page.dart';
import 'package:manu/views/widgets/pictograma_imagen.dart';
import 'package:manu/views/widgets/routine_section.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _FakeTareaRepository extends TareaRepository {
  _FakeTareaRepository(this.tareas);
  final List<Tarea> tareas;

  @override
  Stream<List<Tarea>> streamTareasAlumnoDesde(String alumnoId, DateTime d) =>
      Stream.value(tareas);
}

class _FakeNotificationService extends AvisosTareasService {
  @override
  Future<void> init() async {}

  @override
  Future<void> reprogramar(List<Tarea> tareas) async {}

  @override
  Future<void> cancelarTodos() async {}
}

class _FakeAudioService extends AudioService {
  final List<String> textos = [];
  final List<String> audios = [];
  int exitos = 0;

  @override
  Future<void> leerTexto(String texto) async => textos.add(texto);

  @override
  Future<void> reproducirAudio(String url) async => audios.add(url);

  @override
  Future<void> reproducirExito() async => exitos++;
}

class _FakeAuthViewModel extends ChangeNotifier implements AuthViewModel {
  @override
  Usuario? get usuario => const Usuario(
    id: 'alum_1',
    nombreUsuario: 'alum1',
    nombre: 'Alumno 1',
    rol: RolUsuario.alumno,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final jueves = DateTime(2026, 12, 10);
  final hoy = DateTime(2026, 12, 10, 10, 0);

  Tarea tareaConPasos({Map<String, List<String>> pasosHechos = const {}}) =>
      Tarea(
        id: 't_pasos',
        nombre: 'Poner la mesa',
        descripcion: 'Preparar el comedor',
        fecha: jueves,
        horario: 'mañana',
        horaInicio: DateTime(2026, 12, 10, 12, 0),
        horaFinal: DateTime(2026, 12, 10, 12, 30),
        aulaId: 'Comedor',
        creadaPor: 'profe_1',
        alumnoIds: const ['alum_1'],
        pasos: const [
          Paso(id: 'p1', descripcion: 'Coger platos', orden: 1, pictogramaId: '10'),
          Paso(id: 'p2', descripcion: 'Colocar vasos', orden: 2, pictogramaId: '11'),
        ],
        pasosHechos: pasosHechos,
      );

  group('HU 18 - Apoyos visuales y auditivos en tarea', () {
    test('AgendaViewModel delega lectura por voz y reproducción de audio', () async {
      final audio = _FakeAudioService();
      final tConPlanB = tareaConPasos().copyWith(
        planesBPropuestos: {
          'alum_1': PropuestaPlanB(
            incidenciaId: 'inc_1',
            motivo: 'Ruido',
            planB: const PlanB(
              descripcion: 'Leer cuento',
              audioUrl: 'https://cdn.test/planb.mp3',
            ),
            fechaPropuesta: hoy,
          ),
        },
      );
      final vm = AgendaViewModel(
        alumnoId: 'alum_1',
        repository: AgendaRepository(),
        tareaRepository: _FakeTareaRepository([tConPlanB]),
        notificaciones: _FakeNotificationService(),
        audioService: audio,
        today: hoy,
      );
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      vm.readAloud();
      expect(audio.textos.last, 'Rutina del día. Tienes 1 tareas pendientes.');

      vm.readAloud('Instrucción personalizada');
      expect(audio.textos.last, 'Instrucción personalizada');

      vm.playTaskAudio('https://cdn.test/voz.mp3');
      expect(audio.audios.last, 'https://cdn.test/voz.mp3');

      await vm.escucharExplicacionPlanB(tConPlanB);
      expect(audio.audios.last, 'https://cdn.test/planb.mp3');

      vm.dispose();
    });

    testWidgets('RoutineSection y TareaDetallePage muestran pictogramas y leen pasos en voz alta', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final audio = _FakeAudioService();
      final vm = AgendaViewModel(
        alumnoId: 'alum_1',
        repository: AgendaRepository(),
        tareaRepository: _FakeTareaRepository([tareaConPasos()]),
        notificaciones: _FakeNotificationService(),
        audioService: audio,
        today: hoy,
      );

      // 1. Botón escuchar en RoutineSection
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthViewModel>.value(value: _FakeAuthViewModel()),
            ChangeNotifierProvider<AgendaViewModel>.value(value: vm),
          ],
          child: MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: const Scaffold(body: RoutineSection()),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      await tester.tap(find.bySemanticsLabel('Escuchar mis tareas'));
      expect(audio.textos.last, contains('Poner la mesa'));

      // 2. Detalle con pictogramas y lectura del paso actual
      await tester.pumpWidget(
        ChangeNotifierProvider<AgendaViewModel>.value(
          value: vm,
          child: MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: const TareaDetallePage(tareaId: 't_pasos'),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(PictogramaImagen), findsWidgets);
      await tester.tap(find.bySemanticsLabel('Escuchar el paso que toca'));
      expect(audio.textos.last, 'Paso 1. Coger platos');

      await tester.pumpWidget(const SizedBox());
      vm.dispose();
    });
  });
}
