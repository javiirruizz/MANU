import 'package:flutter_test/flutter_test.dart';
import 'package:manu/core/app_theme.dart';
import 'package:manu/data/notificacion_repository.dart';
import 'package:manu/data/tarea_repository.dart';
import 'package:manu/data/usuario_repository.dart';
import 'package:manu/models/notificacion.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/viewmodels/gestor_tareas_view_model.dart';
import 'package:manu/views/profesor/gestor_tareas_page.dart';
import 'package:material_ui/material_ui.dart';

class _FakeTareaRepository extends TareaRepository {
  final List<Tarea> almacen = [];
  List<Tarea> ultimoBatch = [];
  bool fallarSiguiente = false;

  @override
  Future<List<Tarea>> getTareasPorFecha(DateTime fecha) async {
    return almacen
        .where(
          (t) =>
              t.fecha.year == fecha.year &&
              t.fecha.month == fecha.month &&
              t.fecha.day == fecha.day,
        )
        .toList();
  }

  @override
  Future<String> guardarTarea(Tarea tarea) async {
    if (fallarSiguiente) throw Exception('error red');
    final id = 't_${almacen.length + 1}';
    almacen.add(tarea.copyWith(id: id));
    return id;
  }

  @override
  Future<List<String>> guardarTareasBatch(List<Tarea> tareas) async {
    if (fallarSiguiente) throw Exception('error batch');
    ultimoBatch = List.of(tareas);
    final ids = <String>[];
    for (final t in tareas) {
      final id = 'tb_${almacen.length + 1}';
      ids.add(id);
      almacen.add(t.copyWith(id: id));
    }
    return ids;
  }

  @override
  Future<void> actualizarTarea(Tarea tarea) async {
    final i = almacen.indexWhere((t) => t.id == tarea.id);
    if (i != -1) almacen[i] = tarea;
  }

  @override
  Future<void> eliminarTarea(String tareaId) async {
    almacen.removeWhere((t) => t.id == tareaId);
  }
}

class _FakeUsuarioRepository extends UsuarioRepository {
  _FakeUsuarioRepository(this._lista);
  final List<Usuario> _lista;

  @override
  Future<List<Usuario>> getAlumnos({bool soloActivos = true}) async =>
      List.of(_lista);

  @override
  Future<List<Usuario>> listarUsuarios({RolUsuario? filtroRol}) async {
    if (filtroRol == null) return List.of(_lista);
    return _lista.where((u) => u.rol == filtroRol).toList();
  }
}

class _FakeNotificacionService extends NotificacionRepository {
  @override
  Future<void> guardarNotificacionEnBD(Notificacion notificacion) async {}
}

void main() {
  final alumnos = const [
    Usuario(
      id: 'a1',
      nombreUsuario: 'alum1',
      nombre: 'Alumno 1',
      rol: RolUsuario.alumno,
      claseId: 'clase_1',
    ),
    Usuario(
      id: 'a2',
      nombreUsuario: 'alum2',
      nombre: 'Alumno 2',
      rol: RolUsuario.alumno,
      claseId: 'clase_1',
    ),
  ];

  group('HU 07 - Planificación y asignación de tareas', () {
    test('GestorTareasViewModel crea tareas individuales, grupales y recurrentes en días lectivos', () async {
      final tareaRepo = _FakeTareaRepository();
      final vm = GestorTareasViewModel(
        tareaRepo: tareaRepo,
        usuarioRepo: _FakeUsuarioRepository(alumnos),
        notificacionService: _FakeNotificacionService(),
      );

      await vm.cargarDatos();
      expect(vm.alumnos, hasLength(2));

      final jueves = DateTime(2026, 6, 25); // Jueves cerca de fin de curso (30 junio)
      await vm.cambiarFecha(jueves);

      final individual = Tarea(
        id: '',
        nombre: 'Lectura',
        descripcion: 'Leer 15 min',
        fecha: jueves,
        horario: 'mañana',
        horaInicio: DateTime(2026, 6, 25, 9, 0),
        horaFinal: DateTime(2026, 6, 25, 10, 0),
        aulaId: 'Aula 1',
        creadaPor: 'profe_1',
        alumnoIds: const ['a1'],
      );
      expect(
        await vm.crearTarea(
          nuevaTarea: individual,
          tipo: TipoAsignacion.individual,
        ),
        isTrue,
      );
      expect(vm.tareas.single.nombre, 'Lectura');
      expect(vm.tareas.single.alumnoIds, ['a1']);

      // Grupal -> replica para ambos alumnos
      final grupal = individual.copyWith(
        nombre: 'Taller de arte',
        horaInicio: DateTime(2026, 6, 25, 11, 0),
        horaFinal: DateTime(2026, 6, 25, 12, 0),
        alumnoIds: const ['a1', 'a2'],
      );
      expect(
        await vm.crearTarea(nuevaTarea: grupal, tipo: TipoAsignacion.grupal),
        isTrue,
      );
      expect(vm.tareas.last.alumnoIds, ['a1', 'a2']);

      // Recurrente días lectivos (25, 26, [27-28 finde fuera], 29, 30 junio = 4 días)
      expect(
        await vm.crearTarea(
          nuevaTarea: individual.copyWith(nombre: 'Asamblea'),
          tipo: TipoAsignacion.recurrente,
          frecuencia: FrecuenciaRecurrencia.diasLectivos,
        ),
        isTrue,
      );
      expect(tareaRepo.ultimoBatch, hasLength(4));
      expect(
        tareaRepo.ultimoBatch.any(
          (t) =>
              t.fecha.weekday == DateTime.saturday ||
              t.fecha.weekday == DateTime.sunday,
        ),
        isFalse,
      );

      // Editar y eliminar
      final primera = vm.tareas.first;
      expect(
        await vm.actualizarTarea(primera.copyWith(nombre: 'Lectura editada')),
        isTrue,
      );
      expect(vm.tareas.first.nombre, 'Lectura editada');

      expect(await vm.eliminarTarea(primera.id), isTrue);
      expect(vm.tareas.any((t) => t.id == primera.id), isFalse);
    });

    testWidgets(
      'GestorTareasPage detecta solapamientos y bloquea Asignar Tarea hasta evitar conflicto',
      (tester) async {
        tester.view.physicalSize = const Size(1400, 950);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final dia = DateTime(2026, 12, 10);
        final tareaExistente = Tarea(
          id: 't1',
          nombre: 'Matemáticas',
          descripcion: '',
          fecha: dia,
          horario: 'mañana',
          horaInicio: DateTime(2026, 12, 10, 9, 0),
          horaFinal: DateTime(2026, 12, 10, 10, 0),
          aulaId: 'Aula 1',
          creadaPor: 'profe_1',
          alumnoIds: const ['a1'],
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: GestorTareasPage(
              alumnos: alumnos,
              tareas: [tareaExistente],
              profesorId: 'profe_1',
              fechaSeleccionada: dia,
            ),
          ),
        );
        await tester.pump();

        // Sin alumno seleccionado el horario por defecto (09:00-10:00) está libre
        expect(find.text('Horario escolar libre de solapamientos.'), findsOneWidget);

        // Seleccionar Alumno 1 (que ya tiene tarea de 09:00 a 10:00)
        await tester.tap(find.text('Selecciona al Alumno *'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        await tester.tap(find.text('Alumno 1').last);
        await tester.pump();

        expect(find.text('Solapamiento detectado'), findsOneWidget);
        final botonAsignar = tester.widget<ElevatedButton>(
          find.widgetWithText(ElevatedButton, 'Asignar Tarea'),
        );
        expect(botonAsignar.onPressed, isNull);
      },
    );
  });
}
