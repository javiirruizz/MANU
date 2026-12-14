import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:manu/core/app_theme.dart';
import 'package:manu/data/audio_service.dart';
import 'package:manu/data/auth_repository.dart';
import 'package:manu/data/consentimiento_repository.dart';
import 'package:manu/data/usuario_repository.dart';
import 'package:manu/data/tarea_repository.dart';
import 'package:manu/models/ajustes_letra.dart';
import 'package:manu/models/avatar_animal.dart';
import 'package:manu/models/paso.dart';
import 'package:manu/models/perfil_acceso.dart';
import 'package:manu/models/pictograma_clave.dart';
import 'package:manu/models/tamano_letra.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/models/valoracion.dart';
import 'package:manu/viewmodels/auth_view_model.dart';
import 'package:manu/viewmodels/motricidad_view_model.dart';
import 'package:manu/viewmodels/theme_view_model.dart';
import 'package:manu/models/ajustes_motricidad.dart';
import 'package:manu/views/admin/consentimientos_page.dart';
import 'package:manu/views/admin_home_page.dart';
import 'package:manu/views/agenda_page.dart';
import 'package:manu/views/familiar/familiar_home_page.dart';
import 'package:manu/views/familiar/progreso_familiar_page.dart';
import 'package:manu/views/login_page.dart';
import 'package:manu/views/profesor/gestor_tareas_page.dart';
import 'package:manu/views/profesor/seguimiento_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Pruebas automáticas de accesibilidad (WCAG 2.2 AA) de las pantallas
/// principales de cada rol: tamaño de los botones, botones con nombre y
/// contraste del texto. Si alguien estropea algo de esto, el test lo avisa.

// ---------- Dobles sin Firebase ----------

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

class _FakeAuthRepository extends AuthRepository {
  @override
  Future<List<PerfilAcceso>> listarPerfilesAlumnos() async => [
    for (var i = 0; i < 6; i++)
      PerfilAcceso(
        id: 'alum_$i',
        nombreUsuario: 'alumno$i',
        nombre: 'Alumno $i',
        fotoUrl: AvatarAnimal.todos[i].valor,
        modoLogin: ModoLogin.pictogramas,
        rol: RolUsuario.alumno,
        estado: EstadoCuenta.activa,
      ),
  ];

  @override
  Future<ModoLogin> consultarModoLogin(String nombreUsuario) async =>
      ModoLogin.texto;

  @override
  Future<Usuario?> restaurarSesion() async => null;
}

class _FakeAudioService extends AudioService {
  @override
  Future<void> leerTexto(String texto) async {}

  @override
  Future<void> reproducirExito() async {}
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
}

// ---------- Datos ----------

// Un id que no está en los datos locales, para que no le pise sus preferencias
const _alumna = Usuario(
  id: 'alum_9',
  nombreUsuario: 'alumno1',
  nombre: 'Usuario Alumno 1',
  rol: RolUsuario.alumno,
  preferenciaVisualizacion: Usuario.vistaSemanal,
);
const _profesora = Usuario(
  id: 'profe_1',
  nombreUsuario: 'profesor',
  nombre: 'Usuario Profesor',
  rol: RolUsuario.profesor,
);
const _familiar = Usuario(
  id: 'fam_1',
  nombreUsuario: 'familiar',
  nombre: 'Usuario Familiar',
  rol: RolUsuario.familiar,
  alumnoIds: ['alum_1'],
);

List<Tarea> _tareasDeHoy() {
  final hoy = DateTime.now();
  final d = DateTime(hoy.year, hoy.month, hoy.day);
  Tarea t(String id, String nombre, int h, {List<Paso> pasos = const []}) =>
      Tarea(
        id: id,
        nombre: nombre,
        descripcion: 'Descripción de $nombre',
        fecha: d,
        horario: 'mañana',
        horaInicio: d.add(Duration(hours: h)),
        horaFinal: d.add(Duration(hours: h, minutes: 45)),
        aulaId: 'Aula 1',
        creadaPor: 'profe_1',
        alumnoIds: const ['alum_9'],
        pasos: pasos,
      );
  return [
    t('a', 'Asamblea', 9),
    t(
      'b',
      'Lavarse las manos',
      10,
      pasos: const [
        Paso(id: 'p1', descripcion: 'Abrir el grifo', orden: 1),
        Paso(id: 'p2', descripcion: 'Echar jabón', orden: 2),
      ],
    ),
    t('c', 'Recreo', 11),
  ];
}

// ---------- Montaje ----------

Widget _app(
  Widget home, {
  Usuario? usuario,
  bool altoContraste = false,
  TamanoLetra letra = TamanoLetra.normal,
}) {
  final tema = ThemeViewModel()..toggleAltoContraste(altoContraste);
  final ajustesLetra = AjustesLetra(tamano: letra);
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthViewModel>.value(
        value: _FakeAuthViewModel(usuario),
      ),
      ChangeNotifierProvider<ThemeViewModel>.value(value: tema),
      ChangeNotifierProvider<MotricidadViewModel>(
        create: (_) => MotricidadViewModel.fijo(const AjustesMotricidad()),
      ),
    ],
    child: MaterialApp(
      locale: const Locale('es', 'ES'),
      supportedLocales: const [Locale('es', 'ES')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: AppTheme.build(
        tema: tema.temaActual,
        altoContraste: altoContraste,
      ),
      // El mismo escalado de letra que la app
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(ajustesLetra.tamano.factor)),
        child: child!,
      ),
      home: home,
    ),
  );
}

Future<void> _pantalla(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1280, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _asentar(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

/// Pauta propia: todo lo que se anuncia como botón activo tiene que poder
/// activarse con el lector de pantalla (acción de pulsar). Las de Flutter no
/// lo miran porque solo revisan lo que ya es pulsable.
class _BotonesActivables extends AccessibilityGuideline {
  const _BotonesActivables();

  @override
  String get description => 'Los botones se pueden activar';

  @override
  FutureOr<Evaluation> evaluate(WidgetTester tester) {
    var resultado = const Evaluation.pass();
    for (final vista in tester.binding.renderViews) {
      final raiz = vista.owner?.semanticsOwner?.rootSemanticsNode;
      if (raiz == null) continue;
      void revisar(SemanticsNode n) {
        final d = n.getSemanticsData();
        final esBoton = d.flagsCollection.isButton;
        final desactivado = d.flagsCollection.isEnabled == Tristate.isFalse;
        if (esBoton && !desactivado && !d.hasAction(SemanticsAction.tap)) {
          resultado += Evaluation.fail(
            '«${d.label}» se anuncia como botón, pero el lector de pantalla '
            'no puede pulsarlo.\n',
          );
        }
        n.visitChildren((h) {
          revisar(h);
          return true;
        });
      }

      revisar(raiz);
    }
    return resultado;
  }
}

/// Las cinco pautas de accesibilidad. Comprueba todas y, si falla alguna,
/// el mensaje junta los motivos de todas, no solo de la primera.
Future<void> _cumplePautas(WidgetTester tester, String pantalla) async {
  final guias = <String, AccessibilityGuideline>{
    'Tamaño de botón Android (48×48)': androidTapTargetGuideline,
    'Tamaño de botón iOS (44×44)': iOSTapTargetGuideline,
    'Botones con nombre': labeledTapTargetGuideline,
    'Contraste del texto (AA)': textContrastGuideline,
    'Botones que se pueden activar': const _BotonesActivables(),
  };
  final fallos = <String>[];
  for (final e in guias.entries) {
    final r = await e.value.evaluate(tester);
    if (!r.passed) fallos.add('· ${e.key}:\n${r.reason}');
  }
  expect(fallos, isEmpty, reason: '[$pantalla]\n${fallos.join('\n')}');
}

Future<void> _desmontar(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  late SemanticsHandle semantica;

  setUp(() {
    semantica = SemanticsBinding.instance.ensureSemantics();
  });
  tearDown(() => semantica.dispose());

  group('Accesibilidad · inicio de sesión', () {
    testWidgets('elegir avatar', (tester) async {
      await _pantalla(tester);
      await tester.pumpWidget(
        _app(
          LoginPage(
            authRepository: _FakeAuthRepository(),
            audioService: _FakeAudioService(),
          ),
        ),
      );
      await _asentar(tester);
      await _cumplePautas(tester, 'Inicio de sesión');
      await _desmontar(tester);
    });
  });

  group('Accesibilidad · alumno', () {
    for (final variante in const [
      ('normal', false, TamanoLetra.normal),
      ('alto contraste', true, TamanoLetra.normal),
      ('letra muy grande', false, TamanoLetra.muyGrande),
    ]) {
      testWidgets('Hoy (${variante.$1})', (tester) async {
        await _pantalla(tester);
        await tester.pumpWidget(
          _app(
            AgendaPage(tareaRepository: _FakeTareaRepository(_tareasDeHoy())),
            usuario: _alumna,
            altoContraste: variante.$2,
            letra: variante.$3,
          ),
        );
        await _asentar(tester);
        // Que se mida la agenda con sus tareas, no vacía
        expect(find.text('Asamblea'), findsWidgets);
        await _cumplePautas(tester, 'Hoy · ${variante.$1}');
        await _desmontar(tester);
      });
    }

    testWidgets('Semana', (tester) async {
      await _pantalla(tester);
      await tester.pumpWidget(
        _app(
          AgendaPage(tareaRepository: _FakeTareaRepository(_tareasDeHoy())),
          usuario: _alumna,
        ),
      );
      await _asentar(tester);
      await tester.tap(find.text('Semana').first);
      await _asentar(tester);
      expect(find.text('Lavarse las manos'), findsWidgets);
      await _cumplePautas(tester, 'Semana');
      await _desmontar(tester);
    });

    testWidgets('Tarea por dentro (paso a paso)', (tester) async {
      await _pantalla(tester);
      await tester.pumpWidget(
        _app(
          AgendaPage(tareaRepository: _FakeTareaRepository(_tareasDeHoy())),
          usuario: _alumna,
        ),
      );
      await _asentar(tester);
      await tester.tap(find.text('Lavarse las manos').first);
      await _asentar(tester);
      expect(find.text('Abrir el grifo'), findsWidgets);
      await _cumplePautas(tester, 'Tarea por dentro');
      await _desmontar(tester);
    });

    for (final ventana in const ['Mi espacio', 'Día completado']) {
      testWidgets('Ventana «$ventana»', (tester) async {
        await _pantalla(tester);
        await tester.pumpWidget(
          _app(
            AgendaPage(tareaRepository: _FakeTareaRepository(_tareasDeHoy())),
            usuario: _alumna,
          ),
        );
        await _asentar(tester);
        await tester.tap(find.bySemanticsLabel(RegExp(ventana)).first);
        await _asentar(tester);
        await _cumplePautas(tester, ventana);
        await _desmontar(tester);
      });
    }
  });

  group('Accesibilidad · ajustes del alumno', () {
    for (final ventana in const ['Preferencias', 'Pulsador']) {
      testWidgets('Ventana «$ventana»', (tester) async {
        await _pantalla(tester);
        await tester.pumpWidget(
          _app(
            AgendaPage(tareaRepository: _FakeTareaRepository(_tareasDeHoy())),
            usuario: _alumna,
          ),
        );
        await _asentar(tester);
        await tester.tap(find.bySemanticsLabel('Mi espacio').first);
        await _asentar(tester);
        await tester.tap(find.bySemanticsLabel(ventana).first);
        await _asentar(tester);
        await _cumplePautas(tester, ventana);
        await _desmontar(tester);
      });
    }
  });

  group('Accesibilidad · familia', () {
    testWidgets('Portada', (tester) async {
      await _pantalla(tester);
      await tester.pumpWidget(
        _app(const FamiliarHomePage(), usuario: _familiar),
      );
      await _asentar(tester);
      await _cumplePautas(tester, 'Portada familia');
      await _desmontar(tester);
    });

    testWidgets('Progreso / Historial', (tester) async {
      await _pantalla(tester);
      await tester.pumpWidget(
        _app(
          const ProgresoFamiliarPage(alumnoIds: ['alum_1']),
          usuario: _familiar,
        ),
      );
      await _asentar(tester);
      // Sus filas de tareas son las del seguimiento, que se miden con datos
      await _cumplePautas(tester, 'Progreso familia');
      await _desmontar(tester);
    });
  });

  group('Accesibilidad · profesorado y administración', () {
    testWidgets('Panel del profesor', (tester) async {
      await _pantalla(tester);
      await tester.pumpWidget(_app(const AdminHomePage(), usuario: _profesora));
      await _asentar(tester);
      await _cumplePautas(tester, 'Panel profesor');
      await _desmontar(tester);
    });

    testWidgets('Gestor de tareas', (tester) async {
      await _pantalla(tester);
      await tester.pumpWidget(
        _app(
          GestorTareasPage(
            alumnos: const [_alumna],
            tareas: _tareasDeHoy(),
            fechaSeleccionada: DateTime.now(),
          ),
          usuario: _profesora,
        ),
      );
      await _asentar(tester);
      await _cumplePautas(tester, 'Gestor de tareas');
      await _desmontar(tester);
    });

    testWidgets('Privacidad y consentimientos', (tester) async {
      await _pantalla(tester);
      final usuarios = UsuarioRepository();
      final repo = ConsentimientoRepository(usuarios: usuarios);
      final admin = (await tester.runAsync(
        () => usuarios.obtenerUsuarioPorId('admin_1'),
      ))!;
      await tester.pumpWidget(
        _app(
          ConsentimientosPage(
            solicitante: admin,
            consentimientos: repo,
            usuarios: usuarios,
          ),
          usuario: admin,
        ),
      );
      await _asentar(tester);
      expect(find.text('Usuario Alumno 1'), findsWidgets);
      await _cumplePautas(tester, 'Consentimientos');
      await _desmontar(tester);
    });

    testWidgets('Seguimiento', (tester) async {
      await _pantalla(tester);
      await tester.pumpWidget(
        _app(
          SeguimientoPage(
            tareaRepository: _FakeTareaRepository(_tareasDeHoy()),
          ),
          usuario: _profesora,
        ),
      );
      await _asentar(tester);
      expect(find.text('Asamblea'), findsWidgets);
      await _cumplePautas(tester, 'Seguimiento');
      await _desmontar(tester);
    });
  });
}
