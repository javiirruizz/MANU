import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:manu/core/app_theme.dart';
import 'package:manu/data/agenda_repository.dart';
import 'package:manu/data/audio_service.dart';
import 'package:manu/data/notification_service.dart';
import 'package:manu/data/tarea_repository.dart';
import 'package:manu/models/franja_dia.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/viewmodels/agenda_view_model.dart';
import 'package:manu/viewmodels/auth_view_model.dart';
import 'package:manu/views/widgets/date_bar.dart';
import 'package:manu/views/widgets/routine_section.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _FakeTareaRepository extends TareaRepository {
  _FakeTareaRepository(this.tareas, {this.lanzarError = false});

  final List<Tarea> tareas;
  bool lanzarError;

  @override
  Stream<List<Tarea>> streamTareasAlumnoDesde(String alumnoId, DateTime d) {
    if (lanzarError) return Stream.error(Exception('fallo stream'));
    return Stream.value(tareas);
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
  final hoy = DateTime(2026, 12, 10, 10, 30);

  Tarea tarea({
    required String id,
    required String nombre,
    required int inicioH,
    required int finH,
    DateTime? fecha,
    bool completada = false,
  }) {
    final f = fecha ?? jueves;
    return Tarea(
      id: id,
      nombre: nombre,
      descripcion: '',
      fecha: f,
      horario: inicioH < 14 ? 'mañana' : 'tarde',
      horaInicio: DateTime(f.year, f.month, f.day, inicioH),
      horaFinal: DateTime(f.year, f.month, f.day, finH),
      aulaId: 'Aula 1',
      creadaPor: 'profe_1',
      alumnoIds: const ['alum_1'],
      completadaPor: completada ? {'alum_1': hoy} : const {},
    );
  }

  group('HU 14 - Vista y filtrado de agenda diaria', () {
    test('muestra solo tareas de hoy ordenadas y aplica FiltroTareas y FranjaDia', () async {
      final repo = _FakeTareaRepository([
        tarea(id: 'manana_hecha', nombre: 'Asamblea', inicioH: 9, finH: 10, completada: true),
        tarea(id: 'actual', nombre: 'Matemáticas', inicioH: 10, finH: 11),
        tarea(id: 'proxima', nombre: 'Lectura', inicioH: 12, finH: 13),
        tarea(id: 'tarde', nombre: 'Parque', inicioH: 17, finH: 18),
        tarea(
          id: 'otro_dia',
          nombre: 'Mañana viernes',
          inicioH: 9,
          finH: 10,
          fecha: DateTime(2026, 12, 11),
        ),
      ]);

      final vm = AgendaViewModel(
        alumnoId: 'alum_1',
        repository: AgendaRepository(),
        tareaRepository: repo,
        notificaciones: _FakeNotificationService(),
        audioService: _FakeAudioService(),
        tiempoLibreHabilitado: false,
        today: hoy,
      );
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(vm.totalCount, 4);
      expect(vm.completedCount, 1);
      expect(vm.tasks.map((t) => t.id), [
        'manana_hecha',
        'actual',
        'proxima',
        'tarde',
      ]);

      expect(vm.esCompletada(vm.tareaPorId('manana_hecha')!), isTrue);
      expect(vm.esActual(vm.tareaPorId('actual')!), isTrue);
      expect(vm.esProxima(vm.tareaPorId('proxima')!), isTrue);

      vm.setFiltro(FiltroTareas.pendientes);
      expect(vm.tasks.map((t) => t.id), ['actual', 'proxima', 'tarde']);

      vm.setFiltro(FiltroTareas.actuales);
      expect(vm.tasks.map((t) => t.id), ['actual']);

      vm.setFiltro(FiltroTareas.completadas);
      expect(vm.tasks.map((t) => t.id), ['manana_hecha']);

      expect(vm.weekdayName, 'Jueves');
      expect(vm.dayNumber, 10);
      expect(vm.monthName, 'Diciembre');
      expect(vm.season, 'Invierno');
      expect(vm.dayNote, 'Hoy');

      vm.dispose();

      // Con tiempo libre activado filtra por franja mañana / tarde
      final vmFranja = AgendaViewModel(
        alumnoId: 'alum_1',
        repository: AgendaRepository(),
        tareaRepository: repo,
        notificaciones: _FakeNotificationService(),
        audioService: _FakeAudioService(),
        tiempoLibreHabilitado: true,
        today: hoy,
      );
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(vmFranja.franja, FranjaDia.manana);
      expect(vmFranja.tasks.map((t) => t.id), [
        'manana_hecha',
        'actual',
        'proxima',
      ]);
      vmFranja.setFranja(FranjaDia.tarde);
      expect(vmFranja.tasks.map((t) => t.id), ['tarde']);
      vmFranja.dispose();
    });

    test('gestiona errores de carga y reintento en clearError', () async {
      final repo = _FakeTareaRepository(const [], lanzarError: true);
      final vm = AgendaViewModel(
        alumnoId: 'alum_1',
        repository: AgendaRepository(),
        tareaRepository: repo,
        notificaciones: _FakeNotificationService(),
        audioService: _FakeAudioService(),
        today: hoy,
      );
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(vm.error, 'No se pudieron cargar las tareas.');
      repo.lanzarError = false;
      vm.clearError();
      await Future<void>.delayed(Duration.zero);
      expect(vm.error, isNull);
      vm.dispose();
    });

    testWidgets('DateBar y RoutineSection resaltan tarea actual y ocultan hechas al filtrar Pendientes', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final repo = _FakeTareaRepository([
        tarea(id: 'hecha', nombre: 'Desayuno', inicioH: 9, finH: 10, completada: true),
        tarea(id: 'ahora', nombre: 'Matemáticas', inicioH: 10, finH: 11),
      ]);
      final vm = AgendaViewModel(
        alumnoId: 'alum_1',
        repository: AgendaRepository(),
        tareaRepository: repo,
        notificaciones: _FakeNotificationService(),
        audioService: _FakeAudioService(),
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
            home: const Scaffold(
              body: Column(
                children: [
                  DateBar(),
                  Expanded(child: RoutineSection()),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.text('Jueves 10 de diciembre'), findsOneWidget);
      expect(find.text('Desayuno'), findsOneWidget);
      expect(find.text('Matemáticas'), findsOneWidget);
      expect(find.text('AHORA'), findsOneWidget);

      vm.setFiltro(FiltroTareas.pendientes);
      await tester.pump();
      expect(find.text('Desayuno'), findsNothing);
      expect(find.text('Matemáticas'), findsOneWidget);

      vm.setFiltro(FiltroTareas.todas);
      // Vacío de completadas vs presentes: probamos estado vacío en pendientes cuando no quedan
      vm.setFiltro(FiltroTareas.actuales);
      await tester.pump();
      expect(find.text('AHORA'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      vm.dispose();
    });
  });
}
