import 'package:flutter_test/flutter_test.dart';
import 'package:manu/data/agenda_repository.dart';
import 'package:manu/data/audio_service.dart';
import 'package:manu/data/notification_service.dart';
import 'package:manu/data/tarea_repository.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/models/valoracion.dart';
import 'package:manu/viewmodels/agenda_view_model.dart';
import 'package:manu/views/valoracion_tarea_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Tareas de hoy sin Firebase; apunta lo que se guarda.
class _FakeTareaRepository extends TareaRepository {
  _FakeTareaRepository(this.tareas);

  final List<Tarea> tareas;
  final guardadas = <String>[];
  final completadas = <String>[];

  @override
  Stream<List<Tarea>> streamTareasAlumnoDesde(String alumnoId, DateTime d) =>
      Stream.value(tareas);

  @override
  Future<void> marcarCompletada(String tareaId, String alumnoId) async {
    completadas.add('$tareaId:$alumnoId');
  }

  @override
  Future<void> guardarValoracion({
    required String tareaId,
    required String alumnoId,
    required String emocionId,
    required int estrellas,
  }) async {
    guardadas.add('$tareaId:$alumnoId:$emocionId:$estrellas');
  }
}

class _FakeNotificationService extends NotificationService {
  @override
  Future<void> init() async {}

  @override
  Future<void> reprogramar(List<Tarea> tareas) async {}

  @override
  Future<void> cancelarTodos() async {}
}

class _FakeAudioService extends AudioService {
  @override
  Future<void> reproducirExito() async {}

  @override
  Future<void> leerTexto(String texto) async {}
}

void main() {
  // Viernes, las 18:30
  final hoy = DateTime(2026, 12, 11, 18, 30);
  final dia = DateTime(2026, 12, 11);

  Tarea tarea(
    String id,
    String nombre,
    int desde,
    int hasta, {
    String creadaPor = 'lola',
    String aula = '',
    Map<String, ValoracionTarea> valoraciones = const {},
  }) => Tarea(
    id: id,
    nombre: nombre,
    descripcion: '',
    fecha: dia,
    horario: desde < 14 ? 'mañana' : 'tarde',
    horaInicio: dia.add(Duration(hours: desde)),
    horaFinal: dia.add(Duration(hours: hasta)),
    aulaId: aula,
    creadaPor: creadaPor,
    alumnoIds: const ['lola'],
    valoraciones: valoraciones,
  );

  // Una actividad de ocio que ya ha terminado (17:00 a 18:00)
  final merienda = tarea('merienda', 'Merendar con Ana', 17, 18);
  // Una de ocio que todavía no ha terminado (18:00 a 19:00)
  final cine = tarea('cine', 'Ir al cine', 18, 19);
  // Una tarea del cole, ya terminada
  final mates = tarea(
    'mates',
    'Matemáticas',
    10,
    11,
    creadaPor: 'profe_1',
    aula: 'Aula 1',
  );
  // Una tarea de la familia en casa, ya terminada
  final deberes = tarea(
    'deberes',
    'Recoger la habitación',
    16,
    17,
    creadaPor: 'madre_1',
    aula: 'Casa',
  );

  AgendaViewModel crearVm(_FakeTareaRepository repo) => AgendaViewModel(
    alumnoId: 'lola',
    repository: AgendaRepository(),
    tareaRepository: repo,
    notificaciones: _FakeNotificationService(),
    audioService: _FakeAudioService(),
    today: hoy,
  );

  Future<AgendaViewModel> agenda(_FakeTareaRepository repo) async {
    final vm = crearVm(repo);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    return vm;
  }

  group('HU 40 - Qué es una actividad de ocio', () {
    test('lo que se pone el alumno o cae fuera del cole es ocio', () {
      expect(merienda.esDeOcioPara('lola'), isTrue);
      expect(
        tarea('t', 'Taller', 16, 17, creadaPor: 'profe_1').esDeOcioPara('lola'),
        isTrue, // las 16:00 ya no es horario escolar
      );
    });

    test('el cole y las tareas de casa no son ocio', () {
      expect(mates.esDeOcioPara('lola'), isFalse);
      expect(deberes.esDeOcioPara('lola'), isFalse);
    });
  });

  group('HU 40 - Registro emocional al completar una actividad de ocio', () {
    test(
      'al pulsar "hecha" en una actividad de ocio se pide valoración',
      () async {
        final vm = await agenda(
          _FakeTareaRepository([mates, deberes, merienda, cine]),
        );

        expect(vm.debePedirValoracion(vm.tareaPorId('merienda')!), isTrue);
        expect(vm.debePedirValoracion(vm.tareaPorId('cine')!), isTrue);
        vm.dispose();
      },
    );

    test('el cole y la casa no piden valoración', () async {
      final vm = await agenda(_FakeTareaRepository([mates, deberes]));

      expect(vm.debePedirValoracion(vm.tareaPorId('mates')!), isFalse);
      expect(vm.debePedirValoracion(vm.tareaPorId('deberes')!), isFalse);
      vm.dispose();
    });

    test('una actividad ya valorada no se vuelve a preguntar', () async {
      final valorada = tarea(
        'merienda',
        'Merendar con Ana',
        17,
        18,
        valoraciones: {
          'lola': ValoracionTarea(emocionId: 'contento', fecha: hoy),
        },
      );
      final vm = await agenda(_FakeTareaRepository([valorada]));

      expect(vm.debePedirValoracion(vm.tareaPorId('merienda')!), isFalse);
      vm.dispose();
    });

    test(
      'la emoción elegida se guarda en el historial de la actividad',
      () async {
        final repo = _FakeTareaRepository([merienda]);
        final vm = await agenda(repo);

        final ok = await vm.guardarValoracion('merienda', 'contento', 0);

        expect(ok, isTrue);
        expect(repo.guardadas, ['merienda:lola:contento:0']);
        final guardada = vm.tareaPorId('merienda')!.valoraciones['lola'];
        expect(guardada?.emocionId, 'contento');
        expect(vm.estaValorada(vm.tareaPorId('merienda')!), isTrue);
        expect(vm.debePedirValoracion(vm.tareaPorId('merienda')!), isFalse);
        vm.dispose();
      },
    );

    /// Abre la pantalla desde un botón, como cuando se pulsa "hecha".
    Future<void> abrir(
      WidgetTester tester,
      AgendaViewModel vm,
      List<bool> resultado,
    ) async {
      tester.view.physicalSize = const Size(1800, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => resultado.add(
                await abrirValoracionTarea(
                  context,
                  vm: vm,
                  tarea: vm.tareaPorId('merienda')!,
                ),
              ),
              child: const Text('hecha'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('hecha'));
      await tester.pumpAndSettle();
    }

    testWidgets(
      'sale una pantalla entera con las emociones, sin ventana emergente',
      (tester) async {
        final vm = await agenda(_FakeTareaRepository([merienda]));
        await abrir(tester, vm, []);

        expect(find.byType(ValoracionTareaPage), findsOneWidget);
        expect(find.byType(Dialog), findsNothing);
        expect(find.byType(SingleChildScrollView), findsNothing);
        expect(
          find.text('¿Cómo te has sentido en esta actividad?'),
          findsOneWidget,
        );
        expect(find.text('Contento'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        vm.dispose();
      },
    );

    testWidgets('al elegir una emoción y guardar, queda en la actividad', (
      tester,
    ) async {
      final repo = _FakeTareaRepository([merienda]);
      final vm = await agenda(repo);
      final resultado = <bool>[];
      await abrir(tester, vm, resultado);

      await tester.tap(find.text('Contento'));
      await tester.pump();
      await tester.tap(find.text('GUARDAR'));
      await tester.pumpAndSettle();

      expect(repo.guardadas, ['merienda:lola:contento:0']);
      expect(resultado, [true]);
      expect(find.byType(ValoracionTareaPage), findsNothing);

      await tester.pumpWidget(const SizedBox());
      vm.dispose();
    });

    testWidgets('con "Ahora no" la tarea queda hecha sin valoración', (
      tester,
    ) async {
      final repo = _FakeTareaRepository([merienda]);
      final vm = await agenda(repo);
      final resultado = <bool>[];
      await abrir(tester, vm, resultado);

      await tester.tap(find.text('Ahora no'));
      await tester.pumpAndSettle();

      expect(repo.guardadas, isEmpty);
      expect(repo.completadas, ['merienda:lola']);
      expect(resultado, [true]);

      await tester.pumpWidget(const SizedBox());
      vm.dispose();
    });

    testWidgets('si se vuelve atrás, la tarea no queda hecha', (tester) async {
      final repo = _FakeTareaRepository([merienda]);
      final vm = await agenda(repo);
      final resultado = <bool>[];
      await abrir(tester, vm, resultado);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(resultado, [false]);
      expect(repo.completadas, isEmpty);
      expect(repo.guardadas, isEmpty);

      await tester.pumpWidget(const SizedBox());
      vm.dispose();
    });
  });
}
