import 'package:flutter_test/flutter_test.dart';
import 'package:manu/data/agenda_repository.dart';
import 'package:manu/data/audio_service.dart';
import 'package:manu/data/avisos_tareas_service.dart';
import 'package:manu/data/tarea_repository.dart';
import 'package:manu/models/paso.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/viewmodels/agenda_view_model.dart';
import 'package:manu/views/tarea_detalle_page.dart';
import 'package:manu/views/widgets/seccion_rutina.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Repositorio sin Firebase que apunta los pasos marcados y desmarcados.
class _FakeTareaRepository extends TareaRepository {
  _FakeTareaRepository(this.tareas, {this.falla = false});

  final List<Tarea> tareas;
  final bool falla;
  final marcados = <String>[];
  final desmarcados = <String>[];

  @override
  Stream<List<Tarea>> streamTareasAlumnoDesde(String alumnoId, DateTime d) =>
      Stream.value(tareas);

  @override
  Future<void> marcarPaso(
    String tareaId,
    String alumnoId,
    String pasoId,
  ) async {
    if (falla) throw Exception('sin conexión');
    marcados.add('$alumnoId:$pasoId');
  }

  @override
  Future<void> desmarcarPaso(
    String tareaId,
    String alumnoId,
    String pasoId,
  ) async {
    desmarcados.add('$alumnoId:$pasoId');
  }

  @override
  Future<void> marcarCompletada(String tareaId, String alumnoId) async {}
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

void main() {
  final hoy = DateTime(2026, 11, 30, 9, 0);

  Tarea manos({Map<String, List<String>> pasosHechos = const {}}) => Tarea(
    id: 'manos',
    nombre: 'Lavarse las manos',
    descripcion: '',
    fecha: DateTime(2026, 11, 30),
    horario: 'mañana',
    horaInicio: DateTime(2026, 11, 30, 10, 0),
    horaFinal: DateTime(2026, 11, 30, 10, 15),
    aulaId: 'Aula 1',
    creadaPor: 'profe_1',
    alumnoIds: const ['lola', 'pablo'],
    pasos: const [
      Paso(id: 'p1', descripcion: 'Abrir el grifo', orden: 1),
      Paso(id: 'p2', descripcion: 'Echar jabón', orden: 2),
      Paso(id: 'p3', descripcion: 'Secar las manos', orden: 3),
    ],
    pasosHechos: pasosHechos,
  );

  Tarea recreo() => Tarea(
    id: 'recreo',
    nombre: 'Recreo',
    descripcion: '',
    fecha: DateTime(2026, 11, 30),
    horario: 'mañana',
    horaInicio: DateTime(2026, 11, 30, 11, 0),
    horaFinal: DateTime(2026, 11, 30, 11, 30),
    aulaId: '',
    creadaPor: 'profe_1',
    alumnoIds: const ['lola'],
  );

  AgendaViewModel crearVm(
    _FakeTareaRepository repo, {
    _FakeAudioService? audio,
  }) => AgendaViewModel(
    alumnoId: 'lola',
    repository: AgendaRepository(),
    tareaRepository: repo,
    notificaciones: _FakeNotificationService(),
    audioService: audio ?? _FakeAudioService(),
    today: hoy,
  );

  Future<AgendaViewModel> agenda(
    _FakeTareaRepository repo, {
    _FakeAudioService? audio,
  }) async {
    final vm = AgendaViewModel(
      alumnoId: 'lola',
      repository: AgendaRepository(),
      tareaRepository: repo,
      notificaciones: _FakeNotificationService(),
      audioService: audio ?? _FakeAudioService(),
      today: hoy,
    );
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    return vm;
  }

  group('HU 19 - Marcado de pasos en lista de verificación', () {
    test('cada alumno lleva su propio avance en la misma tarea', () {
      final t = manos(
        pasosHechos: {
          'lola': ['p1'],
          'pablo': ['p1', 'p2', 'p3'],
        },
      );

      expect(t.numPasosHechos('lola'), 1);
      expect(t.siguientePaso('lola')?.id, 'p2');
      expect(t.todosLosPasosHechos('lola'), isFalse);

      expect(t.numPasosHechos('pablo'), 3);
      expect(t.siguientePaso('pablo'), isNull);
      expect(t.todosLosPasosHechos('pablo'), isTrue);
    });

    test(
      'el avance se lee de Firestore pero no se pisa al guardar la tarea',
      () {
        final mapa = manos().toMap();
        expect(mapa.containsKey('pasosHechos'), isFalse);

        mapa['pasosHechos'] = {
          'lola': ['p1', 'p2'],
        };
        final leida = Tarea.fromMap('manos', mapa);
        expect(leida.numPasosHechos('lola'), 2);
        expect(leida.ultimoPasoHecho('lola')?.id, 'p2');
      },
    );

    test('un único paso igual al nombre no cuenta como lista de pasos', () {
      final t = recreo().copyWith(
        pasos: const [Paso(id: 'x', descripcion: 'Recreo', orden: 1)],
      );
      expect(t.tienePasos, isFalse);
      expect(recreo().tienePasos, isFalse);
      expect(manos().tienePasos, isTrue);
    });

    test('al pulsar el primer paso cambia de estado, suena el refuerzo y se '
        'habilita el siguiente', () async {
      final repo = _FakeTareaRepository([manos()]);
      final audio = _FakeAudioService();
      final vm = await agenda(repo, audio: audio);

      expect(await vm.marcarPaso('manos', 'p1'), isTrue);

      final t = vm.tareaPorId('manos')!;
      expect(t.pasoHecho('lola', 'p1'), isTrue);
      expect(t.siguientePaso('lola')?.id, 'p2');
      expect(audio.exitos, 1);
      // Solo se escribe la entrada de Lola
      expect(repo.marcados, ['lola:p1']);

      vm.dispose();
    });

    test('no se puede saltar la secuencia', () async {
      final repo = _FakeTareaRepository([manos()]);
      final vm = await agenda(repo);

      expect(await vm.marcarPaso('manos', 'p3'), isFalse);
      expect(vm.tareaPorId('manos')!.numPasosHechos('lola'), 0);
      expect(repo.marcados, isEmpty);

      vm.dispose();
    });

    test('solo se puede desmarcar el último paso marcado', () async {
      final repo = _FakeTareaRepository([
        manos(
          pasosHechos: {
            'lola': ['p1', 'p2'],
          },
        ),
      ]);
      final vm = await agenda(repo);

      expect(await vm.desmarcarPaso('manos', 'p1'), isFalse);
      expect(await vm.desmarcarPaso('manos', 'p2'), isTrue);
      expect(vm.tareaPorId('manos')!.siguientePaso('lola')?.id, 'p2');
      expect(repo.desmarcados, ['lola:p2']);

      vm.dispose();
    });

    test('si no se puede guardar, el paso vuelve a como estaba', () async {
      final repo = _FakeTareaRepository([manos()], falla: true);
      final vm = await agenda(repo);

      expect(await vm.marcarPaso('manos', 'p1'), isFalse);
      expect(vm.tareaPorId('manos')!.numPasosHechos('lola'), 0);
      expect(vm.consumirAviso(), isNotNull);

      vm.dispose();
    });

    Future<AgendaViewModel> abrir(WidgetTester tester, Tarea tarea) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      // En testWidgets el tiempo es simulado: los streams avanzan con pump
      final vm = crearVm(_FakeTareaRepository([tarea, recreo()]));
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: vm,
          child: MaterialApp(home: TareaDetallePage(tareaId: tarea.id)),
        ),
      );
      await tester.pump();
      await tester.pump();
      return vm;
    }

    testWidgets('dentro de la tarea se marca el paso que toca y se tacha', (
      tester,
    ) async {
      final vm = await abrir(tester, manos());

      expect(find.text('Abrir el grifo'), findsOneWidget);
      expect(find.text('0 de 3 pasos'), findsOneWidget);
      expect(find.bySemanticsLabel('Marcar paso como hecho'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Marcar paso como hecho'));
      await tester.pump();

      expect(find.text('1 de 3 pasos'), findsOneWidget);
      final texto = tester.widget<Text>(find.text('Abrir el grifo'));
      expect(texto.style?.decoration, TextDecoration.lineThrough);
      // El siguiente queda habilitado y el primero se puede desmarcar
      expect(find.bySemanticsLabel('Marcar paso como hecho'), findsOneWidget);
      expect(find.bySemanticsLabel('Desmarcar paso'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      vm.dispose();
    });

    testWidgets('terminar la tarea es el último paso y se bloquea hasta '
        'hacer los demás', (tester) async {
      var vm = await abrir(tester, manos());
      // Con 3 pasos y 4 por página, la tarjeta final se ve junto a ellos
      expect(find.text('¡Terminé!'), findsOneWidget);
      expect(find.bySemanticsLabel('Terminar la tarea'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      vm.dispose();

      vm = await abrir(
        tester,
        manos(
          pasosHechos: {
            'lola': ['p1', 'p2', 'p3'],
          },
        ),
      );
      expect(find.bySemanticsLabel('Terminar la tarea'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      vm.dispose();
    });

    testWidgets(
      'al pulsar la tarjeta se entra a hacer los pasos (sin botón aparte)',
      (tester) async {
        var abierta = false;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 300,
                height: 480,
                child: TarjetaTarea(
                  tarea: manos(),
                  indice: 0,
                  actual: false,
                  completada: false,
                  onToggle: null,
                  pasosHechos: 1,
                  mostrarBotonHecha: false,
                  onAbrir: () => abierta = true,
                ),
              ),
            ),
          ),
        );

        // Ya no hay botón "Seguir": se entra pulsando la propia tarea
        expect(find.text('Seguir'), findsNothing);
        await tester.tap(find.text('Lavarse las manos'));
        expect(abierta, isTrue);
        expect(find.textContaining('pasos'), findsNothing);
      },
    );

    testWidgets('las tareas sin pasos también se abren al pulsarlas', (
      tester,
    ) async {
      var abierta = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 480,
              child: TarjetaTarea(
                tarea: recreo(),
                indice: 0,
                actual: false,
                completada: false,
                onToggle: () {},
                onAbrir: () => abierta = true,
              ),
            ),
          ),
        ),
      );

      expect(find.text('¡Empezar!'), findsNothing);
      await tester.tap(find.text('Recreo'));
      expect(abierta, isTrue);
    });

    testWidgets('en una tarea sin pasos se marca la propia tarea y después '
        '"¡Terminé!"', (tester) async {
      final vm = await abrir(tester, recreo());

      expect(find.text('Recreo'), findsWidgets);
      expect(find.textContaining('pasos'), findsNothing);
      // La propia tarea es el paso que toca; "¡Terminé!" espera bloqueado
      expect(find.text('¡Terminé!'), findsOneWidget);
      expect(find.bySemanticsLabel('Terminar la tarea'), findsNothing);

      await tester.tap(find.bySemanticsLabel('Marcar como hecha'));
      await tester.pump();

      expect(
        vm.tareaPorId('recreo')!.pasoHecho('lola', Tarea.idPasoUnico),
        isTrue,
      );
      expect(find.bySemanticsLabel('Terminar la tarea'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      vm.dispose();
    });

    testWidgets('al pulsar "¡Terminé!" la tarea queda hecha y vuelve a la '
        'agenda', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final vm = crearVm(_FakeTareaRepository([recreo()]));
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: vm,
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => abrirTarea(context, recreo()),
                  child: const Text('Agenda'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Agenda'));
      await tester.pumpAndSettle();
      expect(find.text('¡Terminé!'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Marcar como hecha'));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Terminar la tarea'));
      await tester.pumpAndSettle();

      expect(find.text('Agenda'), findsOneWidget);
      expect(find.text('¡Terminé!'), findsNothing);
      expect(vm.esCompletada(vm.tareaPorId('recreo')!), isTrue);

      await tester.pumpWidget(const SizedBox());
      vm.dispose();
    });
  });
}
