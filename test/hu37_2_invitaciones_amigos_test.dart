import 'package:flutter_test/flutter_test.dart';
import 'package:manu/core/app_theme.dart';
import 'package:manu/data/agenda_repository.dart';
import 'package:manu/data/audio_service.dart';
import 'package:manu/data/notificacion_repository.dart';
import 'package:manu/data/notification_service.dart';
import 'package:manu/data/tarea_repository.dart';
import 'package:manu/data/usuario_repository.dart';
import 'package:manu/models/estado_acceso_tiempo_libre.dart';
import 'package:manu/models/notificacion.dart';
import 'package:manu/models/pictograma_clave.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/viewmodels/agenda_view_model.dart';
import 'package:manu/viewmodels/auth_view_model.dart';
import 'package:manu/views/notificaciones_page.dart';
import 'package:manu/views/widgets/mi_tiempo_libre_section.dart';
import 'package:manu/views/widgets/routine_section.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _FakeTareaRepository extends TareaRepository {
  _FakeTareaRepository([List<Tarea>? iniciales])
    : tareas = List<Tarea>.from(iniciales ?? const []);

  final List<Tarea> tareas;

  @override
  Stream<List<Tarea>> streamTareasAlumnoDesde(String alumnoId, DateTime desde) {
    return Stream.value(List<Tarea>.unmodifiable(tareas));
  }

  @override
  Future<void> actualizarTarea(Tarea tarea) async {
    final idx = tareas.indexWhere((t) => t.id == tarea.id);
    if (idx != -1) tareas[idx] = tarea;
  }
}

class _FakeUsuarioRepository extends UsuarioRepository {
  _FakeUsuarioRepository(this.usuarios);

  final List<Usuario> usuarios;

  @override
  Future<List<Usuario>> listarUsuarios({RolUsuario? filtroRol}) async {
    if (filtroRol != null) {
      return usuarios.where((u) => u.rol == filtroRol).toList();
    }
    return List<Usuario>.unmodifiable(usuarios);
  }

  @override
  Future<Usuario?> obtenerUsuarioPorId(String id) async {
    return usuarios.where((u) => u.id == id).firstOrNull;
  }

  @override
  Stream<Usuario?> streamUsuario(String id) {
    return Stream.value(usuarios.where((u) => u.id == id).firstOrNull);
  }
}

class _FakeNotificacionService extends NotificacionService {
  final List<Notificacion> enviadas = [];
  int _seq = 0;

  @override
  Future<void> guardarNotificacionEnBD(Notificacion notificacion) async {
    if (notificacion.idNotificacion.isEmpty) {
      notificacion.idNotificacion = 'noti_${++_seq}';
    }
    enviadas.add(notificacion);
  }

  @override
  Stream<List<Notificacion>> watchNotificacionesAlumno(String idAlumno) {
    return Stream.value(
      enviadas.where((n) => n.idAlumnos.contains(idAlumno)).toList(),
    );
  }

  @override
  Future<void> marcarComoLeida(String idNotificacion, String usuarioId) async {
    for (final n in enviadas) {
      if (n.idNotificacion == idNotificacion &&
          !n.leidaPor.contains(usuarioId)) {
        n.leidaPor = [...n.leidaPor, usuarioId];
      }
    }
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
  final jueves = DateTime(2026, 12, 10);
  final ahoraTarde = DateTime(2026, 12, 10, 16, 0);

  const emisor = Usuario(
    id: 'alum_1',
    nombreUsuario: 'alumno1',
    nombre: 'Usuario Alumno 1',
    rol: RolUsuario.alumno,
    accesoTiempoLibre: EstadoAccesoTiempoLibre.aprobado,
    amigosIds: ['amigo_1', 'amigo_bloqueado', 'amigo_suspendido'],
  );

  const amigoAutorizado = Usuario(
    id: 'amigo_1',
    nombreUsuario: 'amigo1',
    nombre: 'Usuario Amigo Autorizado',
    rol: RolUsuario.alumno,
    accesoTiempoLibre: EstadoAccesoTiempoLibre.aprobado,
  );

  const companeroFueraDeRed = Usuario(
    id: 'comp_1',
    nombreUsuario: 'comp1',
    nombre: 'Compañero Fuera De Red',
    rol: RolUsuario.alumno,
    accesoTiempoLibre: EstadoAccesoTiempoLibre.aprobado,
  );

  const amigoSinAcceso = Usuario(
    id: 'amigo_bloqueado',
    nombreUsuario: 'amigo_bloq',
    nombre: 'Usuario Amigo Bloqueado',
    rol: RolUsuario.alumno,
    accesoTiempoLibre: EstadoAccesoTiempoLibre.denegado,
  );

  const amigoSuspendido = Usuario(
    id: 'amigo_suspendido',
    nombreUsuario: 'amigo_susp',
    nombre: 'Usuario Amigo Suspendido',
    rol: RolUsuario.alumno,
    estado: EstadoCuenta.suspendida,
    accesoTiempoLibre: EstadoAccesoTiempoLibre.aprobado,
  );

  const profesor = Usuario(
    id: 'profe_1',
    nombreUsuario: 'profe1',
    nombre: 'Usuario Profesor 1',
    rol: RolUsuario.profesor,
  );

  final roster = [
    emisor,
    amigoAutorizado,
    companeroFueraDeRed,
    amigoSinAcceso,
    amigoSuspendido,
    profesor,
  ];

  Tarea crearActividad({List<String> invitadosIds = const []}) => Tarea(
    id: 'ocio_1',
    nombre: 'Ir al parque',
    descripcion: 'Partida de pelota',
    fecha: jueves,
    horario: 'tarde',
    horaInicio: DateTime(2026, 12, 10, 17, 0),
    horaFinal: DateTime(2026, 12, 10, 18, 0),
    aulaId: Tarea.aulaTiempoLibre,
    creadaPor: emisor.id,
    alumnoIds: [emisor.id],
    invitadosIds: invitadosIds,
  );

  AgendaViewModel construirVm({
    required TareaRepository tareaRepo,
    required UsuarioRepository usuarioRepo,
    required NotificacionService notiService,
  }) {
    return AgendaViewModel(
      alumnoId: emisor.id,
      repository: AgendaRepository(),
      tareaRepository: tareaRepo,
      notificaciones: _FakeNotificationService(),
      usuarioRepository: usuarioRepo,
      notificacionService: notiService,
      audioService: _FakeAudioService(),
      tiempoLibreHabilitado: true,
      today: ahoraTarde,
    );
  }

  void configurarPantalla(WidgetTester tester) {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
  }

  group('HU 37.2 - Invitaciones a amigos', () {
    test(
      'solo permite obtener e invitar a amigos activos dentro de la red autorizada',
      () async {
        final usuarioRepo = _FakeUsuarioRepository(roster);

        expect(emisor.puedeInvitarA(amigoAutorizado), isTrue);
        expect(emisor.puedeInvitarA(emisor), isFalse);
        expect(emisor.puedeInvitarA(companeroFueraDeRed), isFalse);
        expect(emisor.puedeInvitarA(amigoSinAcceso), isFalse);
        expect(emisor.puedeInvitarA(amigoSuspendido), isFalse);
        expect(emisor.puedeInvitarA(profesor), isFalse);

        final amigos = await usuarioRepo.getAmigosAutorizados(emisor);
        expect(amigos.map((u) => u.id), ['amigo_1']);

        // Si el alumno no restringe amigosIds aún, solo muestra activos con acceso aprobado
        final emisorSinLista = emisor.copyWith(amigosIds: const []);
        final redGeneral = await usuarioRepo.getAmigosAutorizados(
          emisorSinLista,
        );
        expect(
          redGeneral.map((u) => u.id),
          unorderedEquals(['amigo_1', 'comp_1']),
        );
      },
    );

    test(
      'invitarAmigosATarea crea notificaciones al receptor y evita duplicados',
      () async {
        final actividad = Tarea(
          id: 'ocio_1',
          nombre: 'Ir al parque',
          descripcion: '',
          fecha: jueves,
          horario: 'tarde',
          horaInicio: DateTime(2026, 12, 10, 17, 0),
          horaFinal: DateTime(2026, 12, 10, 18, 0),
          aulaId: Tarea.aulaTiempoLibre,
          creadaPor: emisor.id,
          alumnoIds: [emisor.id],
        );
        final tareaRepo = _FakeTareaRepository([actividad]);
        final usuarioRepo = _FakeUsuarioRepository(roster);
        final notiService = _FakeNotificacionService();
        final vm = construirVm(
          tareaRepo: tareaRepo,
          usuarioRepo: usuarioRepo,
          notiService: notiService,
        );
        addTearDown(vm.dispose);

        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);

        final res = await vm.invitarAmigosATarea(
          tarea: actividad,
          emisor: emisor,
          amigos: [amigoAutorizado, companeroFueraDeRed, amigoSinAcceso],
        );

        expect(res.error, isNull);
        expect(res.enviadas, 1);
        expect(notiService.enviadas.length, 1);

        final noti = notiService.enviadas.single;
        expect(noti.tipo, Notificacion.tipoInvitacionOcio);
        expect(noti.esInvitacionOcio, isTrue);
        expect(noti.idAlumnos, ['amigo_1']);
        expect(noti.emisorId, emisor.id);
        expect(noti.idTarea, 'ocio_1');
        expect(noti.mensaje, contains('Ir al parque'));

        expect(tareaRepo.tareas.single.invitadosIds, ['amigo_1']);

        // Reintentar invitar al mismo amigo ya invitado no envía duplicado
        final actualizada = tareaRepo.tareas.single;
        final resDup = await vm.invitarAmigosATarea(
          tarea: actualizada,
          emisor: emisor,
          amigos: [amigoAutorizado],
        );
        expect(resDup.enviadas, 0);
        expect(resDup.error, isNotNull);
        expect(notiService.enviadas.length, 1);
      },
    );

    testWidgets(
      'desde Mi tiempo libre selecciona amigos de su red autorizada y envía la invitación',
      (tester) async {
        configurarPantalla(tester);
        final actividad = crearActividad().copyWith(alumnoIds: [emisor.id]);
        final tareaRepo = _FakeTareaRepository([actividad]);
        final usuarioRepo = _FakeUsuarioRepository(roster);
        final notiService = _FakeNotificacionService();
        final vm = construirVm(
          tareaRepo: tareaRepo,
          usuarioRepo: usuarioRepo,
          notiService: notiService,
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthViewModel>.value(
                value: _FakeAuthViewModel(emisor),
              ),
              ChangeNotifierProvider<AgendaViewModel>.value(value: vm),
            ],
            child: MaterialApp(
              theme: AppTheme.build(tema: TemaColor.azul),
              home: const Scaffold(body: MiTiempoLibreSection()),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        expect(find.text('Ir al parque'), findsOneWidget);
        expect(find.text('Invitar amigos'), findsOneWidget);

        await tester.tap(find.text('Invitar amigos'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump();

        // Solo aparece el amigo autorizado, nunca compañeros fuera de red ni sin acceso
        expect(find.text('Usuario Amigo Autorizado'), findsOneWidget);
        expect(find.text('Compañero Fuera De Red'), findsNothing);
        expect(find.text('Usuario Amigo Bloqueado'), findsNothing);
        expect(find.text('Usuario Amigo Suspendido'), findsNothing);
        expect(find.text('Usuario Profesor 1'), findsNothing);

        await tester.tap(find.text('Usuario Amigo Autorizado'));
        await tester.pump();

        await tester.tap(find.text('ENVIAR INVITACIÓN'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump();

        expect(notiService.enviadas.length, 1);
        expect(notiService.enviadas.single.idAlumnos, ['amigo_1']);
        expect(find.text('1 invitado'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        vm.dispose();
      },
    );

    testWidgets(
      'la invitación enviada aparece en la bandeja de notificaciones del receptor',
      (tester) async {
        configurarPantalla(tester);
        final actividad = crearActividad().copyWith(alumnoIds: [emisor.id]);
        final tareaRepo = _FakeTareaRepository([actividad]);
        final usuarioRepo = _FakeUsuarioRepository(roster);
        final notiService = _FakeNotificacionService();
        final vm = construirVm(
          tareaRepo: tareaRepo,
          usuarioRepo: usuarioRepo,
          notiService: notiService,
        );

        await vm.invitarAmigosATarea(
          tarea: actividad,
          emisor: emisor,
          amigos: [amigoAutorizado],
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: NotificacionesPage(
              alumno: amigoAutorizado,
              servicio: notiService,
              usuarioRepository: usuarioRepo,
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        expect(find.text('Mis avisos'), findsOneWidget);
        expect(find.text('Invitación'), findsOneWidget);
        expect(find.text('Usuario Alumno 1'), findsOneWidget);
        expect(find.textContaining('Ir al parque'), findsOneWidget);

        // Al pulsar se abre el detalle y se marca como leída
        await tester.tap(find.textContaining('Ir al parque'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('ENTENDIDO'), findsOneWidget);
        expect(
          notiService.enviadas.single.estaLeidaPor(amigoAutorizado.id),
          isTrue,
        );

        await tester.pumpWidget(const SizedBox());
        vm.dispose();
      },
    );

    testWidgets(
      'InvitarAmigosDialog pagina la lista de amigos sin scroll cuando hay más de 4',
      (tester) async {
        configurarPantalla(tester);
        final amigos = [
          for (var i = 1; i <= 6; i++)
            Usuario(
              id: 'amigo_$i',
              nombreUsuario: 'amigo$i',
              nombre: 'Amigo Autorizado $i',
              rol: RolUsuario.alumno,
              accesoTiempoLibre: EstadoAccesoTiempoLibre.aprobado,
            ),
        ];
        final emisorMuchos = Usuario(
          id: emisor.id,
          nombreUsuario: emisor.nombreUsuario,
          nombre: emisor.nombre,
          rol: RolUsuario.alumno,
          accesoTiempoLibre: EstadoAccesoTiempoLibre.aprobado,
          amigosIds: amigos.map((a) => a.id).toList(),
        );
        final actividad = crearActividad();
        final tareaRepo = _FakeTareaRepository([actividad]);
        final usuarioRepo = _FakeUsuarioRepository([emisorMuchos, ...amigos]);
        final notiService = _FakeNotificacionService();
        final vm = AgendaViewModel(
          alumnoId: emisorMuchos.id,
          repository: AgendaRepository(),
          tareaRepository: tareaRepo,
          notificaciones: _FakeNotificationService(),
          usuarioRepository: usuarioRepo,
          notificacionService: notiService,
          audioService: _FakeAudioService(),
          tiempoLibreHabilitado: true,
          today: ahoraTarde,
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthViewModel>.value(
                value: _FakeAuthViewModel(emisorMuchos),
              ),
              ChangeNotifierProvider<AgendaViewModel>.value(value: vm),
            ],
            child: MaterialApp(
              theme: AppTheme.build(tema: TemaColor.azul),
              home: const Scaffold(body: MiTiempoLibreSection()),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        await tester.tap(find.text('Invitar amigos'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump();

        expect(find.byType(SingleChildScrollView), findsNothing);
        expect(find.byType(FlechaPagina), findsNWidgets(2));
        expect(find.byType(PuntosPagina), findsOneWidget);
        expect(find.text('Amigo Autorizado 1'), findsOneWidget);
        expect(find.text('Amigo Autorizado 5'), findsNothing);

        await tester.tap(find.widgetWithIcon(FlechaPagina, Icons.chevron_right));
        await tester.pump();
        expect(find.text('Amigo Autorizado 5'), findsOneWidget);
        expect(find.text('Amigo Autorizado 6'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        vm.dispose();
      },
    );
  });
}
