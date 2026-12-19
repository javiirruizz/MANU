import 'package:flutter_test/flutter_test.dart';
import 'package:manu/core/app_theme.dart';
import 'package:manu/data/audio_service.dart';
import 'package:manu/data/notificacion_repository.dart';
import 'package:manu/data/tarea_repository.dart';
import 'package:manu/data/usuario_repository.dart';
import 'package:manu/models/notificacion.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/views/familiar/buzon_familiar_page.dart';
import 'package:manu/views/notificaciones_page.dart';
import 'package:material_ui/material_ui.dart';

class _FakeNotificacionService extends NotificacionRepository {
  List<Notificacion> deFamiliar = [];
  List<Notificacion> deAlumno = [];
  bool fallarFamiliar = false;
  final List<String> marcadasLeidas = [];

  @override
  Stream<List<Notificacion>> watchNotificacionesFamiliar(String idFamiliar) {
    if (fallarFamiliar) {
      return Stream<List<Notificacion>>.error(Exception('error'));
    }
    return Stream.value(deFamiliar);
  }

  @override
  Stream<List<Notificacion>> watchNotificacionesAlumno(String idAlumno) =>
      Stream.value(deAlumno);

  @override
  Future<void> marcarComoLeida(String idNotificacion, String usuarioId) async {
    marcadasLeidas.add('$idNotificacion:$usuarioId');
  }
}

class _FakeUsuarioRepository extends UsuarioRepository {
  @override
  Future<Usuario?> obtenerUsuarioPorId(String id) async => Usuario(
    id: id,
    nombreUsuario: 'emisor.$id',
    nombre: 'Profe Laura',
    rol: RolUsuario.profesor,
  );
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

  group('HU 31, 35 y 36 - Modelo Notificacion y NotificacionRepository offline', () {
    test('serializa, detecta lectura y distingue tipos de respuesta/autorización',
        () {
      final fecha = DateTime(2026, 11, 20, 10, 30);
      final aviso = Notificacion(
        idNotificacion: 'n_1',
        idAlumnos: const ['alum_1'],
        idFamiliares: const ['fam_1'],
        fecha: fecha,
        titulo: 'Excursión al parque',
        mensaje: 'Traer gorra',
        emisorId: 'prof_1',
        emisorNombre: 'Profe Laura',
        leidaPor: const ['alum_1'],
      );
      expect(aviso.estaLeidaPor('alum_1'), isTrue);
      expect(aviso.estaLeidaPor('fam_1'), isFalse);
      expect(aviso.requiereRespuestaDelAlumno, isFalse);

      final restaurada = Notificacion.fromMap('n_1', aviso.toJson());
      expect(restaurada.titulo, 'Excursión al parque');
      expect(restaurada.mensaje, 'Traer gorra');
      expect(restaurada.emisorNombre, 'Profe Laura');

      final invitacion = Notificacion(
        idNotificacion: 'n_2',
        fecha: fecha,
        tipo: Notificacion.tipoInvitacionPlan,
      );
      expect(invitacion.requiereRespuestaDelAlumno, isTrue);

      final auth = Notificacion(
        idNotificacion: 'n_3',
        fecha: fecha,
        tipo: Notificacion.tipoAutorizacionActividad,
      );
      expect(auth.esSolicitudAutorizacion, isTrue);
      expect(auth.estaPendienteAutorizacion, isTrue);
      expect(auth.estaPermitida, isFalse);
      expect(auth.estaDenegada, isFalse);
    });

    test('NotificacionRepository sin Firebase devuelve streams vacíos seguros',
        () async {
      final servicio = NotificacionRepository();
      expect(await servicio.watchNotificacionesAlumno('alum_1').first, isEmpty);
      expect(
        await servicio.watchNotificacionesFamiliar('fam_1').first,
        isEmpty,
      );
      await expectLater(servicio.marcarComoLeida('n_1', 'alum_1'), completes);
    });
  });

  group('HU 31 y 35 - BuzonFamiliarPage', () {
    testWidgets('muestra estado vacío y error de carga', (tester) async {
      final servicio = _FakeNotificacionService();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(tema: TemaColor.azul),
          home: BuzonFamiliarPage(
            familiar: familiar,
            notificacionService: servicio,
            tareaRepository: _FakeTareaRepository(),
            usuarioRepository: _FakeUsuarioRepository(),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Buzón de avisos'), findsOneWidget);
      expect(find.text('No tienes avisos en tu buzón.'), findsOneWidget);

      servicio.fallarFamiliar = true;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(tema: TemaColor.azul),
          home: BuzonFamiliarPage(
            familiar: familiar,
            notificacionService: servicio,
            tareaRepository: _FakeTareaRepository(),
            usuarioRepository: _FakeUsuarioRepository(),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('No se pudieron cargar los avisos.'), findsOneWidget);
    });

    testWidgets(
      'marca aviso como leído al abrir su detalle desde el buzón familiar',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final servicio = _FakeNotificacionService()
          ..deFamiliar = [
            Notificacion(
              idNotificacion: 'av_1',
              idFamiliares: const ['fam_1'],
              fecha: DateTime(2026, 11, 20, 9, 0),
              titulo: 'Reunión trimestral',
              mensaje: 'El martes a las 17:00',
              emisorId: 'prof_1',
              emisorNombre: 'Profe Laura',
            ),
          ];

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: BuzonFamiliarPage(
              familiar: familiar,
              notificacionService: servicio,
              tareaRepository: _FakeTareaRepository(),
              usuarioRepository: _FakeUsuarioRepository(),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Nuevo'), findsOneWidget);
        expect(find.text('Reunión trimestral'), findsOneWidget);

        await tester.tap(find.text('Reunión trimestral'));
        await tester.pump();
        await tester.pump();

        expect(servicio.marcadasLeidas, ['av_1:fam_1']);
        expect(find.text('Cerrar'), findsOneWidget);

        await tester.tap(find.text('Cerrar'));
        await tester.pump();
      },
    );
  });

  group('HU 36 - NotificacionesPage accesible del alumno', () {
    testWidgets('muestra estado vacío cuando no hay avisos', (tester) async {
      final servicio = _FakeNotificacionService();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(tema: TemaColor.azul),
          home: NotificacionesPage(
            alumno: alumno,
            servicio: servicio,
            usuarioRepository: _FakeUsuarioRepository(),
            audio: _FakeAudioService(),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Mis avisos'), findsOneWidget);
      expect(find.text('No tienes avisos.'), findsOneWidget);
    });

    testWidgets(
      'al tocar un aviso lo marca leído y abre pantalla completa accesible sin scroll ni diálogo',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final audio = _FakeAudioService();
        final servicio = _FakeNotificacionService()
          ..deAlumno = [
            Notificacion(
              idNotificacion: 'av_al_1',
              idAlumnos: const ['alum_1'],
              fecha: DateTime(2026, 11, 20, 10, 0),
              titulo: 'Muy bien hoy',
              mensaje: 'Has recogido toda la clase genial',
              emisorId: 'prof_1',
              emisorNombre: 'Profe Laura',
            ),
          ];

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: NotificacionesPage(
              alumno: alumno,
              servicio: servicio,
              usuarioRepository: _FakeUsuarioRepository(),
              audio: audio,
            ),
          ),
        );
        await tester.pump();

        expect(find.text('No leído'), findsOneWidget);
        await tester.tap(find.text('Has recogido toda la clase genial'));
        await tester.pumpAndSettle();

        expect(servicio.marcadasLeidas, ['av_al_1:alum_1']);
        expect(find.text('Aviso'), findsOneWidget);
        expect(find.text('Escuchar'), findsOneWidget);
        expect(find.text('ENTENDIDO'), findsOneWidget);
        expect(find.byType(Dialog), findsNothing);
        expect(find.byType(SingleChildScrollView), findsNothing);

        await tester.tap(find.text('Escuchar'));
        expect(audio.leidos, hasLength(1));

        await tester.tap(find.text('ENTENDIDO'));
        await tester.pumpAndSettle();
        expect(find.text('Mis avisos'), findsOneWidget);
      },
    );
  });
}
