import 'package:flutter_test/flutter_test.dart';
import 'package:manu/core/app_theme.dart';
import 'package:manu/core/tamanos.dart';
import 'package:manu/data/agenda_repository.dart';
import 'package:manu/data/amistad_repository.dart';
import 'package:manu/data/audio_service.dart';
import 'package:manu/data/menu_repository.dart';
import 'package:manu/data/notificacion_repository.dart' as repo_noti;
import 'package:manu/data/avisos_tareas_service.dart';
import 'package:manu/data/tarea_repository.dart';
import 'package:manu/data/usuario_repository.dart';
import 'package:manu/models/ajustes_letra.dart';
import 'package:manu/models/ajustes_motricidad.dart';
import 'package:manu/models/estado_acceso_tiempo_libre.dart';
import 'package:manu/models/invitacion_plan.dart';
import 'package:manu/models/menu.dart';
import 'package:manu/models/notificacion.dart';
import 'package:manu/models/orientacion_dia.dart';
import 'package:manu/models/paso.dart';
import 'package:manu/models/solicitud_amistad.dart';
import 'package:manu/models/tamano_letra.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/models/tipo_letra.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/models/valoracion.dart';
import 'package:manu/viewmodels/agenda_view_model.dart';
import 'package:manu/viewmodels/auth_view_model.dart';
import 'package:manu/viewmodels/motricidad_view_model.dart';
import 'package:manu/viewmodels/theme_view_model.dart';
import 'package:manu/views/agenda_page.dart';
import 'package:manu/views/alumno/mi_tiempo_libre_page.dart';
import 'package:manu/views/notificaciones_page.dart';
import 'package:manu/views/valoracion_tarea_page.dart';
import 'package:manu/views/widgets/crear_tarea_dialog.dart';
import 'package:manu/views/widgets/barra_fecha.dart';
import 'package:manu/views/widgets/invitar_amigos_dialog.dart';
import 'package:manu/views/widgets/menu_perfil.dart';
import 'package:manu/views/widgets/seccion_menu.dart';
import 'package:manu/views/widgets/preferencias_dialog.dart';
import 'package:manu/views/widgets/proponer_alternativa_dialog.dart';
import 'package:manu/views/widgets/responder_aviso_dialog.dart';
import 'package:manu/views/widgets/seccion_rutina.dart';
import 'package:manu/views/widgets/tarea_ocio_dialog.dart';
import 'package:manu/views/widgets/vista_semanal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _FakeAuthViewModel extends ChangeNotifier implements AuthViewModel {
  _FakeAuthViewModel(this.usuario);

  @override
  final Usuario? usuario;

  @override
  bool get inicializando => false;

  @override
  bool get cargando => false;

  @override
  String? get error => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeTareaRepository extends TareaRepository {
  _FakeTareaRepository(this.tareas);

  final List<Tarea> tareas;

  @override
  Stream<List<Tarea>> streamTareasAlumnoDesde(String alumnoId, DateTime d) =>
      Stream.value(tareas);

  @override
  Stream<List<Tarea>> streamTareasAlumnoSemana(
    String alumnoId,
    DateTime lunes,
  ) => Stream.value(tareas);

  @override
  Stream<Map<DateTime, ValoracionTarea>> streamValoracionesDiaSemana(
    String alumnoId,
    DateTime lunes,
  ) => Stream.value(const {});

  final List<Tarea> guardadas = [];

  @override
  Future<String> guardarTarea(Tarea tarea) async {
    guardadas.add(tarea);
    return 't_guardada_${guardadas.length}';
  }
}

class _FakeAudioService extends AudioService {
  final List<String> leidos = [];

  @override
  Future<void> leerTexto(String texto) async {
    leidos.add(texto);
  }

  @override
  Future<void> detenerTodo() async {}

  @override
  Future<void> reproducirExito() async {}
}

class _FakeNotificationService extends AvisosTareasService {
  @override
  Future<void> init() async {}
}

class _FakeMenuRepository extends MenuRepository {
  _FakeMenuRepository(this.menuHoy, this.menusSemana);

  final Menu menuHoy;
  final List<Menu> menusSemana;

  @override
  Stream<Menu?> watchMenuDeHoy(String comedorId) => Stream.value(menuHoy);

  @override
  Stream<List<Menu>> watchMenusSemana(String comedorId, DateTime lunes) =>
      Stream.value(menusSemana);
}

class _FakeNotificacionService extends repo_noti.NotificacionRepository {
  _FakeNotificacionService(this.lista);

  final List<Notificacion> lista;

  @override
  Stream<List<Notificacion>> watchNotificacionesAlumno(String idAlumno) =>
      Stream.value(lista);
}

class _FakeUsuarioRepository extends UsuarioRepository {
  @override
  Future<Usuario?> obtenerUsuarioPorId(String id) async => null;

  @override
  Stream<List<Usuario>> streamUsuariosConAgenda() => Stream.value(const []);
}

class _FakeAmistadRepository extends AmistadRepository {
  _FakeAmistadRepository({this.invitacion});

  final InvitacionPlan? invitacion;
  String? propuestaActividad;
  String? propuestaLugar;

  @override
  Stream<List<SolicitudAmistad>> streamSolicitudes(String usuarioId) =>
      Stream.value(const []);

  @override
  Stream<List<InvitacionPlan>> streamInvitacionesEnviadas(String usuarioId) =>
      Stream.value(const []);

  @override
  Future<InvitacionPlan?> obtenerInvitacion(String id) async => invitacion;

  @override
  Future<InvitacionPlan> proponerAlternativa({
    required InvitacionPlan invitacion,
    required Usuario yo,
    String? actividad,
    String? lugar,
  }) async {
    propuestaActividad = actividad;
    propuestaLugar = lugar;
    return invitacion;
  }
}

const _alumnaSoloPictos = Usuario(
  id: 'alum_picto',
  nombreUsuario: 'lola',
  nombre: 'Lola',
  rol: RolUsuario.alumno,
  preferenciaVisualizacion: Usuario.vistaSemanal,
  ajustesLetra: AjustesLetra(soloPictogramas: true),
);

List<Tarea> _tareasDeEjemplo() {
  final hoy = DateTime.now();
  final d = DateTime(hoy.year, hoy.month, hoy.day);
  return [
    Tarea(
      id: 't1',
      nombre: 'Asamblea matinal',
      descripcion: 'Buenos días en el aula',
      fecha: d,
      horario: 'mañana',
      horaInicio: d.add(const Duration(hours: 9)),
      horaFinal: d.add(const Duration(hours: 10)),
      aulaId: 'Aula 1',
      creadaPor: 'profe_1',
      alumnoIds: const ['alum_picto'],
      pasos: const [
        Paso(id: 'p1', descripcion: 'Sentarse en círculo', orden: 1),
      ],
    ),
    Tarea(
      id: 't2',
      nombre: 'Recreo en el patio',
      descripcion: 'Jugar con los compañeros',
      fecha: d,
      horario: 'mañana',
      horaInicio: d.add(const Duration(hours: 11)),
      horaFinal: d.add(const Duration(hours: 12)),
      aulaId: 'Patio',
      creadaPor: 'profe_1',
      alumnoIds: const ['alum_picto'],
    ),
  ];
}

void main() {
  group('Modelo AjustesLetra y OrientacionDia', () {
    test('AjustesLetra soporta soloPictogramas en copyWith, fromMap, toMap e igualdad', () {
      const def = AjustesLetra();
      expect(def.soloPictogramas, isFalse);

      final modificado = def.copyWith(
        tamano: TamanoLetra.grande,
        tipo: TipoLetra.escolar,
        soloPictogramas: true,
      );
      expect(modificado.soloPictogramas, isTrue);

      final map = modificado.toMap();
      expect(map['soloPictogramas'], isTrue);

      final desdeMap = AjustesLetra.fromMap(map);
      expect(desdeMap, modificado);
      expect(desdeMap.hashCode, modificado.hashCode);
      expect(
        AjustesLetra.fromMap(const {'tamano': 'grande'}).soloPictogramas,
        isFalse,
      );
    });

    test('EstacionAnio.de devuelve la estación correcta y TiempoDia cubre los 4 estados', () {
      expect(EstacionAnio.de(DateTime(2026, 1, 15)), EstacionAnio.invierno);
      expect(EstacionAnio.de(DateTime(2026, 4, 10)), EstacionAnio.primavera);
      expect(EstacionAnio.de(DateTime(2026, 7, 20)), EstacionAnio.verano);
      expect(EstacionAnio.de(DateTime(2026, 10, 15)), EstacionAnio.otono);
      expect(EstacionAnio.de(DateTime(2026, 12, 25)), EstacionAnio.invierno);
      expect(TiempoDia.values, hasLength(4));
      expect(
        TiempoDia.values.map((e) => e.etiqueta),
        ['Soleado', 'Nublado', 'Lluvioso', 'Ventoso'],
      );
    });
  });

  group('Preferencias y tira EBO «Solo pictogramas»', () {
    testWidgets('mostrarPreferencias muestra Solo pictogramas y guarda el cambio', (
      tester,
    ) async {
      AjustesLetra? guardado;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(tema: TemaColor.azul),
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => mostrarPreferencias(
                  context,
                  titulo: 'Mis preferencias',
                  letra: const AjustesLetra(),
                  botones: const AjustesMotricidad(),
                  tema: TemaColor.azul,
                  altoContraste: false,
                  onLetra: (l) async {
                    guardado = l;
                    return true;
                  },
                  onBotones: (_) async => true,
                  onColores: (_, _) async => true,
                ),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();

      expect(find.text('Modo visual'), findsOneWidget);
      expect(find.text('Solo pictogramas'), findsOneWidget);

      await tester.tap(find.text('Solo pictogramas'));
      await tester.pumpAndSettle();

      expect(guardado?.soloPictogramas, isTrue);
    });

    testWidgets('BarraFecha en Solo pictogramas muestra L-D, número y ya no estación ni clima', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final audio = _FakeAudioService();
      final vm = AgendaViewModel(
        alumnoId: 'alum_picto',
        repository: AgendaRepository(),
        tareaRepository: _FakeTareaRepository(const []),
        notificaciones: _FakeNotificationService(),
        audioService: audio,
        today: DateTime(2026, 10, 15, 10),
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<AgendaViewModel>.value(
          value: vm,
          child: MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: const SoloPictogramasScope(
              activo: true,
              child: Scaffold(body: BarraFecha()),
            ),
          ),
        ),
      );
      await tester.pump();

      for (final d in ['L', 'M', 'X', 'J', 'V', 'S', 'D', '15']) {
        expect(find.text(d), findsOneWidget);
      }
      expect(find.text('Jueves 15 de octubre'), findsNothing);
      expect(find.text('Soleado'), findsNothing);
      // La estación y el tiempo se quitaron de la barra
      expect(find.bySemanticsLabel('Estación: Otoño'), findsNothing);
      expect(find.bySemanticsLabel('Lluvioso'), findsNothing);

      final semantics = tester.ensureSemantics();
      try {
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      } finally {
        semantics.dispose();
      }

      await tester.pumpWidget(const SizedBox.shrink());
      vm.dispose();
    });

    testWidgets('TarjetaTarea en Solo pictogramas oculta textos, mantiene semántica y lee en voz alta', (
      tester,
    ) async {
      final tarea = _tareasDeEjemplo().first;
      var escuchada = false;
      var abierta = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(tema: TemaColor.azul),
          home: SoloPictogramasScope(
            activo: true,
            child: Scaffold(
              body: SizedBox(
                width: 280,
                height: 380,
                child: TarjetaTarea(
                  tarea: tarea,
                  indice: 0,
                  actual: true,
                  completada: false,
                  onToggle: () {},
                  onAbrir: () => abierta = true,
                  onEscuchar: () => escuchada = true,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Asamblea matinal'), findsNothing);
      expect(find.text('09:00 - 10:00'), findsNothing);
      expect(find.text('AHORA'), findsNothing);
      expect(
        find.bySemanticsLabel(RegExp(r'^Abrir tarea Asamblea matinal')),
        findsOneWidget,
      );

      final altavoz = find.bySemanticsLabel('Escuchar Asamblea matinal');
      expect(altavoz, findsOneWidget);
      await tester.tap(altavoz);
      await tester.pump();
      expect(escuchada, isTrue);

      await tester.tap(find.bySemanticsLabel(RegExp(r'^Abrir tarea Asamblea matinal')));
      await tester.pump();
      expect(abierta, isTrue);
    });

    testWidgets('AgendaPage en Solo pictogramas en 1280x800 sin desbordes y cumpliendo WCAG', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final repo = _FakeTareaRepository(_tareasDeEjemplo());
      final tema = ThemeViewModel()
        ..cambiarLetra(const AjustesLetra(soloPictogramas: true));

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthViewModel>.value(
              value: _FakeAuthViewModel(_alumnaSoloPictos),
            ),
            ChangeNotifierProvider<ThemeViewModel>.value(value: tema),
            ChangeNotifierProvider<MotricidadViewModel>(
              create: (_) =>
                  MotricidadViewModel.fijo(const AjustesMotricidad()),
            ),
          ],
          child: MaterialApp(
            locale: const Locale('es', 'ES'),
            supportedLocales: const [Locale('es', 'ES')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: AppTheme.build(tema: tema.temaActual),
            home: SoloPictogramasScope(
              activo: true,
              child: AgendaPage(tareaRepository: repo),
            ),
          ),
        ),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }

      // Textos ocultos visualmente en modo solo pictogramas
      expect(find.text('Asamblea matinal'), findsNothing);
      expect(find.text('Menú del comedor'), findsNothing);
      expect(find.text('Día completado'), findsNothing);
      expect(find.text('Lola'), findsNothing);

      // Etiquetas accesibles presentes
      expect(find.bySemanticsLabel('Menú del comedor'), findsOneWidget);
      expect(find.bySemanticsLabel('Día completado'), findsOneWidget);
      expect(find.bySemanticsLabel('Mi espacio'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp(r'^Abrir tarea Asamblea matinal')),
        findsOneWidget,
      );

      final semantics = tester.ensureSemantics();
      try {
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      } finally {
        semantics.dispose();
      }
    });

    testWidgets('ValoracionTareaPage en Solo pictogramas oculta textos y lee emociones en voz alta', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final audio = _FakeAudioService();
      final tarea = _tareasDeEjemplo().first;
      final vm = AgendaViewModel(
        alumnoId: 'alum_picto',
        repository: AgendaRepository(),
        tareaRepository: _FakeTareaRepository([tarea]),
        notificaciones: _FakeNotificationService(),
        audioService: audio,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(tema: TemaColor.azul),
          home: SoloPictogramasScope(
            activo: true,
            child: ValoracionTareaPage(vm: vm, tarea: tarea),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Asamblea matinal'), findsNothing);
      expect(find.text('Contento'), findsNothing);
      expect(find.text('GUARDAR'), findsNothing);
      expect(find.bySemanticsLabel('Contento'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Contento'));
      await tester.pump();

      expect(audio.leidos, contains('Contento'));

      await tester.pumpWidget(const SizedBox.shrink());
      vm.dispose();
    });

    testWidgets(
      'SeccionMenu y menú semanal en Solo pictogramas muestran categorías 1º/2º/postre, días EBO y audio',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final hoy = DateTime.now();
        final lunes = DateTime(hoy.year, hoy.month, hoy.day - (hoy.weekday - 1));
        final menuLunes = Menu(
          id: 'm_lunes',
          fecha: lunes,
          comedorId: 'comedor_principal',
          primerPlato: const PlatoMenu(nombre: 'Lentejas'),
          segundoPlato: const PlatoMenu(nombre: 'Pollo asado'),
          postre: const PlatoMenu(nombre: 'Manzana'),
        );
        final menuHoy = Menu(
          id: 'm_hoy',
          fecha: DateTime(hoy.year, hoy.month, hoy.day),
          comedorId: 'comedor_principal',
          primerPlato: const PlatoMenu(nombre: 'Macarrones'),
          segundoPlato: const PlatoMenu(nombre: 'Merluza'),
          postre: const PlatoMenu(nombre: 'Yogur'),
        );

        final audio = _FakeAudioService();
        final repo = _FakeMenuRepository(menuHoy, [menuLunes, menuHoy]);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: SoloPictogramasScope(
              activo: true,
              child: Scaffold(
                body: SeccionMenu(repository: repo, audioService: audio),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        // Hoy sin texto visible y altavoz leyendo el plato
        expect(find.text('MENÚ'), findsNothing);
        expect(find.text('1º PLATO'), findsNothing);
        expect(find.text('Macarrones'), findsNothing);

        final escucharHoy = find.bySemanticsLabel('Escuchar 1º PLATO: Macarrones');
        expect(escucharHoy, findsOneWidget);
        await tester.tap(escucharHoy);
        await tester.pump();
        expect(audio.leidos, contains('1º PLATO: Macarrones'));

        // Abrir menú semanal
        await tester.tap(find.byTooltip('Semana'));
        await tester.pumpAndSettle();

        expect(find.text('Menú de la semana'), findsNothing);
        expect(find.bySemanticsLabel('1º PLATO'), findsOneWidget);
        expect(find.bySemanticsLabel('2º PLATO'), findsOneWidget);
        expect(find.bySemanticsLabel('POSTRE'), findsOneWidget);
        for (final letra in ['L', 'M', 'X', 'J', 'V']) {
          expect(find.text(letra), findsOneWidget);
        }

        final celdaLunes = find.bySemanticsLabel(
          'Lunes ${lunes.day}, 1º PLATO: Lentejas',
        );
        expect(celdaLunes, findsOneWidget);
        await tester.tap(celdaLunes);
        await tester.pump();
        expect(audio.leidos, contains('Lunes ${lunes.day}, 1º PLATO: Lentejas'));
      },
    );

    testWidgets(
      'mostrarPreferencias avisa si la cuenta sigue entrando con contraseña de texto',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => mostrarPreferencias(
                    context,
                    titulo: 'Preferencias de Lola',
                    letra: const AjustesLetra(soloPictogramas: true),
                    botones: const AjustesMotricidad(),
                    tema: TemaColor.azul,
                    altoContraste: false,
                    usaLoginPictogramas: false,
                    onLetra: (_) async => true,
                    onBotones: (_) async => true,
                    onColores: (_, _) async => true,
                    barraVisible: true,
                    onBarra: (_) async => true,
                  ),
                  child: const Text('Abrir'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Abrir'));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Esta cuenta sigue entrando con contraseña de texto'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'NotificacionesPage en Solo pictogramas oculta textos y lee el aviso en voz alta',
      (tester) async {
        final audio = _FakeAudioService();
        final repoNotis = _FakeNotificacionService([
          Notificacion(
            idNotificacion: 'n1',
            fecha: DateTime(2026, 12, 17, 10),
            idAlumnos: const ['alum_picto'],
            titulo: 'Aviso del tutor',
            mensaje: 'Traer ropa cómoda mañana',
            emisorId: 'profe_1',
            emisorNombre: 'Ana',
          ),
        ]);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: SoloPictogramasScope(
              activo: true,
              child: NotificacionesPage(
                alumno: _alumnaSoloPictos,
                servicio: repoNotis,
                usuarioRepository: _FakeUsuarioRepository(),
                audio: audio,
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        expect(find.text('Mis avisos'), findsNothing);
        expect(find.text('Traer ropa cómoda mañana'), findsNothing);
        expect(find.text('No leído'), findsNothing);

        final escuchar = find.bySemanticsLabel('Escuchar aviso');
        expect(escuchar, findsOneWidget);
        await tester.tap(escuchar);
        await tester.pump();

        expect(
          audio.leidos,
          contains('Traer ropa cómoda mañana. Te lo envía Ana.'),
        );
      },
    );

    testWidgets(
      'VistaSemanal en Solo pictogramas usa días EBO L-D, oculta textos de tareas y lee al pulsar',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final audio = _FakeAudioService();
        final tareas = _tareasDeEjemplo();
        final vm = AgendaViewModel(
          alumnoId: 'alum_picto',
          repository: AgendaRepository(),
          tareaRepository: _FakeTareaRepository(tareas),
          notificaciones: _FakeNotificationService(),
          audioService: audio,
          vistaSemanalHabilitada: true,
        )..setVista(VistaAgenda.semanal);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AgendaViewModel>.value(value: vm),
              ChangeNotifierProvider<AuthViewModel>.value(
                value: _FakeAuthViewModel(_alumnaSoloPictos),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.build(tema: TemaColor.azul),
              home: const SoloPictogramasScope(
                activo: true,
                child: Scaffold(body: VistaSemanal()),
              ),
            ),
          ),
        );
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }

        for (final letra in ['L', 'M', 'X', 'J', 'V', 'S', 'D']) {
          expect(find.text(letra), findsWidgets);
        }
        expect(find.textContaining('tarea'), findsNothing);
        expect(find.text('Asamblea matinal'), findsNothing);

        final escucharTarea = find.bySemanticsLabel('Escuchar Asamblea matinal');
        expect(escucharTarea, findsOneWidget);
        await tester.tap(escucharTarea);
        await tester.pump();
        expect(audio.leidos, contains(startsWith('Asamblea matinal')));

        await tester.pumpWidget(const SizedBox.shrink());
        vm.dispose();
      },
    );

    testWidgets(
      'CrearTareaDialog en Solo pictogramas permite elegir y guardar sin teclado',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final audio = _FakeAudioService();
        final repo = _FakeTareaRepository(const []);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: SoloPictogramasScope(
              activo: true,
              child: Builder(
                builder: (context) => Scaffold(
                  body: ElevatedButton(
                    onPressed: () => mostrarCrearTarea(
                      context,
                      alumno: _alumnaSoloPictos,
                      repositorio: repo,
                      audioService: audio,
                    ),
                    child: const Text('Nueva'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Nueva'));
        await tester.pumpAndSettle();

        expect(find.byType(TextField), findsNothing);
        await tester.tap(find.bySemanticsLabel('Leer'));
        await tester.pump();
        expect(audio.leidos, contains('Leer'));

        await tester.tap(find.bySemanticsLabel('Guardar'));
        await tester.pumpAndSettle();
        expect(repo.guardadas.map((t) => t.nombre), contains('Leer'));
      },
    );

    testWidgets(
      'TareaOcioPage en Solo pictogramas permite elegir plan y hora sin teclado',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final audio = _FakeAudioService();
        final repo = _FakeTareaRepository(const []);
        final alumnaOcio = _alumnaSoloPictos.copyWith(
          accesoTiempoLibre: EstadoAccesoTiempoLibre.aprobado,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: SoloPictogramasScope(
              activo: true,
              child: Scaffold(
                body: TareaOcioPage(
                  alumno: alumnaOcio,
                  tareaRepository: repo,
                  diaInicial: DateTime(2026, 12, 17),
                  audioService: audio,
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.byType(TextField), findsNothing);
        await tester.tap(find.bySemanticsLabel('Parque'));
        await tester.pump();
        await tester.tap(find.bySemanticsLabel('17:00'));
        await tester.pump();
        expect(audio.leidos, containsAll(['Parque', 'A las 17']));

        await tester.tap(find.bySemanticsLabel('Guardar'));
        await tester.pumpAndSettle();
        expect(repo.guardadas.map((t) => t.nombre), contains('Parque'));
      },
    );

    testWidgets(
      'mostrarMenuPerfil en Solo pictogramas oculta textos y mantiene etiquetas accesibles',
      (tester) async {
        final themeVM = ThemeViewModel();
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthViewModel>.value(
                value: _FakeAuthViewModel(_alumnaSoloPictos),
              ),
              ChangeNotifierProvider<ThemeViewModel>.value(value: themeVM),
              ChangeNotifierProvider<MotricidadViewModel>(
                create: (_) =>
                    MotricidadViewModel.fijo(const AjustesMotricidad()),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.build(tema: TemaColor.azul),
              home: SoloPictogramasScope(
                activo: true,
                child: Builder(
                  builder: (context) => Scaffold(
                    body: ElevatedButton(
                      onPressed: () => mostrarMenuPerfil(context),
                      child: const Text('Perfil'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Perfil'));
        await tester.pumpAndSettle();

        expect(find.text('Mi espacio'), findsNothing);
        expect(find.text('Mi avatar'), findsNothing);
        expect(find.text('Salir'), findsNothing);
        expect(find.bySemanticsLabel('Mi avatar'), findsOneWidget);
        expect(find.bySemanticsLabel('Salir'), findsOneWidget);
      },
    );

    testWidgets(
      'mostrarRespuestaAviso y ProponerAlternativaPage en Solo pictogramas ocultan textos y permiten proponer otra actividad',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final audio = _FakeAudioService();
        final futuro = DateTime.now().add(const Duration(days: 1));
        final inv = InvitacionPlan(
          tareaId: 'plan_1',
          tareaNombre: 'Parque',
          horaInicio: DateTime(futuro.year, futuro.month, futuro.day, 17),
          horaFinal: DateTime(futuro.year, futuro.month, futuro.day, 18),
          anfitrionId: 'amigo_1',
          anfitrionNombre: 'Hugo',
          invitadoId: _alumnaSoloPictos.id,
          invitadoNombre: _alumnaSoloPictos.nombre,
          fecha: DateTime.now(),
        );
        final amistades = _FakeAmistadRepository(invitacion: inv);
        final noti = Notificacion(
          idNotificacion: 'n_inv_1',
          fecha: DateTime.now(),
          idAlumnos: [_alumnaSoloPictos.id],
          titulo: 'Invitación a Parque',
          mensaje: 'Hugo te invita a Parque',
          tipo: Notificacion.tipoInvitacionPlan,
          referenciaId: inv.id,
          emisorId: 'amigo_1',
          emisorNombre: 'Hugo',
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: SoloPictogramasScope(
              activo: true,
              child: Builder(
                builder: (context) => Scaffold(
                  body: ElevatedButton(
                    onPressed: () => mostrarRespuestaAviso(
                      context,
                      noti: noti,
                      yo: _alumnaSoloPictos,
                      repositorio: amistades,
                      audio: audio,
                    ),
                    child: const Text('Abrir invitación'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Abrir invitación'));
        await tester.pumpAndSettle();

        expect(find.text('Invitación'), findsNothing);
        expect(find.text('ACEPTAR'), findsNothing);
        expect(find.text('RECHAZAR'), findsNothing);
        expect(find.text('PROPONER OTRA COSA'), findsNothing);
        expect(find.text('Hugo te invita a Parque'), findsNothing);

        await tester.tap(find.bySemanticsLabel('Escuchar'));
        await tester.pump();
        expect(
          audio.leidos,
          contains('Hugo te invita a Parque. Te lo envía Hugo.'),
        );

        await tester.tap(find.bySemanticsLabel('Proponer otra cosa'));
        await tester.pumpAndSettle();

        expect(find.byType(ProponerAlternativaPage), findsOneWidget);
        expect(find.byType(TextField), findsNothing);
        expect(find.text('¿Qué prefieres?'), findsNothing);

        await tester.tap(find.bySemanticsLabel('Cine'));
        await tester.pump();
        expect(audio.leidos, contains('Cine'));

        await tester.tap(find.bySemanticsLabel('Enviar propuesta'));
        await tester.pumpAndSettle();

        expect(amistades.propuestaActividad, 'Cine');
      },
    );

    testWidgets(
      'mostrarInvitarAmigos en Solo pictogramas oculta textos, lee el amigo al tocar y devuelve elegidos',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final audio = _FakeAudioService();
        final dia = DateTime(2026, 12, 20);
        final plan = Tarea(
          id: 'plan_ocio',
          nombre: 'Parque',
          descripcion: '',
          fecha: dia,
          horario: 'tarde',
          horaInicio: dia.add(const Duration(hours: 17)),
          horaFinal: dia.add(const Duration(hours: 18)),
          aulaId: Tarea.aulaTiempoLibre,
          creadaPor: _alumnaSoloPictos.id,
          alumnoIds: [_alumnaSoloPictos.id],
          esTiempoLibre: true,
        );
        const amigo = Usuario(
          id: 'amigo_hugo',
          nombreUsuario: 'hugo',
          nombre: 'Hugo',
          rol: RolUsuario.alumno,
          accesoTiempoLibre: EstadoAccesoTiempoLibre.aprobado,
        );
        List<Usuario>? resultado;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: SoloPictogramasScope(
              activo: true,
              child: Builder(
                builder: (context) => Scaffold(
                  body: ElevatedButton(
                    onPressed: () async {
                      resultado = await mostrarInvitarAmigos(
                        context,
                        plan: plan,
                        amigos: const [amigo],
                        audio: audio,
                      );
                    },
                    child: const Text('Invitar'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Invitar'));
        await tester.pumpAndSettle();

        expect(find.text('¿A quién invitas?'), findsNothing);
        expect(find.text('Hugo'), findsNothing);
        expect(find.text('Cancelar'), findsNothing);
        expect(find.text('Invitar'), findsNothing);

        await tester.tap(find.bySemanticsLabel('Hugo'));
        await tester.pump();
        expect(audio.leidos, contains('Hugo'));

        await tester.tap(find.bySemanticsLabel('Invitar'));
        await tester.pumpAndSettle();

        expect(resultado, hasLength(1));
        expect(resultado!.first.id, 'amigo_hugo');
      },
    );

    testWidgets(
      'MiTiempoLibrePage y PlanAbierto en Solo pictogramas ocultan textos conservando etiquetas',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final audio = _FakeAudioService();
        final alumnaOcio = _alumnaSoloPictos.copyWith(
          accesoTiempoLibre: EstadoAccesoTiempoLibre.aprobado,
        );
        final dia = DateTime(2026, 12, 20);
        final plan = Tarea(
          id: 'plan_1',
          nombre: 'Parque',
          descripcion: '',
          fecha: dia,
          horario: 'tarde',
          horaInicio: dia.add(const Duration(hours: 17)),
          horaFinal: dia.add(const Duration(hours: 18)),
          aulaId: Tarea.aulaTiempoLibre,
          creadaPor: alumnaOcio.id,
          alumnoIds: [alumnaOcio.id],
          esTiempoLibre: true,
        );
        final tareasRepo = _FakeTareaRepository([plan]);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: SoloPictogramasScope(
              activo: true,
              child: MiTiempoLibrePage(
                yo: alumnaOcio,
                amistades: _FakeAmistadRepository(),
                usuarios: _FakeUsuarioRepository(),
                tareas: tareasRepo,
                audio: audio,
                ahora: () => DateTime(2026, 12, 20, 10),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Mi tiempo libre'), findsNothing);
        expect(find.text('Mis planes'), findsNothing);
        expect(find.text('Mis amigos'), findsNothing);
        expect(find.text('Nueva actividad'), findsNothing);
        expect(find.text('Parque'), findsNothing);
        expect(find.bySemanticsLabel('Nueva actividad'), findsOneWidget);

        await tester.tap(find.bySemanticsLabel('Escuchar Parque'));
        await tester.pump();
        expect(audio.leidos, contains('Parque'));

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: SoloPictogramasScope(
              activo: true,
              child: Scaffold(
                body: PlanAbierto(
                  yo: alumnaOcio,
                  plan: plan,
                  tareas: tareasRepo,
                  tareasDelDia: [plan],
                  hecha: false,
                  onCambiarHecha: () {},
                  onCerrar: () {},
                  ahora: () => DateTime(2026, 12, 20, 10),
                  audio: audio,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Volver'), findsNothing);
        expect(find.text('Ya lo he hecho'), findsNothing);
        expect(find.text('Parque'), findsNothing);
        expect(find.byKey(const Key('plan_volver')), findsOneWidget);
        expect(find.byKey(const Key('plan_hecha')), findsOneWidget);
      },
    );
  });
}
