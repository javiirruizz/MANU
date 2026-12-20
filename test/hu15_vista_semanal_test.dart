import 'package:flutter_test/flutter_test.dart';
import 'package:manu/data/agenda_repository.dart';
import 'package:manu/data/avisos_tareas_service.dart';
import 'package:manu/data/tarea_repository.dart';
import 'package:manu/data/usuario_repository.dart';
import 'package:manu/models/pictograma_clave.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/viewmodels/agenda_view_model.dart';
import 'package:manu/viewmodels/auth_view_model.dart';
import 'package:manu/views/widgets/seccion_rutina.dart';
import 'package:manu/views/widgets/barra_superior.dart';
import 'package:manu/views/widgets/vista_semanal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _FakeTareaRepository extends TareaRepository {
  _FakeTareaRepository([this.tareas = const []]);

  final List<Tarea> tareas;

  @override
  Stream<List<Tarea>> streamTareasAlumnoDesde(String alumnoId, DateTime d) =>
      Stream.value(const []);

  @override
  Stream<List<Tarea>> streamTareasAlumnoSemana(
    String alumnoId,
    DateTime lunes,
  ) {
    final fin = DateTime(lunes.year, lunes.month, lunes.day + 7);
    return Stream.value(
      tareas
          .where((t) => !t.fecha.isBefore(lunes) && t.fecha.isBefore(fin))
          .toList(),
    );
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

class _FakeAuthViewModel extends ChangeNotifier implements AuthViewModel {
  @override
  Usuario? get usuario => null;

  @override
  bool get inicializando => false;

  @override
  bool get cargando => false;

  @override
  String? get error => null;

  @override
  ModoLogin get modoLoginDetectado => ModoLogin.texto;

  @override
  Future<ModoLogin> comprobarModoUsuario(String nombreUsuario) async =>
      ModoLogin.texto;

  @override
  Future<bool> iniciarSesion(String nombreUsuario, String password) async =>
      true;

  @override
  Future<bool> cambiarPassword(String nueva) async => true;

  @override
  Future<void> cerrarSesion() async {}

  @override
  void actualizarFotoLocal(String url) {}
}

void main() {
  // Miércoles 25 de noviembre de 2026: la semana va del 23 al 29
  final hoy = DateTime(2026, 11, 25, 10, 0);

  Tarea tarea(String id, DateTime dia) => Tarea(
    id: id,
    nombre: 'Tarea $id',
    descripcion: '',
    fecha: dia,
    horario: 'mañana',
    horaInicio: DateTime(dia.year, dia.month, dia.day, 9),
    horaFinal: DateTime(dia.year, dia.month, dia.day, 10),
    aulaId: '',
    creadaPor: 'profe_1',
    alumnoIds: const ['alum_1'],
  );

  final tareas = [
    tarea('lunes', DateTime(2026, 11, 23)),
    tarea('viernes_1', DateTime(2026, 11, 27)),
    tarea('viernes_2', DateTime(2026, 11, 27)),
    tarea('semana_siguiente', DateTime(2026, 12, 1)),
  ];

  AgendaViewModel crearVm({required bool habilitada}) => AgendaViewModel(
    alumnoId: 'alum_1',
    repository: AgendaRepository(),
    tareaRepository: _FakeTareaRepository(tareas),
    notificaciones: _FakeNotificationService(),
    vistaSemanalHabilitada: habilitada,
    today: hoy,
  );

  Future<void> esperarStreams() async {
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
  }

  group('HU 15 - Vista semanal de la agenda', () {
    test('la vista semanal viene desactivada por defecto', () {
      const alumno = Usuario(
        id: 'a',
        nombreUsuario: 'a',
        nombre: 'Alumno',
        rol: RolUsuario.alumno,
      );
      expect(alumno.vistaSemanalHabilitada, isFalse);

      final conSemanal = alumno.copyWith(
        preferenciaVisualizacion: Usuario.vistaSemanal,
      );
      expect(conSemanal.vistaSemanalHabilitada, isTrue);
      expect(
        Usuario.fromMap('a', conSemanal.toMap()).vistaSemanalHabilitada,
        isTrue,
      );
    });

    test('la preferencia se guarda en el perfil del alumno', () async {
      final repo = UsuarioRepository();

      await repo.actualizarPreferenciaVisualizacion(
        'alum_1',
        Usuario.vistaSemanal,
      );
      expect(
        (await repo.streamUsuario('alum_1').first)?.vistaSemanalHabilitada,
        isTrue,
      );

      await repo.actualizarPreferenciaVisualizacion('alum_1', '');
      expect(
        (await repo.streamUsuario('alum_1').first)?.vistaSemanalHabilitada,
        isFalse,
      );
    });

    test('el alumno activa y quita la vista semanal desde su perfil', () async {
      final repo = UsuarioRepository();
      final vm = AgendaViewModel(
        alumnoId: 'alum_2',
        repository: AgendaRepository(),
        tareaRepository: _FakeTareaRepository(tareas),
        notificaciones: _FakeNotificationService(),
        usuarioRepository: repo,
        today: hoy,
      );
      await esperarStreams();
      expect(vm.vistaSemanalHabilitada, isFalse);

      expect(await vm.cambiarVistaSemanalHabilitada(true), isTrue);
      expect(vm.vistaSemanalHabilitada, isTrue);
      expect(
        (await repo.streamUsuario('alum_2').first)?.vistaSemanalHabilitada,
        isTrue,
      );

      // Al quitarla estando en la vista semanal, vuelve a la diaria
      vm.setVista(VistaAgenda.semanal);
      expect(await vm.cambiarVistaSemanalHabilitada(false), isTrue);
      expect(vm.vista, VistaAgenda.diaria);
      expect(
        (await repo.streamUsuario('alum_2').first)?.vistaSemanalHabilitada,
        isFalse,
      );

      vm.dispose();
    });

    test('sin la opción habilitada no se puede cambiar a la vista semanal', () {
      final vm = crearVm(habilitada: false);

      vm.setVista(VistaAgenda.semanal);
      expect(vm.vista, VistaAgenda.diaria);

      vm.dispose();
    });

    test('la vista semanal muestra los 7 días de la semana', () async {
      final vm = crearVm(habilitada: true);

      vm.setVista(VistaAgenda.semanal);
      await esperarStreams();

      expect(vm.vista, VistaAgenda.semanal);
      expect(vm.diasSemana.length, 7);
      expect(vm.diasSemana.first, DateTime(2026, 11, 23));
      expect(vm.diasSemana.last, DateTime(2026, 11, 29));
      expect(vm.diaSeleccionado, DateTime(2026, 11, 25));

      vm.dispose();
    });

    test('al elegir un día se ven las tareas de esa fecha', () async {
      final vm = crearVm(habilitada: true);
      vm.setVista(VistaAgenda.semanal);
      await esperarStreams();

      vm.seleccionarDia(DateTime(2026, 11, 27));
      expect(vm.tareasDiaSeleccionado.map((t) => t.id), [
        'viernes_1',
        'viernes_2',
      ]);

      vm.seleccionarDia(DateTime(2026, 11, 23));
      expect(vm.tareasDiaSeleccionado.map((t) => t.id), ['lunes']);

      vm.seleccionarDia(DateTime(2026, 11, 24));
      expect(vm.tareasDiaSeleccionado, isEmpty);

      vm.dispose();
    });

    test('se puede pasar a la semana siguiente', () async {
      final vm = crearVm(habilitada: true);
      vm.setVista(VistaAgenda.semanal);
      await esperarStreams();

      vm.cambiarSemana(1);
      await esperarStreams();

      expect(vm.lunes, DateTime(2026, 11, 30));
      vm.seleccionarDia(DateTime(2026, 12, 1));
      expect(vm.tareasDiaSeleccionado.map((t) => t.id), ['semana_siguiente']);

      vm.dispose();
    });

    Future<void> montarAgenda(WidgetTester tester, bool habilitada) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthViewModel>(
              create: (_) => _FakeAuthViewModel(),
            ),
            ChangeNotifierProvider(
              create: (_) => crearVm(habilitada: habilitada),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) {
                  final semanal =
                      context.watch<AgendaViewModel>().vista ==
                      VistaAgenda.semanal;
                  return Column(
                    children: [
                      const BarraSuperior(),
                      Expanded(
                        child: semanal
                            ? const VistaSemanal()
                            : const Text('Vista diaria'),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('el botón "Semana" solo aparece si está habilitada', (
      tester,
    ) async {
      await montarAgenda(tester, false);
      expect(find.text('Hoy'), findsOneWidget);
      expect(find.text('Semana'), findsNothing);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('al pulsar "Semana" se ven los 7 días y la lista del día', (
      tester,
    ) async {
      await montarAgenda(tester, true);
      expect(find.text('Vista diaria'), findsOneWidget);

      await tester.tap(find.text('Semana'));
      await tester.pump();
      await tester.pump();

      for (final dia in ['Lun', 'Mar', 'Jue', 'Vie', 'Sáb', 'Dom']) {
        expect(find.text(dia), findsOneWidget);
      }
      // El miércoles 25 es hoy
      expect(find.text('Hoy'), findsNWidgets(2));
      expect(find.text('Miércoles 25'), findsOneWidget);
      expect(find.text('No hay tareas este día'), findsOneWidget);

      // Al elegir el viernes, sus dos tareas salen en fila como en "Hoy"
      await tester.tap(find.text('Vie'));
      await tester.pump();
      expect(find.text('Viernes 27'), findsOneWidget);
      expect(find.byType(TarjetaTarea), findsNWidgets(2));
      expect(find.text('Tarea viernes_1'), findsOneWidget);
      expect(find.text('Tarea viernes_2'), findsOneWidget);

      await tester.tap(find.text('Hoy').first);
      await tester.pump();
      expect(find.text('Vista diaria'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });
  });
}
