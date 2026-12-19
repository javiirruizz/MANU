import 'package:flutter_test/flutter_test.dart';
import 'package:manu/core/app_theme.dart';
import 'package:manu/data/agenda_repository.dart';
import 'package:manu/data/audio_service.dart';
import 'package:manu/data/avisos_tareas_service.dart';
import 'package:manu/data/tarea_repository.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/models/valoracion.dart';
import 'package:manu/viewmodels/agenda_view_model.dart';
import 'package:manu/views/widgets/valoracion_dialog.dart';
import 'package:material_ui/material_ui.dart';

class _FakeTareaRepository extends TareaRepository {
  _FakeTareaRepository(this.tareas);
  final List<Tarea> tareas;
  bool fallar = false;
  String? ultimaEmocionTarea;
  int? ultimasEstrellasTarea;
  String? ultimaEmocionDia;
  int? ultimasEstrellasDia;

  @override
  Stream<List<Tarea>> streamTareasAlumnoDesde(String alumnoId, DateTime d) =>
      Stream.value(tareas);

  @override
  Future<void> guardarValoracion({
    required String tareaId,
    required String alumnoId,
    required String emocionId,
    required int estrellas,
  }) async {
    if (fallar) throw Exception('error red');
    ultimaEmocionTarea = '$tareaId:$alumnoId:$emocionId';
    ultimasEstrellasTarea = estrellas;
  }

  @override
  Future<void> guardarValoracionDia({
    required String alumnoId,
    required DateTime dia,
    required String emocionId,
    required int estrellas,
  }) async {
    if (fallar) throw Exception('error red');
    ultimaEmocionDia = '$alumnoId:$emocionId';
    ultimasEstrellasDia = estrellas;
  }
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
  int exitos = 0;

  @override
  Future<void> leerTexto(String texto) async {}

  @override
  Future<void> reproducirExito() async => exitos++;

  @override
  Future<void> reproducirAudio(String source) async {}
}

void main() {
  final dia = DateTime(2026, 11, 18);

  Tarea crearTarea({String id = 't1', String nombre = 'Lectura'}) => Tarea(
    id: id,
    nombre: nombre,
    descripcion: 'Leer cuento',
    fecha: dia,
    horario: 'mañana',
    horaInicio: DateTime(2026, 11, 18, 9, 30),
    horaFinal: DateTime(2026, 11, 18, 10, 15),
    aulaId: 'Aula 1',
    creadaPor: 'profe_1',
    alumnoIds: const ['alum_1'],
  );

  group('HU 22 y 23 - ValoracionTarea y AgendaRepository', () {
    test('ValoracionTarea detecta emociones que requieren atención y parsea mapas',
        () {
      final vPreocupado = ValoracionTarea(
        emocionId: 'preocupado',
        estrellas: 4,
        fecha: dia,
      );
      final vEnfadado = ValoracionTarea(
        emocionId: 'enfadado',
        estrellas: 5,
        fecha: dia,
      );
      final vBajasEstrellas = ValoracionTarea(
        emocionId: 'contento',
        estrellas: 2,
        fecha: dia,
      );
      final vPositiva = ValoracionTarea(
        emocionId: 'contento',
        estrellas: 4,
        fecha: dia,
      );
      final vSinEstrellas = ValoracionTarea(
        emocionId: 'tranquilo',
        estrellas: 0,
        fecha: dia,
      );

      expect(vPositiva.emocionEtiqueta, 'Contento');
      expect(vPreocupado.requiereAtencion, isTrue);
      expect(vEnfadado.requiereAtencion, isTrue);
      expect(vBajasEstrellas.requiereAtencion, isTrue);
      expect(vPositiva.requiereAtencion, isFalse);
      expect(vSinEstrellas.requiereAtencion, isFalse);

      final mapa = ValoracionTarea.mapaDesde({
        'alum_1': {'emocion': 'tranquilo', 'estrellas': 5},
        'invalido': 'no_es_mapa',
      });
      expect(mapa.length, 1);
      expect(mapa['alum_1']?.emocionEtiqueta, 'Tranquilo');
      expect(mapa['alum_1']?.estrellas, 5);
    });

    test('AgendaRepository ofrece 5 emociones estándar', () {
      final animos = AgendaRepository().getAnimos();
      expect(animos.length, 5);
      expect(
        animos.map((m) => m.id),
        ['contento', 'tranquilo', 'preocupado', 'enfadado', 'cansado'],
      );
    });
  });

  group('HU 22 y 23 - AgendaViewModel valoraciones de tarea y de día', () {
    test(
      'guardarValoracion actualiza estado optimista y revierte si falla',
      () async {
        final repo = _FakeTareaRepository([crearTarea()]);
        final vm = AgendaViewModel(
          alumnoId: 'alum_1',
          repository: AgendaRepository(),
          tareaRepository: repo,
          notificaciones: _FakeNotificationService(),
          audioService: _FakeAudioService(),
          today: dia,
        );
        await Future<void>.delayed(Duration.zero);

        final ok = await vm.guardarValoracion('t1', 'contento', 5);
        expect(ok, isTrue);
        expect(repo.ultimaEmocionTarea, 't1:alum_1:contento');
        expect(repo.ultimasEstrellasTarea, 5);
        expect(vm.tasks.first.estaCompletadaPor('alum_1'), isTrue);
        expect(
          vm.tasks.first.valoraciones['alum_1']?.emocionId,
          'contento',
        );

        repo.fallar = true;
        final fail = await vm.guardarValoracion('t1', 'enfadado', 1);
        expect(fail, isFalse);
        expect(vm.consumirAviso(), isNotNull);
        expect(
          vm.tasks.first.valoraciones['alum_1']?.emocionId,
          'contento',
        );

        vm.dispose();
      },
    );

    test(
      'guardarValoracionDia marca el día completado y reproduce refuerzo positivo',
      () async {
        final repo = _FakeTareaRepository([crearTarea()]);
        final audio = _FakeAudioService();
        final vm = AgendaViewModel(
          alumnoId: 'alum_1',
          repository: AgendaRepository(),
          tareaRepository: repo,
          notificaciones: _FakeNotificationService(),
          audioService: audio,
          today: dia,
        );
        await Future<void>.delayed(Duration.zero);

        final ok = await vm.guardarValoracionDia('tranquilo', 4);
        expect(ok, isTrue);
        expect(vm.dayCompleted, isTrue);
        expect(audio.exitos, 1);
        expect(repo.ultimaEmocionDia, 'alum_1:tranquilo');
        expect(repo.ultimasEstrellasDia, 4);

        vm.dispose();
      },
    );
  });

  group('HU 22 y 23 - Diálogos accesibles de valoración emocional', () {
    testWidgets(
      'mostrarValoracionTarea y mostrarValoracionDia guardan emoción y estrellas',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final tarea = crearTarea();
        final repo = _FakeTareaRepository([tarea]);
        final vm = AgendaViewModel(
          alumnoId: 'alum_1',
          repository: AgendaRepository(),
          tareaRepository: repo,
          notificaciones: _FakeNotificationService(),
          audioService: _FakeAudioService(),
          today: dia,
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: Scaffold(
              body: Builder(
                builder: (context) => Column(
                  children: [
                    ElevatedButton(
                      onPressed: () => mostrarValoracionTarea(
                        context,
                        vm: vm,
                        tarea: tarea,
                      ),
                      child: const Text('Valorar tarea'),
                    ),
                    ElevatedButton(
                      onPressed: () => mostrarValoracionDia(context, vm: vm),
                      child: const Text('Valorar día'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        // Diálogo de tarea (HU 22)
        await tester.tap(find.text('Valorar tarea'));
        await tester.pump();

        expect(
          find.text('¿Cómo te has sentido en esta actividad?'),
          findsOneWidget,
        );
        await tester.tap(find.text('Contento'));
        await tester.tap(find.byTooltip('4 estrellas'));
        await tester.pump();
        await tester.tap(find.text('GUARDAR'));
        await tester.pump();

        expect(repo.ultimaEmocionTarea, 't1:alum_1:contento');
        expect(repo.ultimasEstrellasTarea, 4);

        // Diálogo de día (HU 23)
        await tester.tap(find.text('Valorar día'));
        await tester.pump();

        expect(find.text('¡Día completado!'), findsOneWidget);
        expect(find.text('¿Cómo te has sentido hoy?'), findsOneWidget);
        await tester.tap(find.text('Tranquilo'));
        await tester.tap(find.byTooltip('5 estrellas'));
        await tester.pump();
        await tester.tap(find.text('GUARDAR'));
        await tester.pump();

        expect(repo.ultimaEmocionDia, 'alum_1:tranquilo');
        expect(repo.ultimasEstrellasDia, 5);
        expect(vm.dayCompleted, isTrue);

        await tester.pumpWidget(const SizedBox());
        vm.dispose();
      },
    );
  });
}
