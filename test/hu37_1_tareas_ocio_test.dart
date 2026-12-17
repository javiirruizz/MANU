import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:manu/core/app_theme.dart';
import 'package:manu/data/agenda_repository.dart';
import 'package:manu/data/amistad_repository.dart';
import 'package:manu/data/audio_service.dart';
import 'package:manu/data/notification_service.dart';
import 'package:manu/data/tarea_repository.dart';
import 'package:manu/data/usuario_repository.dart';
import 'package:manu/models/estado_acceso_tiempo_libre.dart';
import 'package:manu/models/franja_dia.dart';
import 'package:manu/models/pictograma_clave.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/models/valoracion.dart';
import 'package:manu/viewmodels/agenda_view_model.dart';
import 'package:manu/viewmodels/auth_view_model.dart';
import 'package:manu/views/agenda_page.dart';
import 'package:manu/views/alumno/mi_tiempo_libre_page.dart';
import 'package:manu/views/widgets/boton_tiempo_libre.dart';
import 'package:manu/views/widgets/routine_section.dart';
import 'package:manu/views/widgets/tarea_ocio_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _FakeTareaRepository extends TareaRepository {
  _FakeTareaRepository([List<Tarea>? iniciales])
    : tareas = List<Tarea>.from(iniciales ?? const []);

  final List<Tarea> tareas;
  final _cambios = StreamController<void>.broadcast();
  int _seq = 0;

  void _notificar() {
    if (!_cambios.isClosed) _cambios.add(null);
  }

  @override
  Stream<List<Tarea>> streamTareasAlumnoDesde(String alumnoId, DateTime desde) {
    return Stream<List<Tarea>>.multi((controller) {
      controller.add(List<Tarea>.unmodifiable(tareas));
      final sub = _cambios.stream.listen((_) {
        if (!controller.isClosed) {
          controller.add(List<Tarea>.unmodifiable(tareas));
        }
      });
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Future<String> guardarTarea(Tarea tarea) async {
    final id = tarea.id.isNotEmpty ? tarea.id : 'ocio_${++_seq}';
    tareas.add(tarea.copyWith(id: id));
    _notificar();
    return id;
  }

  @override
  Future<void> actualizarTarea(Tarea tarea) async {
    final idx = tareas.indexWhere((t) => t.id == tarea.id);
    if (idx != -1) {
      tareas[idx] = tarea;
      _notificar();
    }
  }

  @override
  Future<void> eliminarTarea(String id) async {
    tareas.removeWhere((t) => t.id == id);
    _notificar();
  }

  Future<void> dispose() => _cambios.close();
}

class _FakeUsuarioRepository extends UsuarioRepository {
  _FakeUsuarioRepository(this.usuarios);

  final List<Usuario> usuarios;

  @override
  Stream<Usuario?> streamUsuario(String id) =>
      Stream.value(usuarios.where((u) => u.id == id).firstOrNull);

  @override
  Stream<List<Usuario>> streamUsuariosConAgenda() =>
      Stream.value(List<Usuario>.unmodifiable(usuarios));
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
  final leidos = <String>[];

  @override
  Future<void> reproducirExito() async {}

  @override
  Future<void> leerTexto(String texto) async {
    leidos.add(texto);
  }
}

class _FakeAuthViewModel extends ChangeNotifier implements AuthViewModel {
  _FakeAuthViewModel(this._usuario);

  final Usuario? _usuario;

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
  // Jueves 10 de diciembre de 2026 (día lectivo)
  final jueves = DateTime(2026, 12, 10);
  final ahoraTarde = DateTime(2026, 12, 10, 16, 0);
  const alumnoId = 'alum_ocio_1';

  const alumnoConAcceso = Usuario(
    id: alumnoId,
    nombreUsuario: 'alumno_ocio',
    nombre: 'Usuario Alumno Ocio',
    rol: RolUsuario.alumno,
    accesoTiempoLibre: EstadoAccesoTiempoLibre.aprobado,
  );

  Tarea tareaEscolar({
    String id = 'esc_1',
    String nombre = 'Taller de lectura',
    int horaInicio = 10,
    int horaFin = 11,
  }) {
    return Tarea(
      id: id,
      nombre: nombre,
      descripcion: 'Actividad de clase',
      fecha: jueves,
      horario: horaInicio < FranjaDia.horaInicioTarde ? 'mañana' : 'tarde',
      horaInicio: DateTime(jueves.year, jueves.month, jueves.day, horaInicio),
      horaFinal: DateTime(jueves.year, jueves.month, jueves.day, horaFin),
      aulaId: 'Aula 1',
      creadaPor: 'profe_1',
      alumnoIds: const [alumnoId],
    );
  }

  AgendaViewModel construirVm({
    List<Tarea> iniciales = const [],
    bool accesoHabilitado = true,
    _FakeTareaRepository? repo,
    DateTime? today,
  }) {
    final fakeRepo = repo ?? _FakeTareaRepository(iniciales);
    return AgendaViewModel(
      alumnoId: alumnoId,
      repository: AgendaRepository(),
      tareaRepository: fakeRepo,
      notificaciones: _FakeNotificationService(),
      usuarioRepository: UsuarioRepository(),
      audioService: _FakeAudioService(),
      tiempoLibreHabilitado: accesoHabilitado,
      today: today ?? ahoraTarde,
    );
  }

  Future<AgendaViewModel> crearVm({
    List<Tarea> iniciales = const [],
    bool accesoHabilitado = true,
    _FakeTareaRepository? repo,
    DateTime? today,
  }) async {
    final vm = construirVm(
      iniciales: iniciales,
      accesoHabilitado: accesoHabilitado,
      repo: repo,
      today: today,
    );
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    return vm;
  }

  void configurarPantalla(WidgetTester tester) {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
  }

  group('HU 37.1 - Tareas de ocio autónomas', () {
    test('detecta solapamientos con el horario escolar de L-V 08:30 a 14:00', () {
      // Solapa dentro de la mañana lectiva
      expect(
        Tarea.solapaHorarioEscolar(
          DateTime(2026, 12, 10, 10, 0),
          DateTime(2026, 12, 10, 11, 0),
        ),
        isTrue,
      );
      // Solapa parcialmente al terminar después de las 14:00
      expect(
        Tarea.solapaHorarioEscolar(
          DateTime(2026, 12, 10, 13, 30),
          DateTime(2026, 12, 10, 15, 0),
        ),
        isTrue,
      );
      // Antes de entrar al colegio (07:30-08:30): permitido
      expect(
        Tarea.solapaHorarioEscolar(
          DateTime(2026, 12, 10, 7, 30),
          DateTime(2026, 12, 10, 8, 30),
        ),
        isFalse,
      );
      // Por la tarde (>= 14:00): permitido
      expect(
        Tarea.solapaHorarioEscolar(
          DateTime(2026, 12, 10, 17, 0),
          DateTime(2026, 12, 10, 18, 0),
        ),
        isFalse,
      );
      // Fin de semana (sábado 12 de diciembre de 2026): permitido a cualquier hora
      expect(
        Tarea.solapaHorarioEscolar(
          DateTime(2026, 12, 12, 11, 0),
          DateTime(2026, 12, 12, 12, 30),
        ),
        isFalse,
      );
    });

    test(
      'crea actividad de ocio fuera del horario escolar y aparece en la agenda',
      () async {
        final repo = _FakeTareaRepository([tareaEscolar()]);
        final vm = await crearVm(repo: repo);
        addTearDown(vm.dispose);

        final error = await vm.crearTareaOcio(
          nombre: 'Ir al parque',
          descripcion: 'Con pelota',
          fecha: jueves,
          horaInicio: DateTime(2026, 12, 10, 17, 0),
          horaFinal: DateTime(2026, 12, 10, 18, 0),
        );

        expect(error, isNull);
        expect(repo.tareas.length, 2);

        final guardada = vm.tareasOcioDe(jueves).single;
        expect(guardada.nombre, 'Ir al parque');
        expect(guardada.aulaId, Tarea.aulaTiempoLibre);
        expect(guardada.creadaPor, alumnoId);
        expect(guardada.alumnoIds, [alumnoId]);
        expect(guardada.esPropiaDeOcio(alumnoId), isTrue);

        // Aparece en la agenda del alumno fuera del horario lectivo (franja tarde)
        vm.setFranja(FranjaDia.manana);
        expect(vm.tasks.map((t) => t.nombre), ['Taller de lectura']);

        vm.setFranja(FranjaDia.tarde);
        expect(vm.tasks.map((t) => t.nombre), ['Ir al parque']);
      },
    );

    test(
      'impide solapar una tarea de ocio con el horario lectivo o una tarea escolar',
      () async {
        final actividadEscolarTarde = tareaEscolar(
          id: 'esc_tarde',
          nombre: 'Excursión del centro',
          horaInicio: 17,
          horaFin: 18,
        );
        final repo = _FakeTareaRepository([
          tareaEscolar(),
          actividadEscolarTarde,
        ]);
        final vm = await crearVm(repo: repo);
        addTearDown(vm.dispose);

        // Intento 1: en pleno horario lectivo (10:00 - 11:00)
        final errLectivo = await vm.crearTareaOcio(
          nombre: 'Jugar',
          fecha: jueves,
          horaInicio: DateTime(2026, 12, 10, 10, 0),
          horaFinal: DateTime(2026, 12, 10, 11, 0),
        );
        expect(errLectivo, contains('08:30 a 14:00'));
        expect(repo.tareas.length, 2);

        // Intento 2: solape parcial (13:30 - 15:00)
        final errParcial = await vm.crearTareaOcio(
          nombre: 'Comer fuera',
          fecha: jueves,
          horaInicio: DateTime(2026, 12, 10, 13, 30),
          horaFinal: DateTime(2026, 12, 10, 15, 0),
        );
        expect(errParcial, isNotNull);
        expect(repo.tareas.length, 2);

        // Intento 3: solapa con una actividad escolar asignada por el profesor
        final errActividad = await vm.crearTareaOcio(
          nombre: 'Ir al parque',
          fecha: jueves,
          horaInicio: DateTime(2026, 12, 10, 17, 15),
          horaFinal: DateTime(2026, 12, 10, 18, 15),
        );
        expect(errActividad, contains('Excursión del centro'));
        expect(repo.tareas.length, 2);
      },
    );

    test(
      'permite editar y borrar actividades propias de ocio pero no tareas del profesor',
      () async {
        final escolar = tareaEscolar();
        final repo = _FakeTareaRepository([escolar]);
        final vm = await crearVm(repo: repo);
        addTearDown(vm.dispose);

        await vm.crearTareaOcio(
          nombre: 'Pintar',
          fecha: jueves,
          horaInicio: DateTime(2026, 12, 10, 16, 0),
          horaFinal: DateTime(2026, 12, 10, 17, 0),
        );
        final creada = vm.tareasOcioDe(jueves).single;

        // No puede mover su tarea al horario escolar
        final errMover = await vm.actualizarTareaOcio(
          creada.copyWith(
            horaInicio: DateTime(2026, 12, 10, 11, 0),
            horaFinal: DateTime(2026, 12, 10, 12, 0),
          ),
        );
        expect(errMover, isNotNull);

        // Sí puede editar dentro de su tiempo libre
        final errOk = await vm.actualizarTareaOcio(
          creada.copyWith(nombre: 'Pintar acuarelas'),
        );
        expect(errOk, isNull);
        expect(vm.tareasOcioDe(jueves).single.nombre, 'Pintar acuarelas');

        // No puede editar ni borrar la tarea del profesor
        expect(await vm.actualizarTareaOcio(escolar), isNotNull);
        expect(await vm.eliminarTareaOcio(escolar.id), isFalse);

        // Sí puede borrar su actividad propia
        expect(await vm.eliminarTareaOcio(creada.id), isTrue);
        expect(vm.tareasOcioDe(jueves), isEmpty);
      },
    );

    test(
      'un alumno sin acceso aprobado no puede habilitar Mi tiempo libre ni crear ocio',
      () async {
        final vm = await crearVm(accesoHabilitado: false);
        addTearDown(vm.dispose);

        expect(vm.tiempoLibreHabilitado, isFalse);

        final error = await vm.crearTareaOcio(
          nombre: 'Ir al parque',
          fecha: jueves,
          horaInicio: DateTime(2026, 12, 10, 17, 0),
          horaFinal: DateTime(2026, 12, 10, 18, 0),
        );
        expect(error, contains('No tienes acceso'));
      },
    );

    testWidgets(
      'flujo completo en AgendaPage: la tarde es Mi tiempo libre, se crea una actividad y se ve ahí',
      (tester) async {
        configurarPantalla(tester);
        final repo = _FakeTareaRepository([
          Tarea(
            id: 'esc_hoy',
            nombre: 'Asamblea escolar',
            descripcion: '',
            fecha: DateTime.now(),
            horario: 'mañana',
            horaInicio: DateTime(
              DateTime.now().year,
              DateTime.now().month,
              DateTime.now().day,
              9,
              30,
            ),
            horaFinal: DateTime(
              DateTime.now().year,
              DateTime.now().month,
              DateTime.now().day,
              10,
              30,
            ),
            aulaId: 'Aula 1',
            creadaPor: 'profe_1',
            alumnoIds: const [alumnoId],
            valoraciones: {
              alumnoId: ValoracionTarea(
                emocionId: 'contento',
                fecha: DateTime.now(),
              ),
            },
          ),
        ]);
        addTearDown(repo.dispose);

        await tester.pumpWidget(
          ChangeNotifierProvider<AuthViewModel>.value(
            value: _FakeAuthViewModel(alumnoConAcceso),
            child: MaterialApp(
              theme: AppTheme.build(tema: TemaColor.azul),
              home: AgendaPage(tareaRepository: repo),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        // Mi tiempo libre ya no está arriba: es la tarde de la agenda
        expect(find.byType(BotonTiempoLibre), findsNothing);
        if (DateTime.now().hour < FranjaDia.horaInicioTarde) {
          await tester.tap(find.text('Tarde'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
        }
        // Por la tarde: Nueva actividad, Mis amigos y Día completado
        expect(find.text('Día completado'), findsOneWidget);
        expect(find.text('Mis amigos'), findsOneWidget);
        expect(find.text('Menú del comedor'), findsNothing);
        expect(find.text('Mi galería'), findsOneWidget);

        await tester.tap(find.text('Nueva actividad'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        await tester.enterText(find.byType(TextField).first, 'Ir al parque');
        await tester.pump(const Duration(milliseconds: 650));

        await tester.tap(find.text('AÑADIR'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 400));

        // Queda guardada y sale como tarjeta en la tarde
        expect(find.text('Ir al parque'), findsOneWidget);
        expect(
          repo.tareas.any(
            (t) =>
                t.nombre == 'Ir al parque' && t.aulaId == Tarea.aulaTiempoLibre,
          ),
          isTrue,
        );

        // La tarea escolar de la mañana no sale en la tarde
        expect(find.text('Asamblea escolar'), findsNothing);

        // Al pulsar el plan salen sus opciones, sin pasos ni valoración
        await tester.tap(find.text('Ir al parque'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Ya lo he hecho'), findsOneWidget);
        expect(find.text('Subir fotos'), findsOneWidget);
        expect(find.text('Cambiar'), findsOneWidget);
        expect(find.text('Borrar'), findsOneWidget);
        await tester.tap(find.text('Ya lo he hecho'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('¿Cómo te has sentido?'), findsNothing);
        expect(find.text('Todavía no lo he hecho'), findsOneWidget);
        await tester.tap(find.byKey(const Key('plan_volver')));
        await tester.pump();

        // Mis amigos se abre en la caja
        await tester.tap(find.text('Mis amigos'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(MiTiempoLibrePage), findsOneWidget);

        // Al pulsarlo otra vez se vuelve a las actividades
        await tester.tap(find.text('Mis amigos'));
        await tester.pump();
        expect(find.byType(MiTiempoLibrePage), findsNothing);
        expect(find.text('Ir al parque'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'el diálogo avisa e impide guardar si solapa con horario escolar o actividad lectiva',
      (tester) async {
        configurarPantalla(tester);
        // Usamos fecha fija jueves lectivo 10/12/2026
        final repoJueves = _FakeTareaRepository([
          tareaEscolar(
            id: 'esc_jueves_tarde',
            nombre: 'Taller de música',
            horaInicio: 16,
            horaFin: 17,
          ),
        ]);
        final vmJueves = construirVm(
          repo: repoJueves,
          today: DateTime(2026, 12, 10, 16, 0),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: Builder(
              builder: (ctx) => Scaffold(
                body: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FilledButton(
                        onPressed: () => mostrarTareaOcio(
                          ctx,
                          vm: vmJueves,
                          diaInicial: jueves,
                        ),
                        child: const Text('Abrir nueva'),
                      ),
                      FilledButton(
                        onPressed: () => mostrarTareaOcio(
                          ctx,
                          vm: vmJueves,
                          tareaExistente: Tarea(
                            id: 'ocio_edit',
                            nombre: 'Jugar',
                            descripcion: '',
                            fecha: jueves,
                            horario: 'mañana',
                            horaInicio: DateTime(2026, 12, 10, 10, 0),
                            horaFinal: DateTime(2026, 12, 10, 11, 0),
                            aulaId: Tarea.aulaTiempoLibre,
                            creadaPor: alumnoId,
                            alumnoIds: const [alumnoId],
                          ),
                        ),
                        child: const Text('Abrir en lectivo'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        // 1. Solape con actividad escolar concreta en franja por defecto (16:00-17:00)
        await tester.tap(find.text('Abrir nueva'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.textContaining('Taller de música'), findsOneWidget);
        final btnAnadir = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, 'AÑADIR'),
        );
        expect(btnAnadir.onPressed, isNull);

        await tester.tap(find.text('Cancelar'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump();

        // 2. Solape con horario escolar lectivo (10:00-11:00) y recuperación rápida a las 16:00
        await tester.tap(find.text('Abrir en lectivo'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.textContaining('08:30 a 14:00'), findsOneWidget);
        final btnGuardarBloqueado = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, 'GUARDAR'),
        );
        expect(btnGuardarBloqueado.onPressed, isNull);

        await tester.pumpWidget(const SizedBox());
        vmJueves.dispose();
      },
    );

    testWidgets(
      'permite editar y borrar una actividad desde MiTiempoLibrePage',
      (tester) async {
        configurarPantalla(tester);
        final actividad = Tarea(
          id: 'ocio_1',
          nombre: 'Ir al parque',
          descripcion: 'Tarde libre',
          fecha: jueves,
          horario: 'tarde',
          horaInicio: DateTime(2026, 12, 10, 17, 0),
          horaFinal: DateTime(2026, 12, 10, 18, 0),
          aulaId: Tarea.aulaTiempoLibre,
          creadaPor: alumnoId,
          alumnoIds: const [alumnoId],
        );
        final repo = _FakeTareaRepository([actividad]);
        final userRepo = _FakeUsuarioRepository([alumnoConAcceso]);
        addTearDown(repo.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: MiTiempoLibrePage(
              yo: alumnoConAcceso,
              amistades: AmistadRepository(),
              usuarios: userRepo,
              tareas: repo,
              ahora: () => ahoraTarde,
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        expect(find.text('Ir al parque'), findsOneWidget);

        // Editar nombre
        await tester.tap(find.text('Editar'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        // Sale como ventana encima (igual que Nueva tarea), sin scroll
        expect(find.byType(Dialog), findsOneWidget);
        expect(find.byType(SingleChildScrollView), findsNothing);

        await tester.enterText(find.byType(TextField).first, 'Ir al cine');
        await tester.pump(const Duration(milliseconds: 650));

        await tester.tap(find.text('GUARDAR'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.text('Ir al cine'), findsOneWidget);
        expect(repo.tareas.single.nombre, 'Ir al cine');

        // Borrar con confirmación
        await tester.tap(find.text('Borrar'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(Dialog), findsNothing);
        expect(find.byType(AlertDialog), findsNothing);

        await tester.tap(find.text('Sí, borrar'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.text('Ir al cine'), findsNothing);
        expect(
          find.text('No tienes actividades de tiempo libre todavía.'),
          findsOneWidget,
        );
        expect(repo.tareas, isEmpty);

        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'MiTiempoLibrePage pagina planes sin scroll y TareaOcioDialog cabe sin SingleChildScrollView',
      (tester) async {
        configurarPantalla(tester);
        final actividades = [
          for (var i = 1; i <= 4; i++)
            Tarea(
              id: 'ocio_$i',
              nombre: 'Actividad $i',
              descripcion: '',
              fecha: jueves,
              horario: 'tarde',
              horaInicio: DateTime(2026, 12, 10, 15 + i, 0),
              horaFinal: DateTime(2026, 12, 10, 16 + i, 0),
              aulaId: Tarea.aulaTiempoLibre,
              creadaPor: alumnoId,
              alumnoIds: const [alumnoId],
            ),
        ];
        final repo = _FakeTareaRepository(actividades);
        final userRepo = _FakeUsuarioRepository([alumnoConAcceso]);
        addTearDown(repo.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: MiTiempoLibrePage(
              yo: alumnoConAcceso,
              amistades: AmistadRepository(),
              usuarios: userRepo,
              tareas: repo,
              ahora: () => ahoraTarde,
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        expect(find.byType(ListView), findsNothing);
        expect(find.byType(SingleChildScrollView), findsNothing);
        expect(find.byType(FlechaPagina), findsNWidgets(2));
        expect(find.byType(PuntosPagina), findsOneWidget);
        expect(find.text('Actividad 1'), findsOneWidget);
        expect(find.text('Actividad 4'), findsNothing);

        await tester.tap(find.widgetWithIcon(FlechaPagina, Icons.chevron_right));
        await tester.pump();
        expect(find.text('Actividad 4'), findsOneWidget);

        await tester.tap(find.text('Nueva actividad'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        // Sale como ventana encima (igual que Nueva tarea), sin scroll
        expect(find.byType(Dialog), findsOneWidget);
        expect(find.byType(SingleChildScrollView), findsNothing);

        // Selector horario inline sin popups (saltos de 15 min)
        await tester.tap(find.byTooltip('Sumar 15 minutos al inicio'));
        await tester.pump();
        expect(find.text('16:15'), findsOneWidget);
        expect(find.text('17:15'), findsOneWidget);
        // Sin otra ventana encima: solo la de la actividad
        expect(find.byType(Dialog), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
      },
    );
  });
}
