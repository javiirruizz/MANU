import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:manu/core/app_theme.dart';
import 'package:manu/core/tamanos.dart';
import 'package:manu/data/audio_service.dart';
import 'package:manu/data/avisos_tareas_service.dart';
import 'package:manu/data/notificacion_repository.dart';
import 'package:manu/data/tarea_repository.dart';
import 'package:manu/data/usuario_repository.dart';
import 'package:manu/models/notificacion.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/views/familiar/buzon_familiar_page.dart';
import 'package:manu/views/notificaciones_page.dart';
import 'package:manu/views/widgets/boton_avisos.dart';
import 'package:manu/views/widgets/foco_aviso.dart';
import 'package:material_ui/material_ui.dart';

class _FakeNotificacionRepository extends NotificacionRepository {
  final controladorAlumno = StreamController<List<Notificacion>>.broadcast();
  final controladorFamiliar = StreamController<List<Notificacion>>.broadcast();
  final List<String> marcadasLeidas = [];

  @override
  Stream<List<Notificacion>> watchNotificacionesAlumno(String idAlumno) =>
      controladorAlumno.stream;

  @override
  Stream<List<Notificacion>> watchNotificacionesFamiliar(String idFamiliar) =>
      controladorFamiliar.stream;

  @override
  Future<void> marcarComoLeida(String idNotificacion, String usuarioId) async {
    marcadasLeidas.add('$idNotificacion:$usuarioId');
  }

  Future<void> dispose() async {
    await controladorAlumno.close();
    await controladorFamiliar.close();
  }
}

class _FakeUsuarioRepository extends UsuarioRepository {
  final List<String> idsConsultados = [];

  @override
  Future<Usuario?> obtenerUsuarioPorId(String id) async {
    idsConsultados.add(id);
    return Usuario(
      id: id,
      nombreUsuario: 'emisor.$id',
      nombre: 'Profe Laura',
      rol: RolUsuario.profesor,
    );
  }
}

class _FakeTareaRepository extends TareaRepository {}

class _FakeAudioService extends AudioService {
  final List<String> leidos = [];

  @override
  Future<void> leerTexto(String texto) async => leidos.add(texto);
}

void main() {
  const familiar = Usuario(
    id: 'fam_1',
    nombreUsuario: 'madre.1',
    nombre: 'Elena Familiar',
    rol: RolUsuario.familiar,
  );

  const alumno = Usuario(
    id: 'alum_1',
    nombreUsuario: 'leo.1',
    nombre: 'Leo Alumno',
    rol: RolUsuario.alumno,
  );

  void configurarPantalla(WidgetTester tester, [Size size = const Size(1280, 900)]) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  group('HU 35 y 36 - Modelo Notificacion, repositorio y AvisosTareasService offline', () {
    test('fromJson aplica valores por defecto y toMap omite opcionales nulos', () {
      final fecha = DateTime(2026, 11, 20, 10, 30);
      final minima = Notificacion.fromMap('doc_prioritario', {
        'idNotificacion': 'otro_id',
        'fecha': 'fecha_invalida',
      });

      expect(minima.idNotificacion, 'doc_prioritario');
      expect(minima.titulo, 'Aviso del tutor');
      expect(minima.mensaje, '');
      expect(minima.urgente, isTrue);
      expect(minima.tipo, Notificacion.tipoAviso);
      expect(minima.hora, minima.fecha);

      final mapa = minima.toMap();
      for (final campoOpcional in [
        'pictogramaId',
        'pictogramaUrl',
        'emisorId',
        'emisorNombre',
        'alumnoObjetivoId',
        'alumnoObjetivoNombre',
        'estadoAutorizacion',
        'autorizadoPorId',
        'fechaAutorizacion',
        'referenciaId',
      ]) {
        expect(mapa.containsKey(campoOpcional), isFalse);
      }

      final completa = Notificacion(
        idNotificacion: 'n_comp',
        idTarea: 't_1',
        idAlumnos: const ['alum_1'],
        idFamiliares: const ['fam_1'],
        fecha: fecha,
        titulo: 'Aviso completo',
        mensaje: 'Traer mochila',
        pictogramaId: '1234',
        pictogramaUrl: 'https://ejemplo.local/picto.png',
        emisorId: 'prof_1',
        emisorNombre: 'Laura',
        alumnoObjetivoId: 'alum_1',
        alumnoObjetivoNombre: 'Leo',
        estadoAutorizacion: 'permitido',
        autorizadoPorId: 'fam_1',
        fechaAutorizacion: fecha,
        referenciaId: 'ref_1',
      );
      final restaurada = Notificacion.fromMap('n_comp', completa.toMap());
      expect(restaurada.pictogramaId, '1234');
      expect(restaurada.pictogramaUrl, 'https://ejemplo.local/picto.png');
      expect(restaurada.alumnoObjetivoNombre, 'Leo');
      expect(restaurada.estadoAutorizacion, 'permitido');
      expect(restaurada.autorizadoPorId, 'fam_1');
      expect(restaurada.referenciaId, 'ref_1');
    });

    test('distingue todos los tipos y estados de autorización', () {
      final fecha = DateTime(2026, 11, 20, 9, 0);

      final amistad = Notificacion(
        idNotificacion: 'n1',
        fecha: fecha,
        tipo: Notificacion.tipoSolicitudAmistad,
      );
      expect(amistad.esSolicitudAmistad, isTrue);
      expect(amistad.requiereRespuestaDelAlumno, isTrue);

      final contrapropuesta = Notificacion(
        idNotificacion: 'n2',
        fecha: fecha,
        tipo: Notificacion.tipoContrapropuestaPlan,
      );
      expect(contrapropuesta.esContrapropuestaPlan, isTrue);
      expect(contrapropuesta.requiereRespuestaDelAlumno, isTrue);

      final respuesta = Notificacion(
        idNotificacion: 'n3',
        fecha: fecha,
        tipo: Notificacion.tipoRespuestaInvitacionOcio,
      );
      expect(respuesta.esRespuestaInvitacionOcio, isTrue);
      expect(respuesta.requiereRespuestaDelAlumno, isFalse);

      final authPermitida = Notificacion(
        idNotificacion: 'n4',
        fecha: fecha,
        tipo: Notificacion.tipoAutorizacionActividad,
        estadoAutorizacion: 'permitido',
      );
      expect(authPermitida.estaPermitida, isTrue);
      expect(authPermitida.estaDenegada, isFalse);
      expect(authPermitida.estaPendienteAutorizacion, isFalse);

      final authDenegada = Notificacion(
        idNotificacion: 'n5',
        fecha: fecha,
        tipo: Notificacion.tipoAutorizacionActividad,
        estadoAutorizacion: 'denegado',
      );
      expect(authDenegada.estaPermitida, isFalse);
      expect(authDenegada.estaDenegada, isTrue);
      expect(authDenegada.estaPendienteAutorizacion, isFalse);
    });

    test('NotificacionRepository offline completa todas las operaciones de forma segura', () async {
      final repo = NotificacionRepository();
      final aviso = Notificacion(
        idNotificacion: 'n_off',
        idAlumnos: const ['alum_1'],
        fecha: DateTime(2026, 11, 20),
      );

      await expectLater(repo.guardarNotificacionEnBD(aviso), completes);
      expect(await repo.cargarNotificacionesAlumno('alum_1'), isEmpty);
      expect(await repo.cargarNotificacionesFamiliar('fam_1'), isEmpty);
      await expectLater(
        repo.actualizarEstadoAutorizacion(
          idNotificacion: 'n_off',
          familiarId: 'fam_1',
          estadoAutorizacion: 'permitido',
        ),
        completes,
      );
    });

    test('AvisosTareasService en entorno no móvil (windows) inicializa, reprograma y cancela sin errores', () async {
      final anterior = debugDefaultTargetPlatformOverride;
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = anterior);

      final service = AvisosTareasService();
      final ahora = DateTime.now();
      final tareas = [
        Tarea(
          id: 't_pasada',
          nombre: 'Pasada',
          descripcion: '',
          fecha: ahora,
          horario: 'mañana',
          horaInicio: ahora.subtract(const Duration(hours: 1)),
          horaFinal: ahora.subtract(const Duration(minutes: 30)),
          aulaId: 'Aula 1',
          creadaPor: 'prof_1',
        ),
        Tarea(
          id: 't_futura',
          nombre: 'Futura',
          descripcion: '',
          fecha: ahora,
          horario: 'tarde',
          horaInicio: ahora.add(const Duration(hours: 2)),
          horaFinal: ahora.add(const Duration(hours: 3)),
          aulaId: 'Aula 1',
          creadaPor: 'prof_1',
        ),
      ];

      expect(AvisosTareasService.minutosAntes, 5);
      await expectLater(service.init(), completes);
      await expectLater(service.reprogramar(tareas), completes);
      await expectLater(service.cancelarTodos(), completes);
    });
  });

  group('HU 35 y 36 - FocoAviso aislado', () {
    testWidgets('geometría, semántica, toque dentro/fuera y tecla Escape', (tester) async {
      configurarPantalla(tester);
      var cierres = 0;
      var aperturas = 0;
      const objetivo = Rect.fromLTWH(900, 20, 66, 62);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FocoAviso(
              objetivo: objetivo,
              onCerrar: () => cierres++,
              onAbrir: () => aperturas++,
            ),
          ),
        ),
      );
      await tester.pump();

      final foco = tester.widget<FocoAviso>(find.byType(FocoAviso));
      expect(foco.hueco.outerRect, objetivo.inflate(FocoAviso.margen));
      expect(
        find.bySemanticsLabel(
          'Tienes un aviso nuevo. Toca la campana para verlo.',
        ),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Abrir avisos nuevos'), findsOneWidget);

      // Toque fuera del hueco: solo cierra
      await tester.tapAt(const Offset(100, 400));
      await tester.pump();
      expect(cierres, 1);
      expect(aperturas, 0);

      // Toque dentro del hueco: cierra y abre
      await tester.tapAt(objetivo.center);
      await tester.pump();
      expect(cierres, 2);
      expect(aperturas, 1);

      // Escape: solo cierra
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(cierres, 3);
      expect(aperturas, 1);
    });
  });

  group('HU 35 y 36 - BotonAvisos (lectura por tipo, accesibilidad y navegación)', () {
    testWidgets(
      'anuncia en voz alta según el tipo de aviso y usa respaldos si falta emisorNombre',
      (tester) async {
        final casos = <(Notificacion, String)>[
          (
            Notificacion(
              idNotificacion: 'c1',
              idAlumnos: const ['alum_1'],
              fecha: DateTime(2026, 12, 1),
              titulo: 'Vamos al cine',
              tipo: Notificacion.tipoInvitacionPlan,
            ),
            'Tienes una invitación nueva de un amigo: Vamos al cine',
          ),
          (
            Notificacion(
              idNotificacion: 'c2',
              idAlumnos: const ['alum_1'],
              fecha: DateTime(2026, 12, 1),
              titulo: 'Amistad',
              tipo: Notificacion.tipoSolicitudAmistad,
            ),
            'Tienes una petición de amistad nueva de un compañero',
          ),
          (
            Notificacion(
              idNotificacion: 'c3',
              idAlumnos: const ['alum_1'],
              fecha: DateTime(2026, 12, 1),
              titulo: 'Mejor el parque',
              emisorNombre: 'Hugo',
              tipo: Notificacion.tipoContrapropuestaPlan,
            ),
            'Tienes una propuesta nueva de Hugo: Mejor el parque',
          ),
          (
            Notificacion(
              idNotificacion: 'c4',
              idAlumnos: const ['alum_1'],
              fecha: DateTime(2026, 12, 1),
              titulo: 'Hugo ha aceptado',
              tipo: Notificacion.tipoRespuestaInvitacionOcio,
            ),
            'Tienes una respuesta a tu plan: Hugo ha aceptado',
          ),
        ];

        for (final (aviso, esperado) in casos) {
          final repo = _FakeNotificacionRepository();
          final audio = _FakeAudioService();

          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.build(tema: TemaColor.azul),
              home: Scaffold(
                body: BotonAvisos(
                  usuario: alumno,
                  servicio: repo,
                  audio: audio,
                ),
              ),
            ),
          );
          repo.controladorAlumno.add([aviso]);
          await tester.pump();
          await tester.pump();
          await tester.pump();

          expect(audio.leidos, [esperado]);
          await tester.pumpWidget(const SizedBox());
          await repo.dispose();
        }
      },
    );

    testWidgets(
      'con varios avisos nuevos anuncia solo el primero, actualiza semántica y vuelve a reposo al leerlos',
      (tester) async {
        final repo = _FakeNotificacionRepository();
        final audio = _FakeAudioService();
        addTearDown(repo.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: Scaffold(
              body: BotonAvisos(
                usuario: alumno,
                servicio: repo,
                audio: audio,
              ),
            ),
          ),
        );

        repo.controladorAlumno.add(const []);
        await tester.pump();
        expect(find.bySemanticsLabel('Avisos'), findsOneWidget);

        final a1 = Notificacion(
          idNotificacion: 'n1',
          idAlumnos: const ['alum_1'],
          fecha: DateTime(2026, 12, 2),
          titulo: 'Primero',
        );
        final a2 = Notificacion(
          idNotificacion: 'n2',
          idAlumnos: const ['alum_1'],
          fecha: DateTime(2026, 12, 2),
          titulo: 'Segundo',
        );
        repo.controladorAlumno.add([a1, a2]);
        await tester.pump();
        await tester.pump();
        await tester.pump();

        expect(find.bySemanticsLabel('Avisos. Tienes 2 sin leer'), findsOneWidget);
        expect(find.byType(FocoAviso), findsOneWidget);
        expect(audio.leidos, ['Tienes un aviso nuevo: Primero']);

        // Al marcarse ambos como leídos vuelve a estado sin avisos
        repo.controladorAlumno.add([
          Notificacion(
            idNotificacion: 'n1',
            idAlumnos: const ['alum_1'],
            fecha: DateTime(2026, 12, 2),
            titulo: 'Primero',
            leidaPor: const ['alum_1'],
          ),
          Notificacion(
            idNotificacion: 'n2',
            idAlumnos: const ['alum_1'],
            fecha: DateTime(2026, 12, 2),
            titulo: 'Segundo',
            leidaPor: const ['alum_1'],
          ),
        ]);
        await tester.pump();
        await tester.pump();

        expect(find.bySemanticsLabel('Avisos'), findsOneWidget);
        expect(find.byIcon(Icons.notifications_none), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'con animaciones desactivadas mantiene color fijo de aviso y preserva SoloPictogramas al abrir bandeja',
      (tester) async {
        final repo = _FakeNotificacionRepository();
        final audio = _FakeAudioService();
        addTearDown(repo.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: const MediaQuery(
              data: MediaQueryData(disableAnimations: true),
              child: SizedBox(),
            ),
          ),
        );
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(1280, 900),
              disableAnimations: true,
            ),
            child: MaterialApp(
              theme: AppTheme.build(tema: TemaColor.azul),
              home: SoloPictogramasScope(
                activo: true,
                child: Scaffold(
                  body: BotonAvisos(
                    usuario: alumno,
                    servicio: repo,
                    audio: audio,
                  ),
                ),
              ),
            ),
          ),
        );

        repo.controladorAlumno.add([
          Notificacion(
            idNotificacion: 'n_anim',
            idAlumnos: const ['alum_1'],
            fecha: DateTime(2026, 12, 3),
            titulo: 'Sin parpadeo',
          ),
        ]);
        await tester.pump();
        await tester.pump();
        await tester.pump();

        final color = tester
            .widget<Material>(
              find
                  .descendant(
                    of: find.byType(BotonAvisos),
                    matching: find.byType(Material),
                  )
                  .first,
            )
            .color;
        expect(color, colorAvisoPendiente);

        // Abrir bandeja desde el recorte del foco y comprobar SoloPictogramas
        await tester.tap(find.bySemanticsLabel('Abrir avisos nuevos'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.byType(FocoAviso), findsNothing);
        expect(find.byType(NotificacionesPage), findsOneWidget);
        expect(find.text('Mis avisos'), findsNothing);
        expect(find.bySemanticsLabel('Mis avisos'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
      },
    );
  });

  group('HU 35 - BuzonFamiliarPage (estados y tipos de aviso)', () {
    testWidgets(
      'distingue Nuevo y Leído, no remarca leídos, muestra vacío en detalle y botón de menú mensual',
      (tester) async {
        configurarPantalla(tester);
        final repo = _FakeNotificacionRepository();
        addTearDown(repo.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: BuzonFamiliarPage(
              familiar: familiar,
              notificacionService: repo,
              tareaRepository: _FakeTareaRepository(),
              usuarioRepository: _FakeUsuarioRepository(),
            ),
          ),
        );

        repo.controladorFamiliar.add([
          Notificacion(
            idNotificacion: 'b_leido',
            idFamiliares: const ['fam_1'],
            fecha: DateTime(2026, 11, 18, 8, 5),
            titulo: 'Sin mensaje',
            mensaje: '',
            leidaPor: const ['fam_1'],
          ),
          Notificacion(
            idNotificacion: 'b_menu',
            idFamiliares: const ['fam_1'],
            fecha: DateTime(2026, 11, 19, 12, 30),
            titulo: 'Menú disponible',
            mensaje: 'Ya podéis consultar el menú de noviembre',
            tipo: Notificacion.tipoMenuMensual,
          ),
        ]);
        await tester.pump();

        expect(find.text('Leído'), findsOneWidget);
        expect(find.text('Nuevo'), findsOneWidget);
        expect(find.text('Administración · 18/11/2026 · 08:05'), findsOneWidget);
        expect(find.text('Administración · 19/11/2026 · 12:30'), findsOneWidget);

        // Abrir aviso ya leído: no debe volver a marcarse como leído
        await tester.tap(find.text('Sin mensaje'));
        await tester.pump();
        await tester.pump();
        expect(repo.marcadasLeidas, isEmpty);
        expect(find.text('Sin contenido adicional.'), findsOneWidget);
        await tester.tap(find.text('Cerrar'));
        await tester.pump();

        // Abrir aviso de menú mensual: se marca leído y muestra "Ver el menú"
        await tester.tap(find.text('Menú disponible'));
        await tester.pump();
        await tester.pump();
        expect(repo.marcadasLeidas, ['b_menu:fam_1']);
        expect(find.text('Ver el menú'), findsOneWidget);
        await tester.tap(find.text('Cerrar'));
        await tester.pump();
      },
    );

    testWidgets(
      'muestra badges Pendiente, Permitido y Denegado en autorizaciones familiares',
      (tester) async {
        configurarPantalla(tester);
        final repo = _FakeNotificacionRepository();
        addTearDown(repo.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: BuzonFamiliarPage(
              familiar: familiar,
              notificacionService: repo,
              tareaRepository: _FakeTareaRepository(),
              usuarioRepository: _FakeUsuarioRepository(),
            ),
          ),
        );

        repo.controladorFamiliar.add([
          Notificacion(
            idNotificacion: 'au_1',
            idFamiliares: const ['fam_1'],
            fecha: DateTime(2026, 11, 20, 9, 0),
            titulo: 'Salida museo',
            tipo: Notificacion.tipoAutorizacionActividad,
            alumnoObjetivoNombre: 'Leo',
            estadoAutorizacion: 'pendiente',
          ),
          Notificacion(
            idNotificacion: 'au_2',
            idFamiliares: const ['fam_1'],
            fecha: DateTime(2026, 11, 20, 10, 0),
            titulo: 'Salida teatro',
            tipo: Notificacion.tipoAutorizacionActividad,
            alumnoObjetivoNombre: 'Leo',
            estadoAutorizacion: 'permitido',
          ),
          Notificacion(
            idNotificacion: 'au_3',
            idFamiliares: const ['fam_1'],
            fecha: DateTime(2026, 11, 20, 11, 0),
            titulo: 'Salida piscina',
            tipo: Notificacion.tipoAutorizacionActividad,
            alumnoObjetivoNombre: 'Leo',
            estadoAutorizacion: 'denegado',
          ),
        ]);
        await tester.pump();

        expect(find.text('Pendiente'), findsOneWidget);
        expect(find.text('Permitido'), findsOneWidget);
        expect(find.text('Denegado'), findsOneWidget);
        expect(find.text('Alumno: Leo'), findsNWidgets(3));
      },
    );
  });

  group('HU 36 - NotificacionesPage (carga, error, tipos, caché y pantalla completa)', () {
    testWidgets(
      'muestra indicador de carga, error normal y error/vacío accesibles en SoloPictogramas',
      (tester) async {
        final repo = _FakeNotificacionRepository();
        final audio = _FakeAudioService();
        addTearDown(repo.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: NotificacionesPage(
              alumno: alumno,
              servicio: repo,
              usuarioRepository: _FakeUsuarioRepository(),
              audio: audio,
            ),
          ),
        );
        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        repo.controladorAlumno.addError(Exception('fallo red'));
        await tester.pump();
        expect(find.text('No se pudieron cargar los avisos.'), findsOneWidget);

        // En SoloPictogramas muestra icono semántico de error y luego estado vacío audible
        final repoPicto = _FakeNotificacionRepository();
        addTearDown(repoPicto.dispose);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: SoloPictogramasScope(
              activo: true,
              child: NotificacionesPage(
                alumno: alumno,
                servicio: repoPicto,
                usuarioRepository: _FakeUsuarioRepository(),
                audio: audio,
              ),
            ),
          ),
        );
        repoPicto.controladorAlumno.addError(Exception('fallo'));
        await tester.pump();
        expect(find.text('No se pudieron cargar los avisos.'), findsNothing);
        expect(
          find.bySemanticsLabel('No se pudieron cargar los avisos.'),
          findsOneWidget,
        );

        repoPicto.controladorAlumno.add(const []);
        await tester.pump();
        expect(find.text('No tienes avisos.'), findsNothing);
        await tester.tap(find.bySemanticsLabel('No tienes avisos'));
        await tester.pump();
        expect(audio.leidos, ['No tienes avisos.']);
      },
    );

    testWidgets(
      'muestra chips de tipo, respaldo de título/emisor, Leído/No leído y cachea emisores',
      (tester) async {
        configurarPantalla(tester);
        final repo = _FakeNotificacionRepository();
        final usuarios = _FakeUsuarioRepository();
        addTearDown(repo.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: NotificacionesPage(
              alumno: alumno,
              servicio: repo,
              usuarioRepository: usuarios,
              audio: _FakeAudioService(),
            ),
          ),
        );

        repo.controladorAlumno.add([
          Notificacion(
            idNotificacion: 'x1',
            idAlumnos: const ['alum_1'],
            fecha: DateTime(2026, 11, 20, 9, 0),
            titulo: 'Aviso sin cuerpo',
            mensaje: '   ',
            emisorId: 'prof_1',
            emisorNombre: 'Profe Laura',
            leidaPor: const ['alum_1'],
          ),
          Notificacion(
            idNotificacion: 'x2',
            idAlumnos: const ['alum_1'],
            fecha: DateTime(2026, 11, 20, 9, 10),
            titulo: 'Invitación parque',
            mensaje: '¿Vienes al parque?',
            emisorId: 'prof_1',
            emisorNombre: 'Profe Laura',
            tipo: Notificacion.tipoInvitacionPlan,
          ),
          Notificacion(
            idNotificacion: 'x3',
            idAlumnos: const ['alum_1'],
            fecha: DateTime(2026, 11, 20, 9, 20),
            titulo: 'Amistad',
            mensaje: 'Quiere ser tu amigo',
            tipo: Notificacion.tipoSolicitudAmistad,
          ),
          Notificacion(
            idNotificacion: 'x4',
            idAlumnos: const ['alum_1'],
            fecha: DateTime(2026, 11, 20, 9, 30),
            titulo: 'Propuesta',
            mensaje: 'Mejor ir a la biblioteca',
            tipo: Notificacion.tipoContrapropuestaPlan,
          ),
          Notificacion(
            idNotificacion: 'x5',
            idAlumnos: const ['alum_1'],
            fecha: DateTime(2026, 11, 20, 9, 40),
            titulo: 'Respuesta',
            mensaje: '¡Sí, nos vemos allí!',
            tipo: Notificacion.tipoRespuestaInvitacionOcio,
          ),
        ]);
        await tester.pump();
        await tester.pump();

        expect(find.text('Aviso sin cuerpo'), findsOneWidget);
        expect(find.text('Leído'), findsOneWidget);
        expect(find.text('No leído'), findsNWidgets(4));
        expect(find.text('Invitación'), findsOneWidget);
        expect(find.text('Amistad'), findsOneWidget);
        expect(find.text('Propuesta'), findsOneWidget);
        expect(find.text('Respuesta'), findsOneWidget);
        expect(find.text('Tu profesor'), findsNWidgets(3));
        // prof_1 se consulta una sola vez aunque aparezca en dos avisos
        expect(usuarios.idsConsultados, ['prof_1']);
      },
    );

    testWidgets(
      'detalle en pantalla pequeña no usa diálogo ni scroll y en SoloPictogramas lee texto exacto',
      (tester) async {
        configurarPantalla(tester, const Size(400, 640));
        final repo = _FakeNotificacionRepository();
        final audio = _FakeAudioService();
        addTearDown(repo.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: SoloPictogramasScope(
              activo: true,
              child: NotificacionesPage(
                alumno: alumno,
                servicio: repo,
                usuarioRepository: _FakeUsuarioRepository(),
                audio: audio,
              ),
            ),
          ),
        );

        repo.controladorAlumno.add([
          Notificacion(
            idNotificacion: 'det_1',
            idAlumnos: const ['alum_1'],
            fecha: DateTime(2026, 11, 20, 10, 0),
            titulo: 'Aviso de Laura',
            mensaje: 'Recoge tu mochila',
            emisorId: 'prof_1',
            emisorNombre: 'Profe Laura',
          ),
        ]);
        await tester.pump();
        await tester.pump();

        await tester.tap(
          find.descendant(
            of: find.byType(ListView),
            matching: find.byType(InkWell),
          ).first,
        );
        await tester.pumpAndSettle();

        expect(repo.marcadasLeidas, ['det_1:alum_1']);
        expect(find.byType(Dialog), findsNothing);
        expect(find.byType(SingleChildScrollView), findsNothing);
        expect(find.text('Recoge tu mochila'), findsNothing);
        expect(find.text('Profe Laura'), findsNothing);
        expect(find.text('Escuchar'), findsNothing);
        expect(find.text('ENTENDIDO'), findsNothing);

        await tester.tap(find.bySemanticsLabel('Escuchar'));
        await tester.pump();
        expect(audio.leidos, [
          'Recoge tu mochila. Te lo envía Profe Laura.',
        ]);

        await tester.tap(find.bySemanticsLabel('Entendido'));
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel('Mis avisos'), findsOneWidget);
      },
    );
  });
}
