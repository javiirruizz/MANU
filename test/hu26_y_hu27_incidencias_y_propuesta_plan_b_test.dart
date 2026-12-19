import 'package:flutter_test/flutter_test.dart';
import 'package:manu/core/app_theme.dart';
import 'package:manu/data/agenda_repository.dart';
import 'package:manu/data/audio_service.dart';
import 'package:manu/data/incidencia_repository.dart';
import 'package:manu/data/avisos_tareas_service.dart';
import 'package:manu/data/tarea_repository.dart';
import 'package:manu/data/usuario_repository.dart';
import 'package:manu/models/paso.dart';
import 'package:manu/models/plan_b.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/viewmodels/agenda_view_model.dart';
import 'package:manu/views/widgets/propuesta_plan_b_dialog.dart';
import 'package:material_ui/material_ui.dart';

class _FakeTareaRepository extends TareaRepository {
  _FakeTareaRepository(this.tareas);
  final List<Tarea> tareas;
  bool fallarAceptacion = false;
  final List<String> aceptaciones = [];

  @override
  Stream<List<Tarea>> streamTareasAlumnoDesde(String alumnoId, DateTime d) =>
      Stream.value(tareas);

  @override
  Future<void> aceptarPlanB(String tareaId, String alumnoId) async {
    if (fallarAceptacion) throw Exception('error de red');
    aceptaciones.add('$tareaId:$alumnoId');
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
  final List<String> textosLeidos = [];
  final List<String> audios = [];
  int exitos = 0;

  @override
  Future<void> leerTexto(String texto) async => textosLeidos.add(texto);

  @override
  Future<void> reproducirAudio(String url) async => audios.add(url);

  @override
  Future<void> reproducirExito() async => exitos++;
}

void main() {
  final dia = DateTime(2026, 11, 19);
  final inicio = DateTime(2026, 11, 19, 10, 0);
  final fin = DateTime(2026, 11, 19, 11, 0);

  const planBPatio = PlanB(
    id: 'pb_patio',
    nombre: 'Taller de puzzles',
    descripcion: 'Montamos puzzles tranquilos en el aula',
    pictogramaConsulta: 'puzzle',
    pasos: [
      Paso(id: 'p1', orden: 1, descripcion: 'Elegir un puzzle'),
    ],
  );

  PropuestaPlanB crearPropuesta({
    EstadoPropuestaPlanB estado = EstadoPropuestaPlanB.propuesto,
  }) => PropuestaPlanB(
    incidenciaId: 'inc_lluvia',
    motivo: 'Hoy llueve y no podemos salir al patio',
    pictogramaMotivo: 'lluvia',
    planB: planBPatio,
    estado: estado,
    fechaPropuesta: dia,
  );

  Tarea crearTareaConPropuesta({
    String id = 't_patio',
    EstadoPropuestaPlanB estado = EstadoPropuestaPlanB.propuesto,
  }) => Tarea(
    id: id,
    nombre: 'Recreo en el patio',
    descripcion: 'Juegos al aire libre',
    fecha: dia,
    horario: 'mañana',
    horaInicio: inicio,
    horaFinal: fin,
    aulaId: 'Patio',
    creadaPor: 'profe_1',
    alumnoIds: const ['alum_1'],
    planesBPropuestos: {'alum_1': crearPropuesta(estado: estado)},
  );

  const admin = Usuario(
    id: 'admin_1',
    nombreUsuario: 'admin.hu26',
    nombre: 'Admin',
    rol: RolUsuario.administrador,
  );

  const alumno = Usuario(
    id: 'alum_1',
    nombreUsuario: 'alum.hu26',
    nombre: 'Lucía',
    rol: RolUsuario.alumno,
  );

  group('HU 26 - Modelos de incidencia, Plan B y repositorio', () {
    test('PlanB, PropuestaPlanB e IncidenciaLogistica serializan correctamente',
        () {
      expect(
        AmbitoIncidencia.global.etiqueta,
        'Todo el centro (incidencia global)',
      );
      expect(AmbitoIncidencia.clase.etiqueta, 'Una clase concreta');
      expect(AmbitoIncidencia.comedor.etiqueta, 'Comedor escolar');
      expect(planBPatio.tituloVisible, 'Taller de puzzles');

      final prop = crearPropuesta();
      expect(prop.estaPropuesto, isTrue);
      expect(prop.estaAceptado, isFalse);

      final propMap = PropuestaPlanB.fromMap(prop.toMap());
      expect(propMap.incidenciaId, 'inc_lluvia');
      expect(propMap.motivo, 'Hoy llueve y no podemos salir al patio');
      expect(propMap.planB.tituloVisible, 'Taller de puzzles');

      final inc = IncidenciaLogistica(
        id: 'inc_1',
        titulo: 'Lluvia fuerte',
        motivoExplicacion: 'Hoy llueve mucho',
        ambito: AmbitoIncidencia.clase,
        claseId: 'c_1',
        claseNombre: '1ºA',
        fecha: dia,
        horaInicio: inicio,
        horaFinal: fin,
        planBRespaldo: planBPatio,
        creadaPor: 'admin_1',
        creadaEn: dia,
        alumnosAfectadosIds: const ['alum_1'],
        tareasAfectadasIds: const ['t_patio'],
        tutoresNotificadosCount: 1,
      );
      final incRest = IncidenciaLogistica.fromMap('inc_1', inc.toMap());
      expect(incRest.titulo, 'Lluvia fuerte');
      expect(incRest.ambito, AmbitoIncidencia.clase);
      expect(incRest.claseNombre, '1ºA');
      expect(incRest.alumnosAfectadosIds, ['alum_1']);
      expect(incRest.tutoresNotificadosCount, 1);
    });

    test(
      'IncidenciaRepository exige permiso y falla limpio sin conexión Firebase',
      () async {
        final repo = IncidenciaRepository();
        expect(await repo.streamIncidencias().first, isEmpty);

        await expectLater(
          repo.registrarIncidencia(
            solicitante: alumno,
            titulo: 'Incidencia',
            motivoExplicacion: 'Motivo',
            ambito: AmbitoIncidencia.global,
            fecha: dia,
            horaInicio: inicio,
            horaFinal: fin,
            planBRespaldo: planBPatio,
          ),
          throwsA(isA<AccesoDenegadoException>()),
        );

        await expectLater(
          repo.registrarIncidencia(
            solicitante: admin,
            titulo: 'Incidencia',
            motivoExplicacion: 'Motivo',
            ambito: AmbitoIncidencia.global,
            fecha: dia,
            horaInicio: inicio,
            horaFinal: fin,
            planBRespaldo: planBPatio,
          ),
          throwsA(isA<StateError>()),
        );
      },
    );
  });

  group('HU 27 - AgendaViewModel y PropuestaPlanBDialog', () {
    test(
      'detecta propuesta pendiente, explica por audio, acepta optimista y revierte en error',
      () async {
        final tarea = crearTareaConPropuesta();
        final repo = _FakeTareaRepository([tarea]);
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

        expect(vm.tareaConPropuestaPlanB?.id, 't_patio');
        expect(vm.debeMostrarModalPlanB(tarea), isTrue);
        vm.marcarModalPlanBMostrado(tarea);
        expect(vm.debeMostrarModalPlanB(tarea), isFalse);

        await vm.escucharExplicacionPlanB(tarea);
        expect(
          audio.textosLeidos.last,
          contains('Taller de puzzles'),
        );

        // Si falla el guardado, revierte y avisa
        repo.fallarAceptacion = true;
        final fail = await vm.aceptarPlanB('t_patio');
        expect(fail, isFalse);
        expect(vm.consumirAviso(), isNotNull);
        expect(vm.tasks.first.nombre, 'Recreo en el patio');

        // Al aceptar con éxito adapta la tarea al Plan B
        repo.fallarAceptacion = false;
        final ok = await vm.aceptarPlanB('t_patio');
        expect(ok, isTrue);
        expect(repo.aceptaciones, ['t_patio:alum_1']);
        expect(vm.consumirTareaPlanBAceptada(), 't_patio');
        expect(vm.tasks.first.nombre, 'Taller de puzzles');
        expect(vm.tareaConPropuestaPlanB, isNull);

        vm.dispose();
      },
    );

    testWidgets(
      'mostrarPropuestaPlanBDialog muestra motivo, Plan B, audio y confirma el cambio',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final tarea = crearTareaConPropuesta();
        final prop = tarea.propuestaPlanBPara('alum_1')!;
        final repo = _FakeTareaRepository([tarea]);
        final audio = _FakeAudioService();
        final vm = AgendaViewModel(
          alumnoId: 'alum_1',
          repository: AgendaRepository(),
          tareaRepository: repo,
          notificaciones: _FakeNotificationService(),
          audioService: audio,
          today: dia,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => mostrarPropuestaPlanBDialog(
                    context,
                    vm: vm,
                    tarea: tarea,
                    propuesta: prop,
                  ),
                  child: const Text('Abrir Plan B'),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        await tester.tap(find.text('Abrir Plan B'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.text('¡Todo está bien! Cambio de plan'), findsOneWidget);
        expect(find.text('¿POR QUÉ CAMBIAMOS?'), findsOneWidget);
        expect(find.text('NUEVA ACTIVIDAD (PLAN B)'), findsOneWidget);
        expect(find.text('Taller de puzzles'), findsOneWidget);

        await tester.tap(
          find.bySemanticsLabel('Escuchar explicación del cambio'),
        );
        expect(audio.textosLeidos, isNotEmpty);

        await tester.tap(find.text('¡VALE! EMPEZAR NUEVA ACTIVIDAD'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(repo.aceptaciones, ['t_patio:alum_1']);
        expect(find.text('¡Todo está bien! Cambio de plan'), findsNothing);

        await tester.pumpWidget(const SizedBox());
        vm.dispose();
      },
    );
  });
}
