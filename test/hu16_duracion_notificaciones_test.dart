import 'package:flutter_test/flutter_test.dart';
import 'package:manu/core/app_theme.dart';
import 'package:manu/data/agenda_repository.dart';
import 'package:manu/data/audio_service.dart';
import 'package:manu/data/avisos_tareas_service.dart';
import 'package:manu/data/tarea_repository.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/viewmodels/agenda_view_model.dart';
import 'package:manu/views/widgets/seccion_rutina.dart';
import 'package:material_ui/material_ui.dart';

class _FakeNotificationService extends AvisosTareasService {
  bool initLlamado = false;
  bool cancelarTodosLlamado = false;
  final List<List<Tarea>> reprogramaciones = [];

  @override
  Future<void> init() async {
    initLlamado = true;
  }

  @override
  Future<void> reprogramar(List<Tarea> tareas) async {
    reprogramaciones.add(List.of(tareas));
  }

  @override
  Future<void> cancelarTodos() async {
    cancelarTodosLlamado = true;
  }
}

class _FakeTareaRepository extends TareaRepository {
  _FakeTareaRepository(this.tareas);
  final List<Tarea> tareas;

  @override
  Stream<List<Tarea>> streamTareasAlumnoDesde(String alumnoId, DateTime d) =>
      Stream.value(tareas);
}

class _FakeAudioService extends AudioService {}

void main() {
  final jueves = DateTime(2026, 12, 10);

  group('HU 16 - Duración y notificaciones', () {
    test('Tarea calcula hhmm, tramoHorario, duracion y duracionTexto', () {
      expect(Tarea.hhmm(DateTime(2026, 12, 10, 9, 5)), '09:05');

      final mediaHora = Tarea(
        id: 't1',
        nombre: 'Asamblea',
        descripcion: '',
        fecha: jueves,
        horario: 'mañana',
        horaInicio: DateTime(2026, 12, 10, 9, 0),
        horaFinal: DateTime(2026, 12, 10, 9, 30),
        aulaId: 'Aula 1',
        creadaPor: 'profe_1',
      );
      expect(mediaHora.tramoHorario, 'De 09:00 a 09:30');
      expect(mediaHora.duracion, const Duration(minutes: 30));
      expect(mediaHora.duracionTexto, '30 min');

      final unaHora = mediaHora.copyWith(
        horaInicio: DateTime(2026, 12, 10, 10, 0),
        horaFinal: DateTime(2026, 12, 10, 11, 0),
      );
      expect(unaHora.tramoHorario, 'De 10:00 a 11:00');
      expect(unaHora.duracionTexto, '1 h');

      final mixta = mediaHora.copyWith(
        horaInicio: DateTime(2026, 12, 10, 11, 0),
        horaFinal: DateTime(2026, 12, 10, 12, 15),
      );
      expect(mixta.duracionTexto, '1 h 15 min');
    });

    test('AvisosTareasService configura 5 minutos antes y reprograma solo pendientes', () async {
      expect(AvisosTareasService.minutosAntes, 5);

      // Servicio real no rompe al reprogramar o cancelar en desktop sin inicializar
      final real = AvisosTareasService();
      await real.reprogramar(const []);
      await real.cancelarTodos();

      final hoy = DateTime(2026, 12, 10, 10, 0);
      final hecha = Tarea(
        id: 'hecha',
        nombre: 'Desayuno',
        descripcion: '',
        fecha: jueves,
        horario: 'mañana',
        horaInicio: DateTime(2026, 12, 10, 9, 0),
        horaFinal: DateTime(2026, 12, 10, 9, 30),
        aulaId: 'Aula 1',
        creadaPor: 'profe_1',
        alumnoIds: const ['alum_1'],
        completadaPor: {'alum_1': hoy},
      );
      final pendiente = Tarea(
        id: 'pend',
        nombre: 'Plástica',
        descripcion: '',
        fecha: jueves,
        horario: 'mañana',
        horaInicio: DateTime(2026, 12, 10, 11, 0),
        horaFinal: DateTime(2026, 12, 10, 12, 0),
        aulaId: 'Aula 1',
        creadaPor: 'profe_1',
        alumnoIds: const ['alum_1'],
      );

      final fakeNoti = _FakeNotificationService();
      final vm = AgendaViewModel(
        alumnoId: 'alum_1',
        repository: AgendaRepository(),
        tareaRepository: _FakeTareaRepository([hecha, pendiente]),
        notificaciones: fakeNoti,
        audioService: _FakeAudioService(),
        today: hoy,
      );
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(fakeNoti.initLlamado, isTrue);
      expect(fakeNoti.reprogramaciones, isNotEmpty);
      expect(fakeNoti.reprogramaciones.last.map((t) => t.id), ['pend']);

      vm.dispose();
      expect(fakeNoti.cancelarTodosLlamado, isTrue);
    });

    testWidgets('TarjetaTarea muestra claramente el tramo horario de inicio y fin', (tester) async {
      final t = Tarea(
        id: 't1',
        nombre: 'Música',
        descripcion: '',
        fecha: jueves,
        horario: 'mañana',
        horaInicio: DateTime(2026, 12, 10, 10, 0),
        horaFinal: DateTime(2026, 12, 10, 11, 0),
        aulaId: 'Aula 1',
        creadaPor: 'profe_1',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(tema: TemaColor.azul),
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 480,
              child: TarjetaTarea(
                tarea: t,
                indice: 0,
                actual: false,
                completada: false,
                onToggle: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('10:00 - 11:00'), findsOneWidget);
    });
  });
}
