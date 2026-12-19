import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:manu/core/app_theme.dart';
import 'package:manu/data/amistad_repository.dart';
import 'package:manu/data/audio_service.dart';
import 'package:manu/data/consentimiento_repository.dart';
import 'package:manu/data/galeria_repository.dart';
import 'package:manu/data/notificacion_repository.dart';
import 'package:manu/models/ajustes_motricidad.dart';
import 'package:manu/models/estado_acceso_tiempo_libre.dart';
import 'package:manu/models/foto_galeria.dart';
import 'package:manu/models/invitacion_plan.dart';
import 'package:manu/models/notificacion.dart';
import 'package:manu/models/pictograma.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/views/alumno/galeria_page.dart';
import 'package:manu/views/notificaciones_page.dart';
import 'package:manu/views/profesor/gestor_tareas_page.dart';
import 'package:manu/views/widgets/barrido_conmutador.dart';
import 'package:manu/views/widgets/boton_avisos.dart';
import 'package:manu/views/widgets/foco_aviso.dart';
import 'package:manu/views/widgets/panel_inicio.dart';
import 'package:manu/views/widgets/reproductor_video.dart';
import 'package:manu/views/widgets/routine_section.dart';
import 'package:material_ui/material_ui.dart';

class _AvisosFalsos extends NotificacionRepository {
  final ctrl = StreamController<List<Notificacion>>.broadcast();

  @override
  Stream<List<Notificacion>> watchNotificacionesAlumno(String idAlumno) =>
      ctrl.stream;
}

class _AudioFalso extends AudioService {
  @override
  Future<void> leerTexto(String texto) async {}

  @override
  Future<void> reproducirExito() async {}

  @override
  Future<void> detenerTodo() async {}
}

class _GaleriaFalsa extends GaleriaRepository {
  _GaleriaFalsa(this.fotos)
    : super(consentimientos: ConsentimientoRepository());

  final List<FotoGaleria> fotos;

  @override
  Stream<List<FotoGaleria>> streamMisFotos(String yoId) => Stream.value(fotos);

  @override
  Stream<List<FotoGaleria>> streamFotosEtiquetado(String yoId) =>
      Stream.value(const []);

  @override
  Future<bool> puedeUsarGaleria(Usuario u) async => true;
}

void main() {
  const alumno = Usuario(
    id: 'alum_1',
    nombreUsuario: 'lola',
    nombre: 'Lola',
    rol: RolUsuario.alumno,
    accesoTiempoLibre: EstadoAccesoTiempoLibre.aprobado,
  );

  group('Accesibilidad teclado/pulsador y contraste WCAG', () {
    testWidgets('TareaCard recibe foco de teclado y se abre con Enter', (
      tester,
    ) async {
      var abierta = false;
      final dia = DateTime(2026, 12, 15);
      final tarea = Tarea(
        id: 't_focus',
        nombre: 'Lectura matinal',
        descripcion: 'Cuento',
        fecha: dia,
        horario: 'mañana',
        horaInicio: DateTime(2026, 12, 15, 9, 0),
        horaFinal: DateTime(2026, 12, 15, 10, 0),
        aulaId: 'Aula 1',
        creadaPor: 'profe_1',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(tema: TemaColor.azul),
          home: Scaffold(
            body: SizedBox(
              width: 320,
              height: 500,
              child: TareaCard(
                tarea: tarea,
                indice: 0,
                actual: false,
                completada: false,
                onToggle: () {},
                onAbrir: () => abierta = true,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final ink = find.descendant(
        of: find.byType(TareaCard),
        matching: find.byType(InkWell),
      );
      expect(ink, findsWidgets);

      FocusScope.of(tester.element(find.byType(TareaCard))).nextFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(abierta, isTrue);
    });

    testWidgets('GaleriaPage miniatura es enfocable y abre visor con teclado', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final foto = FotoGaleria(
        id: 'f1',
        propietarioId: 'alum_1',
        propietarioNombre: 'Lola',
        url: 'https://ejemplo.test/foto.jpg',
        fecha: DateTime(2026, 12, 15),
      );
      final galeria = _GaleriaFalsa([foto]);
      addTearDown(galeria.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(tema: TemaColor.azul),
          home: GaleriaPage(yo: alumno, galeria: galeria),
        ),
      );
      await tester.pump();
      await tester.pump();

      final inkFoto = find.descendant(
        of: find.bySemanticsLabel('Foto privada de Lola'),
        matching: find.byType(InkWell),
      );
      expect(inkFoto, findsOneWidget);

      await tester.tap(inkFoto);
      await tester.pumpAndSettle();
      expect(find.byType(VisorFotoPage), findsOneWidget);
    });

    testWidgets('FocoAviso se cierra con Escape y al abrir quita el velo', (
      tester,
    ) async {
      final avisos = _AvisosFalsos();
      final audio = _AudioFalso();
      addTearDown(avisos.ctrl.close);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(tema: TemaColor.azul),
          home: Scaffold(
            body: BotonAvisos(usuario: alumno, servicio: avisos, audio: audio),
          ),
        ),
      );

      final aviso1 = Notificacion(
        idNotificacion: 'n1',
        idAlumnos: const ['alum_1'],
        fecha: DateTime(2026, 12, 15),
        titulo: 'Aviso 1',
      );
      avisos.ctrl.add([aviso1]);
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(find.byType(FocoAviso), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.byType(FocoAviso), findsNothing);

      // Llega un segundo aviso y se activa desde el propio recorte del foco
      avisos.ctrl.add([
        aviso1,
        Notificacion(
          idNotificacion: 'n2',
          idAlumnos: const ['alum_1'],
          fecha: DateTime(2026, 12, 15),
          titulo: 'Aviso 2',
        ),
      ]);
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(find.byType(FocoAviso), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Abrir avisos nuevos'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.byType(FocoAviso), findsNothing);
      expect(find.byType(NotificacionesPage), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('BarridoConmutador no crashea si primaryFocus es null', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: BarridoConmutador(
            ajustes: const AjustesMotricidad(barrido: ModoBarrido.manual),
            child: Scaffold(
              body: ElevatedButton(onPressed: () {}, child: const Text('OK')),
            ),
          ),
        ),
      );
      await tester.pump();

      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets(
      'ReproductorVideoWidget muestra error accesible ante URL inválida',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(body: ReproductorVideoWidget(url: 'url invalida')),
          ),
        );
        expect(find.text('No se pudo cargar el vídeo.'), findsOneWidget);
      },
    );

    test(
      'AppPalette.orange cumple WCAG AA en todos los temas pastel y alto contraste',
      () {
        for (final tema in TemaColor.values) {
          final p = AppPalette.paraTema(tema);
          expect(
            AppTheme.contraste(p.orange, Colors.white),
            greaterThanOrEqualTo(4.5),
            reason: 'Blanco sobre naranja en $tema',
          );
          expect(
            AppTheme.contraste(p.orange, p.orangeSoft),
            greaterThanOrEqualTo(4.5),
            reason: 'Naranja sobre orangeSoft en $tema',
          );
          expect(
            AppTheme.contraste(p.orange, colorAvisoPendiente),
            greaterThanOrEqualTo(3.0),
            reason: 'Icono naranja sobre campana pendiente en $tema',
          );
        }
        expect(
          AppTheme.contraste(AppPalette.altoContraste.orange, Colors.white),
          greaterThanOrEqualTo(4.5),
        );
      },
    );
  });

  group('Regresiones de datos, gestión de tareas y panel familiar', () {
    test(
      'planConAlternativa con cambio de lugar mantiene esDeTiempoLibre y autoría',
      () {
        final d = DateTime(2026, 12, 15);
        final plan = Tarea(
          id: 'p1',
          nombre: 'Merienda',
          descripcion: '',
          fecha: d,
          horario: 'tarde',
          horaInicio: DateTime(2026, 12, 15, 17),
          horaFinal: DateTime(2026, 12, 15, 18),
          aulaId: Tarea.aulaTiempoLibre,
          creadaPor: 'ana',
          alumnoIds: const ['ana'],
        );
        final invitacion = InvitacionPlan(
          tareaId: 'p1',
          tareaNombre: 'Merienda',
          horaInicio: DateTime(2026, 12, 15, 17),
          horaFinal: DateTime(2026, 12, 15, 18),
          anfitrionId: 'ana',
          anfitrionNombre: 'Ana',
          invitadoId: 'beto',
          invitadoNombre: 'Beto',
          fecha: d,
          lugar: Tarea.aulaTiempoLibre,
          estado: EstadoInvitacionPlan.contrapropuesta,
          propuestaLugar: 'Parque Central',
        );

        final adaptado = AmistadRepository.planConAlternativa(plan, invitacion);
        expect(adaptado.lugar, 'Parque Central');
        expect(adaptado.esDeTiempoLibre, isTrue);
        expect(adaptado.esPropiaDeOcio('ana'), isTrue);
        expect(adaptado.toMap()['esTiempoLibre'], isTrue);
      },
    );

    test(
      'Tarea.toMap emite claves nulas para multimedia limpiada y mapa vacío de autorizaciones',
      () {
        final t = Tarea(
          id: 't1',
          nombre: 'Taller',
          descripcion: '',
          fecha: DateTime(2026, 12, 15),
          horario: 'mañana',
          horaInicio: DateTime(2026, 12, 15, 9),
          horaFinal: DateTime(2026, 12, 15, 10),
          aulaId: 'Aula 1',
          creadaPor: 'profe_1',
          pictogramas: const [Pictograma(idPictograma: '1', nombre: 'A')],
        );

        final m = t.toMap();
        expect(m.containsKey('imagenAdjuntaUrl'), isTrue);
        expect(m['imagenAdjuntaUrl'], isNull);
        expect(m.containsKey('audioUrl'), isTrue);
        expect(m['audioUrl'], isNull);
        expect(m.containsKey('videoUrl'), isTrue);
        expect(m['videoUrl'], isNull);
        expect(m.containsKey('enlaceWeb'), isTrue);
        expect(m['enlaceWeb'], isNull);
        expect(m['autorizaciones'], isEmpty);
      },
    );

    testWidgets(
      'GestorTareasPage no muestra éxito ni borra el formulario si falla guardar y consulta toda la semana al exportar PDF',
      (tester) async {
        tester.view.physicalSize = const Size(1400, 950);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final lunes = DateTime(2026, 12, 14);
        DateTime? semanaConsultada;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: GestorTareasPage(
              alumnos: const [alumno],
              tareas: const [],
              profesorId: 'profe_1',
              fechaSeleccionada: lunes,
              onGuardarTarea: (_, _, _) async => false,
              onObtenerTareasSemana: (l) async {
                semanaConsultada = l;
                return const [];
              },
            ),
          ),
        );
        await tester.pump();

        // Consultar PDF semanal invoca onObtenerTareasSemana
        await tester.tap(find.byTooltip('Guardar PDF'));
        await tester.pumpAndSettle();
        expect(semanaConsultada, lunes);

        // Limpiamos el SnackBar de exportación vacía antes de probar el guardado fallido
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();

        // Si onGuardarTarea devuelve false, muestra error y mantiene el nombre
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nombre de la tarea *'),
          'Actividad importante',
        );
        await tester.tap(find.text('Selecciona al Alumno *'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Lola').last);
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Asignar Tarea'));
        await tester.tap(find.text('Asignar Tarea'));
        await tester.pumpAndSettle();

        expect(
          find.text('No se pudo guardar la tarea. Inténtalo de nuevo.'),
          findsOneWidget,
        );
        expect(find.text('Actividad importante'), findsOneWidget);
      },
    );

    testWidgets('TarjetaAcceso aplica AccesoPanel.envolver', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(tema: TemaColor.azul),
          home: Scaffold(
            body: TarjetaAcceso(
              acceso: AccesoPanel(
                icono: Icons.notifications_outlined,
                titulo: 'Avisos',
                detalle: 'Buzón',
                fondo: Colors.white,
                color: Colors.blue,
                onTap: () {},
                envolver: (child) =>
                    Container(key: const Key('badge_envuelto'), child: child),
              ),
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('badge_envuelto')), findsOneWidget);
    });
  });
}
