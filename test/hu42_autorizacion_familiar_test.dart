import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:manu/data/agenda_repository.dart';
import 'package:manu/data/notificacion_repository.dart';
import 'package:manu/data/avisos_tareas_service.dart';
import 'package:manu/data/tarea_repository.dart';
import 'package:manu/data/usuario_repository.dart';
import 'package:manu/models/notificacion.dart';
import 'package:manu/models/paso.dart';
import 'package:manu/models/pictograma_clave.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/viewmodels/agenda_view_model.dart';
import 'package:manu/viewmodels/auth_view_model.dart';
import 'package:manu/viewmodels/gestor_tareas_view_model.dart';
import 'package:manu/views/familiar/buzon_familiar_page.dart';
import 'package:manu/views/profesor/gestor_tareas_page.dart';
import 'package:manu/views/widgets/routine_section.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _FakeTareaRepository extends TareaRepository {
  _FakeTareaRepository([List<Tarea> iniciales = const []]) {
    for (final t in iniciales) {
      _tareas[t.id] = t;
    }
  }

  final Map<String, Tarea> _tareas = {};
  final _ctrl = StreamController<List<Tarea>>.broadcast();
  int _seq = 1;

  List<Tarea> get todas => _tareas.values.toList();

  void _emitir() {
    if (!_ctrl.isClosed) _ctrl.add(todas);
  }

  @override
  Future<Tarea?> obtenerTareaPorId(String tareaId) async => _tareas[tareaId];

  @override
  Future<List<Tarea>> getTareasPorFecha(DateTime fecha) async {
    return todas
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
    final id = tarea.id.isEmpty ? 'tarea_${_seq++}' : tarea.id;
    _tareas[id] = tarea.copyWith(id: id);
    _emitir();
    return id;
  }

  @override
  Future<void> actualizarTarea(Tarea tarea) async {
    _tareas[tarea.id] = tarea;
    _emitir();
  }

  @override
  Future<void> responderAutorizacion({
    required String tareaId,
    required String alumnoId,
    required String familiarId,
    required EstadoAutorizacion decision,
  }) async {
    final actual = _tareas[tareaId];
    if (actual == null) return;

    final nuevasAuth = Map<String, AutorizacionAlumno>.from(
      actual.autorizaciones,
    );
    nuevasAuth[alumnoId] = AutorizacionAlumno(
      estado: decision,
      familiarId: familiarId,
      fechaRespuesta: DateTime.now(),
    );

    final nuevosAlumnos = List<String>.from(actual.alumnoIds);
    if (decision == EstadoAutorizacion.permitido) {
      if (!nuevosAlumnos.contains(alumnoId)) nuevosAlumnos.add(alumnoId);
    } else {
      nuevosAlumnos.remove(alumnoId);
    }

    _tareas[tareaId] = actual.copyWith(
      alumnoIds: nuevosAlumnos,
      autorizaciones: nuevasAuth,
    );
    _emitir();
  }

  @override
  Stream<List<Tarea>> streamTareasAlumnoDesde(
    String alumnoId,
    DateTime desde,
  ) async* {
    List<Tarea> filtrar(List<Tarea> lista) =>
        lista
            .where((t) => t.alumnoIds.contains(alumnoId) && t.puedeParticipar(alumnoId))
            .toList();

    yield filtrar(todas);
    await for (final lista in _ctrl.stream) {
      yield filtrar(lista);
    }
  }

  @override
  Stream<List<Tarea>> streamTareasAlumnoSemana(
    String alumnoId,
    DateTime lunes,
  ) => streamTareasAlumnoDesde(alumnoId, lunes);

  @override
  Future<void> marcarCompletada(String tareaId, String alumnoId) async {
    final t = _tareas[tareaId];
    if (t == null) return;
    _tareas[tareaId] = t.copyWith(
      completadaPor: {...t.completadaPor, alumnoId: DateTime.now()},
    );
    _emitir();
  }

  void dispose() => _ctrl.close();
}

class _FakeNotificacionService extends NotificacionRepository {
  final List<Notificacion> guardadas = [];
  final _ctrl = StreamController<List<Notificacion>>.broadcast();
  int _seq = 1;

  void _emitir() {
    if (!_ctrl.isClosed) _ctrl.add(List.unmodifiable(guardadas));
  }

  @override
  Future<void> guardarNotificacionEnBD(Notificacion notificacion) async {
    if (notificacion.idNotificacion.isEmpty) {
      notificacion.idNotificacion = 'noti_${_seq++}';
    }
    guardadas.add(notificacion);
    _emitir();
  }

  @override
  Future<void> marcarComoLeida(String idNotificacion, String usuarioId) async {
    final n = guardadas.where((e) => e.idNotificacion == idNotificacion).firstOrNull;
    if (n != null && !n.leidaPor.contains(usuarioId)) {
      n.leidaPor = [...n.leidaPor, usuarioId];
      _emitir();
    }
  }

  @override
  Future<void> actualizarEstadoAutorizacion({
    required String idNotificacion,
    required String familiarId,
    required String estadoAutorizacion,
  }) async {
    final n = guardadas.where((e) => e.idNotificacion == idNotificacion).firstOrNull;
    if (n != null) {
      n.estadoAutorizacion = estadoAutorizacion;
      n.autorizadoPorId = familiarId;
      n.fechaAutorizacion = DateTime.now();
      if (!n.leidaPor.contains(familiarId)) {
        n.leidaPor = [...n.leidaPor, familiarId];
      }
      _emitir();
    }
  }

  @override
  Stream<List<Notificacion>> watchNotificacionesFamiliar(
    String idFamiliar,
  ) async* {
    List<Notificacion> filtrar(List<Notificacion> l) =>
        l.where((n) => n.idFamiliares.contains(idFamiliar)).toList();

    yield filtrar(guardadas);
    await for (final l in _ctrl.stream) {
      yield filtrar(l);
    }
  }

  @override
  Stream<List<Notificacion>> watchNotificacionesAlumno(String idAlumno) async* {
    List<Notificacion> filtrar(List<Notificacion> l) =>
        l.where((n) => n.idAlumnos.contains(idAlumno)).toList();

    yield filtrar(guardadas);
    await for (final l in _ctrl.stream) {
      yield filtrar(l);
    }
  }

  void dispose() => _ctrl.close();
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
  _FakeAuthViewModel(this._usuario);

  final Usuario _usuario;

  @override
  Usuario? get usuario => _usuario;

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
  // Miércoles 25 de noviembre de 2026
  final miercoles = DateTime(2026, 11, 25);
  final sabado = DateTime(2026, 11, 28);

  const familiar1 = Usuario(
    id: 'fam_1',
    nombreUsuario: 'familiar',
    nombre: 'Usuario Familiar',
    rol: RolUsuario.familiar,
    alumnoIds: ['alum_1'],
  );

  const alumno1 = Usuario(
    id: 'alum_1',
    nombreUsuario: 'alumno1',
    nombre: 'Usuario Alumno 1',
    rol: RolUsuario.alumno,
  );

  group('HU 42 - Autorización familiar', () {
    test(
      'detecta correctamente horario escolar vs fuera de horario escolar',
      () {
        // Lunes-viernes dentro de 08:30-14:00 -> dentro del horario escolar
        expect(
          Tarea.esFueraHorarioEscolar(
            DateTime(2026, 11, 25, 9, 0),
            DateTime(2026, 11, 25, 10, 0),
          ),
          isFalse,
        );
        expect(
          Tarea.esFueraHorarioEscolar(
            DateTime(2026, 11, 25, 8, 30),
            DateTime(2026, 11, 25, 14, 0),
          ),
          isFalse,
        );

        // Tarde (>= 14:00), mañana temprana (< 08:30) o fin de semana -> fuera
        expect(
          Tarea.esFueraHorarioEscolar(
            DateTime(2026, 11, 25, 17, 0),
            DateTime(2026, 11, 25, 18, 0),
          ),
          isTrue,
        );
        expect(
          Tarea.esFueraHorarioEscolar(
            DateTime(2026, 11, 25, 7, 30),
            DateTime(2026, 11, 25, 8, 30),
          ),
          isTrue,
        );
        expect(
          Tarea.esFueraHorarioEscolar(
            DateTime(sabado.year, sabado.month, sabado.day, 10, 0),
            DateTime(sabado.year, sabado.month, sabado.day, 12, 0),
          ),
          isTrue,
        );
      },
    );

    test(
      'crear una actividad grupal fuera del horario escolar deja a los alumnos pendientes y envía notificación solo al buzón familiar',
      () async {
        final tareaRepo = _FakeTareaRepository();
        final notiService = _FakeNotificacionService();
        final vm = GestorTareasViewModel(
          tareaRepo: tareaRepo,
          usuarioRepo: UsuarioRepository(),
          notificacionService: notiService,
        );
        await vm.cargarDatos();

        final actividad = Tarea(
          id: '',
          nombre: 'Taller de teatro',
          descripcion: 'Ensayo de la obra de fin de trimestre',
          fecha: miercoles,
          horario: 'tarde',
          horaInicio: DateTime(2026, 11, 25, 17, 0),
          horaFinal: DateTime(2026, 11, 25, 18, 30),
          aulaId: 'Salón de actos',
          creadaPor: 'profe_1',
          alumnoIds: const [],
          requiereAutorizacion: true,
          autorizaciones: const {
            'alum_1': AutorizacionAlumno(estado: EstadoAutorizacion.pendiente),
            'alum_2': AutorizacionAlumno(estado: EstadoAutorizacion.pendiente),
          },
        );

        final ok = await vm.crearTarea(
          nuevaTarea: actividad,
          tipo: TipoAsignacion.grupal,
        );
        expect(ok, isTrue);

        final guardada = tareaRepo.todas.single;
        expect(guardada.requiereAutorizacion, isTrue);
        // Ningún alumno está en alumnoIds antes de la autorización
        expect(guardada.alumnoIds, isEmpty);
        expect(
          guardada.estadoAutorizacionPara('alum_1'),
          EstadoAutorizacion.pendiente,
        );
        expect(guardada.puedeParticipar('alum_1'), isFalse);

        // alum_1 tiene vinculado a fam_1 en UsuarioRepository._usuariosIniciales
        expect(notiService.guardadas, hasLength(1));
        final notiFam = notiService.guardadas.single;
        expect(notiFam.idTarea, guardada.id);
        expect(notiFam.idFamiliares, ['fam_1']);
        expect(notiFam.idAlumnos, isEmpty);
        expect(notiFam.tipo, Notificacion.tipoAutorizacionActividad);
        expect(notiFam.alumnoObjetivoId, 'alum_1');
        expect(notiFam.estadoAutorizacion, 'pendiente');

        tareaRepo.dispose();
        notiService.dispose();
      },
    );

    testWidgets(
      'Prueba de aceptación 1 y 2: el familiar accede a la solicitud, pulsa "Autorizar", el estado pasa a "Permitido" y se notifica al alumno',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final tareaRepo = _FakeTareaRepository([
          Tarea(
            id: 'act_teatro',
            nombre: 'Taller de teatro',
            descripcion: 'Actividad grupal por la tarde',
            fecha: miercoles,
            horario: 'tarde',
            horaInicio: DateTime(2026, 11, 25, 17, 0),
            horaFinal: DateTime(2026, 11, 25, 18, 0),
            aulaId: 'Salón',
            creadaPor: 'profe_1',
            alumnoIds: const [],
            requiereAutorizacion: true,
            autorizaciones: const {
              'alum_1': AutorizacionAlumno(estado: EstadoAutorizacion.pendiente),
            },
          ),
        ]);
        final notiService = _FakeNotificacionService();
        await notiService.guardarNotificacionEnBD(
          Notificacion(
            idNotificacion: '',
            idTarea: 'act_teatro',
            idAlumnos: const [],
            idFamiliares: const ['fam_1'],
            fecha: DateTime(2026, 11, 25, 12, 0),
            titulo: 'Autorización: Taller de teatro',
            mensaje:
                'Solicitud de autorización para Usuario Alumno 1 en Taller de teatro.',
            emisorId: 'profe_1',
            emisorNombre: 'Usuario Profesor',
            tipo: Notificacion.tipoAutorizacionActividad,
            alumnoObjetivoId: 'alum_1',
            alumnoObjetivoNombre: 'Usuario Alumno 1',
            estadoAutorizacion: EstadoAutorizacion.pendiente.name,
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: BuzonFamiliarPage(
              familiar: familiar1,
              notificacionService: notiService,
              tareaRepository: tareaRepo,
              usuarioRepository: UsuarioRepository(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Autorización: Taller de teatro'), findsOneWidget);
        expect(find.text('Pendiente'), findsOneWidget);

        // Prueba 1: abrir solicitud y pulsar "Autorizar"
        await tester.tap(find.text('Autorización: Taller de teatro'));
        await tester.pumpAndSettle();

        expect(find.text('Estado de la actividad: Pendiente'), findsOneWidget);
        expect(find.text('Autorizar'), findsOneWidget);

        await tester.tap(find.text('Autorizar'));
        await tester.pumpAndSettle();

        // Prueba 2: estado pasa a "Permitido" en la UI, en la tarea y en la notificación
        expect(find.text('Estado de la actividad: Permitido'), findsOneWidget);
        final tareaAct = await tareaRepo.obtenerTareaPorId('act_teatro');
        expect(
          tareaAct!.estadoAutorizacionPara('alum_1'),
          EstadoAutorizacion.permitido,
        );
        expect(tareaAct.alumnoIds, contains('alum_1'));
        expect(tareaAct.puedeParticipar('alum_1'), isTrue);

        // Se notifica al alumno
        final notisAlumno = notiService.guardadas
            .where((n) => n.idAlumnos.contains('alum_1'))
            .toList();
        expect(notisAlumno, hasLength(1));
        expect(notisAlumno.single.tipo, Notificacion.tipoAutorizacionPermitida);
        expect(notisAlumno.single.idTarea, 'act_teatro');
        expect(notisAlumno.single.mensaje, contains('Permitido'));

        // Al cerrar el diálogo, la tarjeta del buzón también muestra "Permitido"
        await tester.tap(find.text('Cerrar'));
        await tester.pumpAndSettle();
        expect(find.text('Permitido'), findsOneWidget);

        tareaRepo.dispose();
        notiService.dispose();
      },
    );

    testWidgets(
      'Prueba de aceptación 3: sin autorización el alumno no puede unirse ni ver la actividad; tras autorizar sí puede',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final actividad = Tarea(
          id: 'act_club',
          nombre: 'Club de ajedrez',
          descripcion: 'Partidas en grupo',
          fecha: miercoles,
          horario: 'tarde',
          horaInicio: DateTime(2026, 11, 25, 17, 0),
          horaFinal: DateTime(2026, 11, 25, 18, 0),
          aulaId: 'Biblioteca',
          creadaPor: 'profe_1',
          alumnoIds: const [],
          requiereAutorizacion: true,
          autorizaciones: const {
            'alum_1': AutorizacionAlumno(estado: EstadoAutorizacion.pendiente),
          },
          pasos: const [
            Paso(id: 'p1', descripcion: 'Colocar el tablero', orden: 1),
          ],
        );

        final tareaRepo = _FakeTareaRepository([actividad]);
        final vm = AgendaViewModel(
          alumnoId: 'alum_1',
          repository: AgendaRepository(),
          tareaRepository: tareaRepo,
          notificaciones: _FakeNotificationService(),
          today: DateTime(2026, 11, 25, 17, 15),
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthViewModel>.value(
                value: _FakeAuthViewModel(alumno1),
              ),
              ChangeNotifierProvider<AgendaViewModel>.value(value: vm),
            ],
            child: const MaterialApp(
              home: Scaffold(body: RoutineSection()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Sin autorización: no aparece en la agenda y no puede unirse/completar
        expect(vm.tasks, isEmpty);
        expect(find.text('Club de ajedrez'), findsNothing);
        expect(await vm.toggleTask('act_club'), isFalse);
        expect(await vm.marcarPaso('act_club', 'p1'), isFalse);

        // Incluso un objeto en memoria con requiereAutorizacion=true sin "Permitido" bloquea la participación
        expect(
          actividad.copyWith(alumnoIds: const ['alum_1']).puedeParticipar('alum_1'),
          isFalse,
        );

        // Cuando el familiar autoriza, el estado pasa a Permitido y el alumno ya puede unirse
        await tareaRepo.responderAutorizacion(
          tareaId: 'act_club',
          alumnoId: 'alum_1',
          familiarId: 'fam_1',
          decision: EstadoAutorizacion.permitido,
        );
        await tester.pumpAndSettle();

        expect(vm.tasks, hasLength(1));
        expect(find.text('Club de ajedrez'), findsOneWidget);
        expect(await vm.toggleTask('act_club'), isTrue);

        vm.dispose();
        tareaRepo.dispose();
      },
    );

    testWidgets(
      'GestorTareasPage marca automáticamente como pendiente de autorización las tareas grupales fuera del horario escolar',
      (tester) async {
        tester.view.physicalSize = const Size(1400, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        Tarea? guardada;
        TipoAsignacion? tipoGuardado;

        await tester.pumpWidget(
          MaterialApp(
            home: GestorTareasPage(
              profesorId: 'profe_1',
              alumnos: const [
                alumno1,
                Usuario(
                  id: 'alum_2',
                  nombreUsuario: 'alumno2',
                  nombre: 'Usuario Alumno 2',
                  rol: RolUsuario.alumno,
                ),
              ],
              fechaSeleccionada: sabado, // Fin de semana -> fuera de horario
              onGuardarTarea: (t, tipo, _) async {
                guardada = t;
                tipoGuardado = tipo;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Grupal'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Usuario Alumno 1'));
        await tester.tap(find.text('Usuario Alumno 2'));
        await tester.pumpAndSettle();

        // El aviso de autorización familiar aparece automáticamente
        expect(find.text('Autorización familiar requerida'), findsOneWidget);

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nombre de la tarea *'),
          'Excursión sábado',
        );

        final botonGuardar = find.widgetWithText(
          ElevatedButton,
          'Asignar Tarea',
        );
        await tester.ensureVisible(botonGuardar);
        await tester.tap(botonGuardar);
        await tester.pumpAndSettle();

        expect(tipoGuardado, TipoAsignacion.grupal);
        expect(guardada, isNotNull);
        expect(guardada!.requiereAutorizacion, isTrue);
        expect(guardada!.alumnoIds, isEmpty);
        expect(
          guardada!.autorizaciones['alum_1']?.estado,
          EstadoAutorizacion.pendiente,
        );
        expect(
          guardada!.autorizaciones['alum_2']?.estado,
          EstadoAutorizacion.pendiente,
        );
      },
    );
  });
}
