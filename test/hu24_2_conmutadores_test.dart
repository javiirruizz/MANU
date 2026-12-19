import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:manu/core/tamanos.dart';
import 'package:manu/data/agenda_repository.dart';
import 'package:manu/data/audio_service.dart';
import 'package:manu/data/avisos_tareas_service.dart';
import 'package:manu/data/tarea_repository.dart';
import 'package:manu/data/usuario_repository.dart';
import 'package:manu/models/ajustes_motricidad.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/viewmodels/agenda_view_model.dart';
import 'package:manu/viewmodels/auth_view_model.dart';
import 'package:manu/views/widgets/barrido_conmutador.dart';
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
  @override
  Future<void> reproducirExito() async {}

  @override
  Future<void> leerTexto(String texto) async {}
}

/// Solo hace falta el usuario; el resto no se usa en estas pruebas.
class _FakeAuthViewModel extends ChangeNotifier implements AuthViewModel {
  @override
  Usuario? get usuario => const Usuario(
    id: 'alum_1',
    nombreUsuario: 'alumno1',
    nombre: 'Ana',
    rol: RolUsuario.alumno,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  /// Tres botones que apuntan cuál se ha pulsado.
  Future<List<String>> montarBotones(
    WidgetTester tester,
    AjustesMotricidad ajustes,
  ) async {
    final pulsados = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) =>
            BarridoConmutador(ajustes: ajustes, child: child!),
        home: Scaffold(
          body: Row(
            children: [
              for (final b in ['Uno', 'Dos', 'Tres'])
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: ElevatedButton(
                    onPressed: () => pulsados.add(b),
                    child: Text(b),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    return pulsados;
  }

  String? resaltado() {
    final ctx = FocusManager.instance.primaryFocus?.context;
    final boton = ctx?.findAncestorWidgetOfExactType<ElevatedButton>();
    return (boton?.child as Text?)?.data;
  }

  Future<void> desmontar(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox());

  group('HU 24.2 - Conmutadores y movilidad reducida', () {
    test('los ajustes vienen apagados y se guardan en el perfil', () async {
      const alumno = Usuario(
        id: 'a',
        nombreUsuario: 'a',
        nombre: 'Ana',
        rol: RolUsuario.alumno,
      );
      expect(alumno.ajustesMotricidad.barridoActivo, isFalse);
      expect(alumno.ajustesMotricidad.tamano, TamanoBotones.normal);

      const ajustes = AjustesMotricidad(
        barrido: ModoBarrido.automatico,
        velocidad: VelocidadBarrido.lenta,
        tamano: TamanoBotones.muyGrande,
        botonesIzquierda: true,
      );
      final leido = Usuario.fromMap('a', {
        ...alumno.toMap(),
        'ajustesMotricidad': ajustes.toMap(),
      });
      expect(leido.ajustesMotricidad, ajustes);
      // Editar la ficha del alumno no debe borrar sus ajustes
      expect(alumno.toMap().containsKey('ajustesMotricidad'), isFalse);
    });

    test('se mantienen al volver a entrar', () async {
      final repo = UsuarioRepository();
      const ajustes = AjustesMotricidad(
        tamano: TamanoBotones.grande,
        botonesIzquierda: true,
      );
      await repo.guardarAjustesMotricidad('alum_1', ajustes);

      final usuario = await repo.streamUsuario('alum_1').first;
      expect(usuario?.ajustesMotricidad, ajustes);
    });

    testWidgets('el barrido automático recorre los botones solo, a la '
        'velocidad elegida', (tester) async {
      await montarBotones(
        tester,
        const AjustesMotricidad(
          barrido: ModoBarrido.automatico,
          velocidad: VelocidadBarrido.normal,
        ),
      );
      expect(resaltado(), isNull);

      await tester.pump(const Duration(seconds: 2));
      expect(resaltado(), 'Uno');
      expect(find.byKey(const ValueKey('resaltado-barrido')), findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      expect(resaltado(), 'Dos');
      await tester.pump(const Duration(seconds: 2));
      expect(resaltado(), 'Tres');
      // Al llegar al final vuelve a empezar
      await tester.pump(const Duration(seconds: 2));
      expect(resaltado(), 'Uno');

      await desmontar(tester);
    });

    testWidgets('a velocidad lenta tarda más en avanzar', (tester) async {
      await montarBotones(
        tester,
        const AjustesMotricidad(
          barrido: ModoBarrido.automatico,
          velocidad: VelocidadBarrido.lenta,
        ),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(resaltado(), isNull);
      await tester.pump(const Duration(seconds: 1));
      expect(resaltado(), 'Uno');

      await desmontar(tester);
    });

    testWidgets('el pulsador pulsa el botón resaltado', (tester) async {
      final pulsados = await montarBotones(
        tester,
        const AjustesMotricidad(barrido: ModoBarrido.automatico),
      );
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));
      expect(resaltado(), 'Dos');

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(pulsados, ['Dos']);

      await desmontar(tester);
    });

    testWidgets('con 2 pulsadores: Espacio avanza e Intro pulsa', (
      tester,
    ) async {
      final pulsados = await montarBotones(
        tester,
        const AjustesMotricidad(barrido: ModoBarrido.manual),
      );
      // No avanza solo
      await tester.pump(const Duration(seconds: 5));
      expect(resaltado(), isNull);

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(resaltado(), 'Dos');
      expect(pulsados, isEmpty);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(pulsados, ['Dos']);

      await desmontar(tester);
    });

    testWidgets('sin barrido no se resalta nada ni se capturan teclas', (
      tester,
    ) async {
      await montarBotones(tester, const AjustesMotricidad());
      await tester.pump(const Duration(seconds: 5));
      expect(resaltado(), isNull);
      expect(find.byKey(const ValueKey('resaltado-barrido')), findsNothing);
    });

    testWidgets('el tamaño elegido agranda los botones', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      late double normal;
      late double muyGrande;
      await tester.pumpWidget(
        MaterialApp(
          home: Column(
            children: [
              Builder(
                builder: (c) {
                  normal = c.medida(100);
                  return const SizedBox();
                },
              ),
              AjustesMotricidadScope(
                ajustes: const AjustesMotricidad(
                  tamano: TamanoBotones.muyGrande,
                ),
                child: Builder(
                  builder: (c) {
                    muyGrande = c.medida(100);
                    return const SizedBox();
                  },
                ),
              ),
            ],
          ),
        ),
      );
      expect(normal, 100);
      expect(muyGrande, 150);
    });

    testWidgets('los botones de la agenda pasan a la izquierda y caben a '
        'tamaño muy grande', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final dia = DateTime(2026, 12, 11);
      final tarea = Tarea(
        id: 'asamblea',
        nombre: 'Asamblea',
        descripcion: '',
        fecha: dia,
        horario: 'mañana',
        horaInicio: DateTime(2026, 12, 11, 9),
        horaFinal: DateTime(2026, 12, 11, 10),
        aulaId: '',
        creadaPor: 'profe_1',
        alumnoIds: const ['alum_1'],
      );
      final vm = AgendaViewModel(
        alumnoId: 'alum_1',
        repository: AgendaRepository(),
        tareaRepository: _FakeTareaRepository([tarea]),
        notificaciones: _FakeNotificationService(),
        audioService: _FakeAudioService(),
        today: DateTime(2026, 12, 11, 8),
      );

      Future<double> xDe(String texto, bool izquierda) async {
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthViewModel>(
                create: (_) => _FakeAuthViewModel(),
              ),
              ChangeNotifierProvider.value(value: vm),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: AjustesMotricidadScope(
                  ajustes: AjustesMotricidad(
                    tamano: TamanoBotones.muyGrande,
                    botonesIzquierda: izquierda,
                  ),
                  child: const RoutineSection(),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();
        return tester.getCenter(find.text(texto).first).dx;
      }

      final menuDerecha = await xDe('Menú del comedor', false);
      final menuIzquierda = await xDe('Menú del comedor', true);
      final tareaConIzquierda = await xDe('Asamblea', true);

      expect(menuDerecha, greaterThan(640));
      expect(menuIzquierda, lessThan(640));
      expect(tareaConIzquierda, greaterThan(menuIzquierda));

      await tester.pumpWidget(const SizedBox());
      vm.dispose();
    });
  });
}
