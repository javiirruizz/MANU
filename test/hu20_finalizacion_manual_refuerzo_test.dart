import 'package:flutter_test/flutter_test.dart';
import 'package:manu/core/app_theme.dart';
import 'package:manu/data/agenda_repository.dart';
import 'package:manu/data/audio_service.dart';
import 'package:manu/data/avisos_tareas_service.dart';
import 'package:manu/data/tarea_repository.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/viewmodels/agenda_view_model.dart';
import 'package:manu/viewmodels/auth_view_model.dart';
import 'package:manu/views/widgets/routine_section.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _FakeTareaRepository extends TareaRepository {
  _FakeTareaRepository(this.tareas);
  final List<Tarea> tareas;
  final List<String> marcadas = [];
  final List<String> desmarcadas = [];
  bool fallarEscritura = false;

  @override
  Stream<List<Tarea>> streamTareasAlumnoDesde(String alumnoId, DateTime d) =>
      Stream.value(tareas);

  @override
  Future<void> marcarCompletada(String tareaId, String alumnoId) async {
    if (fallarEscritura) throw Exception('sin conexión');
    marcadas.add('$tareaId:$alumnoId');
  }

  @override
  Future<void> desmarcarCompletada(String tareaId, String alumnoId) async {
    if (fallarEscritura) throw Exception('sin conexión');
    desmarcadas.add('$tareaId:$alumnoId');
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
  Future<void> reproducirExito() async => exitos++;

  @override
  Future<void> leerTexto(String texto) async {}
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
  final hoy = DateTime(2026, 12, 10, 11, 0);

  Tarea tareaEscolar({
    String id = 't1',
    String nombre = 'Lectura',
    bool cierreAutomatico = false,
    int finH = 12,
    List<String> alumnoIds = const ['alum_1'],
  }) => Tarea(
    id: id,
    nombre: nombre,
    descripcion: '',
    fecha: jueves,
    horario: 'mañana',
    horaInicio: DateTime(2026, 12, 10, 10, 0),
    horaFinal: DateTime(2026, 12, 10, finH),
    aulaId: 'Aula 1',
    creadaPor: 'profe_1',
    alumnoIds: alumnoIds,
    cierreAutomatico: cierreAutomatico,
  );

  group('HU 20 - Finalización manual y refuerzo', () {
    test('marcarTarea reproduce refuerzo solo al completar, revierte en error y bloquea cierre automático', () async {
      final repo = _FakeTareaRepository([
        tareaEscolar(id: 't1'),
        tareaEscolar(id: 'auto_fin', cierreAutomatico: true, finH: 10),
        tareaEscolar(id: 'no_asignada', alumnoIds: const ['otro']),
      ]);
      final audio = _FakeAudioService();
      final vm = AgendaViewModel(
        alumnoId: 'alum_1',
        repository: AgendaRepository(),
        tareaRepository: repo,
        notificaciones: _FakeNotificationService(),
        audioService: audio,
        today: hoy,
      );
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      // Completar manualmente -> sonido de éxito + guardado
      expect(await vm.toggleTask('t1'), isTrue);
      expect(audio.exitos, 1);
      expect(repo.marcadas, ['t1:alum_1']);
      expect(vm.completedCount, 2); // t1 + auto_fin cerrada automáticamente

      // Desmarcar -> NO suena refuerzo
      expect(await vm.toggleTask('t1'), isTrue);
      expect(audio.exitos, 1);
      expect(repo.desmarcadas, ['t1:alum_1']);

      // Error en repositorio -> revierte estado y avisa
      repo.fallarEscritura = true;
      expect(await vm.completarTarea('t1'), isFalse);
      expect(vm.esCompletada(vm.tareaPorId('t1')!), isFalse);
      expect(vm.consumirAviso(), contains('No se ha podido guardar'));

      // Bloqueada si está cerrada automáticamente o no pertenece al alumno
      repo.fallarEscritura = false;
      expect(await vm.toggleTask('auto_fin'), isFalse);
      expect(await vm.toggleTask('no_asignada'), isFalse);

      vm.dispose();
    });

    testWidgets('pulsar Marcar como hecha actualiza contador, estado visual y reproduce éxito', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final repo = _FakeTareaRepository([tareaEscolar()]);
      final audio = _FakeAudioService();
      final vm = AgendaViewModel(
        alumnoId: 'alum_1',
        repository: AgendaRepository(),
        tareaRepository: repo,
        notificaciones: _FakeNotificationService(),
        audioService: audio,
        today: hoy,
      );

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

      expect(find.text('0 de 1 hechas'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Marcar como hecha'));
      await tester.pump();

      expect(audio.exitos, 1);
      expect(find.text('1 de 1 hechas'), findsOneWidget);
      expect(find.bySemanticsLabel('Marcar como pendiente'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      vm.dispose();
    });
  });
}
