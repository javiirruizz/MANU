import 'package:flutter_test/flutter_test.dart';
import 'package:manu/data/agenda_repository.dart';
import 'package:manu/data/avisos_tareas_service.dart';
import 'package:manu/data/tarea_repository.dart';
import 'package:manu/data/usuario_repository.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/viewmodels/agenda_view_model.dart';
import 'package:manu/viewmodels/gestor_tareas_view_model.dart';

/// Repositorio sin Firebase: devuelve las tareas indicadas y apunta
/// los cierres y reaperturas que se le piden.
class _FakeTareaRepository extends TareaRepository {
  _FakeTareaRepository([this.tareas = const []]);

  final List<Tarea> tareas;
  final cerradas = <String, List<String>>{};
  final reabiertas = <String, List<String>>{};

  @override
  Stream<List<Tarea>> streamTareasAlumnoDesde(String alumnoId, DateTime d) =>
      Stream.value(tareas);

  @override
  Future<List<Tarea>> getTareasPorFecha(DateTime fecha) async => tareas;

  @override
  Future<void> cerrarTarea(String tareaId, List<String> alumnoIds) async =>
      cerradas[tareaId] = alumnoIds;

  @override
  Future<void> reabrirTarea(String tareaId, List<String> alumnoIds) async =>
      reabiertas[tareaId] = alumnoIds;
}

class _FakeNotificationService extends AvisosTareasService {
  @override
  Future<void> init() async {}

  @override
  Future<void> reprogramar(List<Tarea> tareas) async {}

  @override
  Future<void> cancelarTodos() async {}
}

void main() {
  final dia = DateTime(2026, 11, 25);

  Tarea comedor({bool cierreAutomatico = true}) => Tarea(
    id: 'comedor',
    nombre: 'Comedor',
    descripcion: '',
    fecha: dia,
    horario: 'mañana',
    horaInicio: DateTime(2026, 11, 25, 13, 0),
    horaFinal: DateTime(2026, 11, 25, 14, 0),
    aulaId: 'Comedor',
    creadaPor: 'profe_1',
    alumnoIds: const ['alum_1', 'alum_2'],
    cierreAutomatico: cierreAutomatico,
  );

  Future<AgendaViewModel> agendaALas(DateTime ahora, List<Tarea> tareas) async {
    final vm = AgendaViewModel(
      alumnoId: 'alum_1',
      repository: AgendaRepository(),
      tareaRepository: _FakeTareaRepository(tareas),
      notificaciones: _FakeNotificationService(),
      today: ahora,
    );
    // Deja que llegue la primera lista de tareas del stream
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    return vm;
  }

  group('HU 10 - Cierre y finalización de tareas', () {
    test('el cierre automático se guarda y se recupera de Firestore', () {
      final mapa = comedor().toMap();
      expect(mapa['cierreAutomatico'], isTrue);

      expect(Tarea.fromMap('comedor', mapa).cierreAutomatico, isTrue);
      // Las tareas antiguas no tienen el campo
      expect(
        Tarea.fromMap('x', {'nombre': 'Antigua'}).cierreAutomatico,
        isFalse,
      );
    });

    test('la tarea solo se cierra sola cuando pasa su hora límite', () {
      final t = comedor();

      expect(
        t.estaFinalizadaPara('alum_1', DateTime(2026, 11, 25, 13, 30)),
        isFalse,
      );
      expect(
        t.estaFinalizadaPara('alum_1', DateTime(2026, 11, 25, 14, 0)),
        isTrue,
      );
      expect(
        t.estaFinalizadaPara('alum_1', DateTime(2026, 11, 25, 15, 0)),
        isTrue,
      );
    });

    test('sin cierre automático sigue pendiente aunque pase la hora', () {
      final t = comedor(cierreAutomatico: false);

      expect(
        t.estaFinalizadaPara('alum_1', DateTime(2026, 11, 25, 15, 0)),
        isFalse,
      );
    });

    test('pasada la hora límite la tarea sale de "Pendientes" y aparece en '
        '"Completadas" sin que el alumno intervenga', () async {
      final vm = await agendaALas(DateTime(2026, 11, 25, 14, 5), [comedor()]);

      vm.setFiltro(FiltroTareas.pendientes);
      expect(vm.tasks, isEmpty);

      vm.setFiltro(FiltroTareas.completadas);
      expect(vm.tasks.map((t) => t.id), ['comedor']);
      expect(vm.completedCount, 1);

      vm.dispose();
    });

    test('antes de la hora límite la tarea sigue en "Pendientes"', () async {
      final vm = await agendaALas(DateTime(2026, 11, 25, 13, 30), [comedor()]);

      vm.setFiltro(FiltroTareas.pendientes);
      expect(vm.tasks.map((t) => t.id), ['comedor']);
      expect(vm.completedCount, 0);

      vm.dispose();
    });

    test(
      'el alumno no puede desmarcar una tarea que se ha cerrado sola',
      () async {
        final vm = await agendaALas(DateTime(2026, 11, 25, 14, 5), [comedor()]);

        expect(await vm.toggleTask('comedor'), isFalse);
        expect(vm.esCompletada(vm.tasks.single), isTrue);

        vm.dispose();
      },
    );

    test(
      'el tutor puede cerrar y reabrir una tarea para todos sus alumnos',
      () async {
        final repo = _FakeTareaRepository([comedor(cierreAutomatico: false)]);
        final vm = GestorTareasViewModel(
          tareaRepo: repo,
          usuarioRepo: UsuarioRepository(),
        );
        final tarea = comedor(cierreAutomatico: false);

        expect(await vm.cerrarTarea(tarea), isTrue);
        expect(repo.cerradas['comedor'], ['alum_1', 'alum_2']);

        expect(await vm.reabrirTarea(tarea), isTrue);
        expect(repo.reabiertas['comedor'], ['alum_1', 'alum_2']);
      },
    );
  });
}
