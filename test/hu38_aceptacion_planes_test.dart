import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:manu/core/app_theme.dart';
import 'package:manu/data/agenda_repository.dart';
import 'package:manu/data/amistad_repository.dart';
import 'package:manu/data/audio_service.dart';
import 'package:manu/data/notificacion_repository.dart';
import 'package:manu/data/avisos_tareas_service.dart';
import 'package:manu/data/tarea_repository.dart';
import 'package:manu/data/usuario_repository.dart';
import 'package:manu/models/estado_acceso_tiempo_libre.dart';
import 'package:manu/models/notificacion.dart';
import 'package:manu/models/pictograma.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/viewmodels/agenda_view_model.dart';
import 'package:manu/views/notificaciones_page.dart';
import 'package:manu/views/widgets/boton_avisos.dart';
import 'package:manu/views/widgets/foco_aviso.dart';
import 'package:material_ui/material_ui.dart';

class _FakeTareaRepository extends TareaRepository {
  _FakeTareaRepository([List<Tarea>? iniciales])
    : tareas = List<Tarea>.from(iniciales ?? const []);

  final List<Tarea> tareas;
  final _cambios = StreamController<void>.broadcast();

  void _notificar() {
    if (!_cambios.isClosed) _cambios.add(null);
  }

  List<Tarea> _tareasDe(String alumnoId) => tareas
      .where((t) => t.alumnoIds.contains(alumnoId) && t.puedeParticipar(alumnoId))
      .toList()
    ..sort((a, b) => a.horaInicio.compareTo(b.horaInicio));

  @override
  Stream<List<Tarea>> streamTareasAlumnoDesde(String alumnoId, DateTime desde) {
    return Stream<List<Tarea>>.multi((controller) {
      controller.add(_tareasDe(alumnoId));
      final sub = _cambios.stream.listen((_) {
        if (!controller.isClosed) {
          controller.add(_tareasDe(alumnoId));
        }
      });
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Future<bool> aceptarInvitacionOcio({
    required String tareaId,
    required String alumnoId,
  }) async {
    final idx = tareas.indexWhere((t) => t.id == tareaId);
    if (idx == -1) return false;
    final actual = tareas[idx];
    if (!actual.alumnoIds.contains(alumnoId)) {
      tareas[idx] = actual.copyWith(alumnoIds: [...actual.alumnoIds, alumnoId]);
      _notificar();
    }
    return true;
  }

  Future<void> dispose() => _cambios.close();
}

class _FakeUsuarioRepository extends UsuarioRepository {
  _FakeUsuarioRepository(this.usuarios);

  final List<Usuario> usuarios;

  @override
  Future<Usuario?> obtenerUsuarioPorId(String id) async {
    return usuarios.where((u) => u.id == id).firstOrNull;
  }

  @override
  Stream<Usuario?> streamUsuario(String id) {
    return Stream.value(usuarios.where((u) => u.id == id).firstOrNull);
  }
}

class _FakeNotificacionService extends NotificacionRepository {
  final List<Notificacion> notificaciones = [];
  final _cambios = StreamController<void>.broadcast();
  int _seq = 0;

  void _emitir() {
    if (!_cambios.isClosed) _cambios.add(null);
  }

  List<Notificacion> _deAlumno(String idAlumno) =>
      notificaciones.where((n) => n.idAlumnos.contains(idAlumno)).toList()
        ..sort((a, b) => b.fecha.compareTo(a.fecha));

  @override
  Future<void> guardarNotificacionEnBD(Notificacion notificacion) async {
    if (notificacion.idNotificacion.isEmpty) {
      notificacion.idNotificacion = 'noti_${++_seq}';
    }
    notificaciones.add(notificacion);
    _emitir();
  }

  @override
  Stream<List<Notificacion>> watchNotificacionesAlumno(String idAlumno) {
    return Stream<List<Notificacion>>.multi((controller) {
      controller.add(_deAlumno(idAlumno));
      final sub = _cambios.stream.listen((_) {
        if (!controller.isClosed) {
          controller.add(_deAlumno(idAlumno));
        }
      });
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Future<void> marcarComoLeida(String idNotificacion, String usuarioId) async {
    for (final n in notificaciones) {
      if (n.idNotificacion == idNotificacion &&
          !n.leidaPor.contains(usuarioId)) {
        n.leidaPor = [...n.leidaPor, usuarioId];
      }
    }
    _emitir();
  }

  Future<void> dispose() => _cambios.close();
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
  final List<String> leidos = [];

  @override
  Future<void> reproducirExito() async {}

  @override
  Future<void> leerTexto(String texto) async {
    leidos.add(texto);
  }
}

void main() {
  final futuro = DateTime.now().add(const Duration(days: 1));
  final diaPlan = DateTime(futuro.year, futuro.month, futuro.day);
  final hoy = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
    16,
    0,
  );

  const emisor = Usuario(
    id: 'alum_1',
    nombreUsuario: 'lucia',
    nombre: 'Lucía',
    rol: RolUsuario.alumno,
    accesoTiempoLibre: EstadoAccesoTiempoLibre.aprobado,
    amigosIds: ['alum_2'],
  );

  const receptor = Usuario(
    id: 'alum_2',
    nombreUsuario: 'mateo',
    nombre: 'Mateo',
    rol: RolUsuario.alumno,
    accesoTiempoLibre: EstadoAccesoTiempoLibre.aprobado,
    amigosIds: ['alum_1'],
  );

  final roster = [emisor, receptor];

  Tarea crearPlanOcio() {
    return Tarea(
      id: 'ocio_1',
      nombre: 'Ir al parque',
      descripcion: 'Llevar el balón',
      fecha: diaPlan,
      horario: 'tarde',
      horaInicio: diaPlan.add(const Duration(hours: 18)),
      horaFinal: diaPlan.add(const Duration(hours: 19)),
      aulaId: Tarea.aulaTiempoLibre,
      creadaPor: emisor.id,
      alumnoIds: [emisor.id],
      pictogramas: const [Pictograma(idPictograma: '2869', nombre: 'parque')],
    );
  }

  Future<AmistadRepository> crearEntornoConInvitacion({
    required _FakeTareaRepository tareaRepo,
    required _FakeNotificacionService notiService,
    required Tarea plan,
  }) async {
    final repo = AmistadRepository(
      notificaciones: notiService,
      tareas: tareaRepo,
      ahora: () => diaPlan.add(const Duration(hours: 15)),
    );
    final sol = await repo.enviarSolicitud(de: emisor, para: receptor);
    await repo.responderSolicitud(solicitud: sol, yo: receptor, aceptar: true);
    await repo.invitarAmigos(anfitrion: emisor, plan: plan, amigos: [receptor]);
    return repo;
  }

  void configurarPantalla(WidgetTester tester) {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  group('HU 38 - Recepción y aceptación de planes', () {
    testWidgets(
      'el alumno receptor recibe notificación visual y sonora accesible al llegar una invitación',
      (tester) async {
        configurarPantalla(tester);
        final plan = crearPlanOcio();
        final tareaRepo = _FakeTareaRepository([plan]);
        final notiService = _FakeNotificacionService();
        final amistades = AmistadRepository(
          notificaciones: notiService,
          tareas: tareaRepo,
          ahora: () => diaPlan.add(const Duration(hours: 15)),
        );
        final audio = _FakeAudioService();

        final sol = await amistades.enviarSolicitud(de: emisor, para: receptor);
        await amistades.responderSolicitud(
          solicitud: sol,
          yo: receptor,
          aceptar: true,
        );
        notiService.notificaciones.clear();

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: Scaffold(
              body: BotonAvisos(
                usuario: receptor,
                servicio: notiService,
                audio: audio,
                amistades: amistades,
              ),
            ),
          ),
        );
        await tester.pump();

        await amistades.invitarAmigos(
          anfitrion: emisor,
          plan: plan,
          amigos: [receptor],
        );
        await tester.pump();
        await tester.pump();
        await tester.pump();

        // Aviso visual: foco, icono activo y parpadeo hacia naranja clarito
        expect(find.byType(FocoAviso), findsOneWidget);
        expect(find.byIcon(Icons.notifications_active), findsOneWidget);
        await tester.pump(BotonAvisos.duracionParpadeo);
        final colorCampana = tester
            .widget<Material>(
              find
                  .descendant(
                    of: find.byType(BotonAvisos),
                    matching: find.byType(Material),
                  )
                  .first,
            )
            .color;
        expect(colorCampana, colorAvisoPendiente);

        // Aviso sonoro accesible nombrando al amigo que invita
        expect(audio.leidos, [
          'Tienes una invitación nueva de Lucía: Lucía te invita',
        ]);

        await tester.pumpWidget(const SizedBox());
        await tareaRepo.dispose();
        await notiService.dispose();
      },
    );

    testWidgets(
      'al pulsar Aceptar con pictograma semáforo la actividad se sincroniza en la agenda del receptor',
      (tester) async {
        configurarPantalla(tester);
        final plan = crearPlanOcio();
        final tareaRepo = _FakeTareaRepository([plan]);
        final usuarioRepo = _FakeUsuarioRepository(roster);
        final notiService = _FakeNotificacionService();
        final amistades = await crearEntornoConInvitacion(
          tareaRepo: tareaRepo,
          notiService: notiService,
          plan: plan,
        );
        final audio = _FakeAudioService();

        final vmReceptor = AgendaViewModel(
          alumnoId: receptor.id,
          repository: AgendaRepository(),
          tareaRepository: tareaRepo,
          notificaciones: _FakeNotificationService(),
          usuarioRepository: usuarioRepo,
          audioService: audio,
          tiempoLibreHabilitado: true,
          today: hoy,
        );
        await tester.pump();
        expect(vmReceptor.tareasOcioDe(diaPlan), isEmpty);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: NotificacionesPage(
              alumno: receptor,
              servicio: notiService,
              usuarioRepository: usuarioRepo,
              amistades: amistades,
              audio: audio,
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        expect(find.text('Invitación'), findsOneWidget);

        await tester.tap(find.textContaining('Ir al parque'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump();

        // Pantalla completa sin diálogo ni scroll y con botones semáforo pulgar arriba/abajo
        expect(find.byType(Dialog), findsNothing);
        expect(find.byType(SingleChildScrollView), findsNothing);
        expect(find.text('ACEPTAR'), findsOneWidget);
        expect(find.text('RECHAZAR'), findsOneWidget);
        expect(find.byIcon(Icons.thumb_up_rounded), findsOneWidget);
        expect(find.byIcon(Icons.thumb_down_rounded), findsOneWidget);

        final matAceptar = tester.widget<Material>(
          find
              .ancestor(of: find.text('ACEPTAR'), matching: find.byType(Material))
              .first,
        );
        final matRechazar = tester.widget<Material>(
          find
              .ancestor(
                of: find.text('RECHAZAR'),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(matAceptar.color, AppPalette.azul.greenDark);
        expect(matRechazar.color, Colors.red.shade700);

        await tester.tap(find.text('ACEPTAR'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Sincronización automática en el repositorio y en la agenda personal
        expect(tareaRepo.tareas.single.alumnoIds, contains(receptor.id));
        expect(vmReceptor.tareasOcioDe(diaPlan).map((t) => t.id), ['ocio_1']);

        // Estado actualizado y confirmación enviada al emisor
        final inv = (await amistades.streamInvitacionesRecibidas(receptor.id).first).single;
        expect(inv.estaAceptada, isTrue);

        final respEmisor = notiService.notificaciones
            .where((n) => n.esRespuestaInvitacionOcio)
            .toList();
        expect(respEmisor, hasLength(1));
        expect(respEmisor.single.idAlumnos, [emisor.id]);
        expect(respEmisor.single.mensaje, contains('aceptado'));

        await tester.pumpWidget(const SizedBox());
        vmReceptor.dispose();
        await tareaRepo.dispose();
        await notiService.dispose();
      },
    );

    testWidgets(
      'al pulsar Rechazar envía un aviso respetuoso de declinación al emisor',
      (tester) async {
        configurarPantalla(tester);
        final plan = crearPlanOcio();
        final tareaRepo = _FakeTareaRepository([plan]);
        final usuarioRepo = _FakeUsuarioRepository(roster);
        final notiService = _FakeNotificacionService();
        final amistades = await crearEntornoConInvitacion(
          tareaRepo: tareaRepo,
          notiService: notiService,
          plan: plan,
        );
        final audio = _FakeAudioService();

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: NotificacionesPage(
              alumno: receptor,
              servicio: notiService,
              usuarioRepository: usuarioRepo,
              amistades: amistades,
              audio: audio,
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        await tester.tap(find.textContaining('Ir al parque'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump();

        await tester.tap(find.text('RECHAZAR'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // No se añade a la agenda del receptor
        expect(tareaRepo.tareas.single.alumnoIds, [emisor.id]);
        final inv = (await amistades.streamInvitacionesRecibidas(receptor.id).first).single;
        expect(inv.estaRechazada, isTrue);

        // El emisor recibe un aviso respetuoso en su bandeja
        final respuestas = notiService.notificaciones
            .where((n) => n.esRespuestaInvitacionOcio)
            .toList();
        expect(respuestas, hasLength(1));
        expect(respuestas.single.idAlumnos, [emisor.id]);
        expect(respuestas.single.emisorId, receptor.id);
        expect(respuestas.single.mensaje, contains('agradece la invitación'));
        expect(respuestas.single.mensaje, contains('no podrá asistir'));

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: NotificacionesPage(
              alumno: emisor,
              servicio: notiService,
              usuarioRepository: usuarioRepo,
              amistades: amistades,
              audio: audio,
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        expect(find.text('Respuesta'), findsOneWidget);
        expect(find.textContaining('agradece la invitación'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        await tareaRepo.dispose();
        await notiService.dispose();
      },
    );

    test(
      'impide aceptar planes caducados o responder dos veces sin duplicar avisos',
      () async {
        final plan = crearPlanOcio();
        final tareaRepo = _FakeTareaRepository([plan]);
        final notiService = _FakeNotificacionService();
        final repoNormal = await crearEntornoConInvitacion(
          tareaRepo: tareaRepo,
          notiService: notiService,
          plan: plan,
        );
        final inv =
            (await repoNormal.streamInvitacionesRecibidas(receptor.id).first).single;

        final cantidadInicial = notiService.notificaciones.length;

        // Plan ya pasado
        final repoCaducado = AmistadRepository(
          notificaciones: notiService,
          tareas: tareaRepo,
          ahora: () => diaPlan.add(const Duration(hours: 20)),
        );
        expect(
          () => repoCaducado.responderInvitacion(
            invitacion: inv,
            yo: receptor,
            aceptar: true,
          ),
          throwsA(isA<AmistadException>()),
        );
        expect(notiService.notificaciones.length, cantidadInicial);

        // Responder dos veces
        final contestada = await repoNormal.responderInvitacion(
          invitacion: inv,
          yo: receptor,
          aceptar: false,
        );
        expect(
          () => repoNormal.responderInvitacion(
            invitacion: contestada,
            yo: receptor,
            aceptar: true,
          ),
          throwsA(isA<AmistadException>()),
        );
        expect(
          notiService.notificaciones
              .where((n) => n.esRespuestaInvitacionOcio)
              .length,
          1,
        );

        await tareaRepo.dispose();
        await notiService.dispose();
      },
    );
  });
}
