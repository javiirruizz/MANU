import 'package:flutter_test/flutter_test.dart';
import 'package:manu/core/app_theme.dart';
import 'package:manu/data/amistad_repository.dart';
import 'package:manu/models/estado_acceso_tiempo_libre.dart';
import 'package:manu/models/invitacion_plan.dart';
import 'package:manu/models/notificacion.dart';
import 'package:manu/models/solicitud_amistad.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/views/widgets/invitar_amigos_dialog.dart';
import 'package:manu/views/widgets/routine_section.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final ahora = DateTime(2026, 12, 11, 16, 0);

  Usuario alumno(
    String id, {
    EstadoAccesoTiempoLibre acceso = EstadoAccesoTiempoLibre.aprobado,
  }) => Usuario(
    id: id,
    nombreUsuario: id,
    nombre: id.toUpperCase(),
    rol: RolUsuario.alumno,
    accesoTiempoLibre: acceso,
  );

  Tarea plan({
    String id = 'plan_1',
    String creadaPor = 'ana',
    List<String> alumnoIds = const ['ana'],
    int horaInicio = 17,
    int horaFinal = 18,
  }) {
    final d = DateTime(2026, 12, 11);
    return Tarea(
      id: id,
      nombre: 'Parque',
      descripcion: '',
      fecha: d,
      horario: horaInicio < 14 ? 'mañana' : 'tarde',
      horaInicio: d.add(Duration(hours: horaInicio)),
      horaFinal: d.add(Duration(hours: horaFinal)),
      aulaId: '',
      creadaPor: creadaPor,
      alumnoIds: alumnoIds,
    );
  }

  final ana = alumno('ana');
  final beto = alumno('beto');
  final carla = alumno('carla');

  AmistadRepository repo() => AmistadRepository(ahora: () => ahora);

  /// Deja a Ana y Beto como amigos.
  Future<AmistadRepository> conAmigos() async {
    final r = repo();
    final s = await r.enviarSolicitud(de: ana, para: beto);
    await r.responderSolicitud(solicitud: s, yo: beto, aceptar: true);
    return r;
  }

  group('HU 37.2 - Modelos', () {
    test('el id de la pareja no depende de quién pide la amistad', () {
      expect(SolicitudAmistad.idPar('ana', 'beto'), 'ana_beto');
      expect(SolicitudAmistad.idPar('beto', 'ana'), 'ana_beto');
    });

    test('los miembros salen siempre en el mismo orden', () {
      final s = SolicitudAmistad(
        id: 'ana_beto',
        solicitanteId: 'beto',
        solicitanteNombre: 'Beto',
        destinatarioId: 'ana',
        destinatarioNombre: 'Ana',
        fecha: ahora,
      );
      expect(s.miembros, ['ana', 'beto']);
      expect(s.otroMiembro('beto'), 'ana');
      expect(s.nombreDelOtro('ana'), 'Beto');
    });

    test('la petición y la invitación se guardan y se leen igual', () {
      final s = SolicitudAmistad(
        id: 'ana_beto',
        solicitanteId: 'ana',
        solicitanteNombre: 'Ana',
        destinatarioId: 'beto',
        destinatarioNombre: 'Beto',
        fecha: ahora,
        estado: EstadoSolicitudAmistad.aceptada,
      );
      final s2 = SolicitudAmistad.fromMap('ana_beto', s.toMap());
      expect(s2.estado, EstadoSolicitudAmistad.aceptada);
      expect(s2.solicitanteId, 'ana');
      expect(s2.fecha, ahora);

      final i = InvitacionPlan(
        tareaId: 'plan_1',
        tareaNombre: 'Parque',
        horaInicio: DateTime(2026, 12, 11, 17),
        horaFinal: DateTime(2026, 12, 11, 18),
        anfitrionId: 'ana',
        anfitrionNombre: 'Ana',
        invitadoId: 'beto',
        invitadoNombre: 'Beto',
        fecha: ahora,
      );
      expect(i.id, 'plan_1_beto');
      final i2 = InvitacionPlan.fromMap(i.toMap());
      expect(i2.estado, EstadoInvitacionPlan.pendiente);
      expect(i2.horaFinal, DateTime(2026, 12, 11, 18));
      expect(i2.haCaducado(DateTime(2026, 12, 11, 18, 1)), isTrue);
      expect(i2.haCaducado(ahora), isFalse);
    });

    test('el aviso guarda a qué petición o invitación responde', () {
      final n = Notificacion(
        idNotificacion: 'n1',
        fecha: ahora,
        tipo: Notificacion.tipoInvitacionPlan,
        referenciaId: 'plan_1_beto',
      );
      expect(n.requiereRespuestaDelAlumno, isTrue);
      expect(n.esSolicitudAmistad, isFalse);
      expect(Notificacion.fromJson(n.toJson()).referenciaId, 'plan_1_beto');
      expect(
        Notificacion(idNotificacion: 'n2', fecha: ahora).requiereRespuestaDelAlumno,
        isFalse,
      );
    });

    test('solo es plan para invitar una tarea de la tarde creada por uno mismo', () {
      expect(AmistadRepository.esPlanInvitable(plan(), 'ana', ahora), isTrue);
      // La creó el profesor
      expect(
        AmistadRepository.esPlanInvitable(plan(creadaPor: 'profe'), 'ana', ahora),
        isFalse,
      );
      // De la mañana, en horario escolar (el 11/12/2026 es viernes)
      expect(
        AmistadRepository.esPlanInvitable(
          plan(horaInicio: 10, horaFinal: 11),
          'ana',
          DateTime(2026, 12, 11, 9, 0),
        ),
        isFalse,
      );
      // Ya ha terminado
      expect(
        AmistadRepository.esPlanInvitable(
          plan(horaInicio: 14, horaFinal: 15),
          'ana',
          ahora,
        ),
        isFalse,
      );
    });
  });

  group('HU 37.2 - Peticiones de amistad', () {
    test('al aceptar, los dos son amigos', () async {
      final r = repo();
      final s = await r.enviarSolicitud(de: ana, para: beto);
      expect(s.estaPendiente, isTrue);
      expect(AmistadRepository.amigosDe(await r.streamSolicitudes('ana').first, 'ana'), isEmpty);

      final aceptada = await r.responderSolicitud(solicitud: s, yo: beto, aceptar: true);

      expect(aceptada.estaAceptada, isTrue);
      expect(await r.streamAmigosIds('ana').first, {'beto'});
      expect(await r.streamAmigosIds('beto').first, {'ana'});
    });

    test('con "ahora no" no son amigos', () async {
      final r = repo();
      final s = await r.enviarSolicitud(de: ana, para: beto);

      await r.responderSolicitud(solicitud: s, yo: beto, aceptar: false);

      expect(await r.streamAmigosIds('ana').first, isEmpty);
      expect((await r.obtenerSolicitud('ana_beto'))!.estaRechazada, isTrue);
    });

    test('solo contesta quien recibe la petición, y una sola vez', () async {
      final r = repo();
      final s = await r.enviarSolicitud(de: ana, para: beto);

      expect(
        () => r.responderSolicitud(solicitud: s, yo: ana, aceptar: true),
        throwsA(isA<AmistadException>()),
      );
      expect(
        () => r.responderSolicitud(solicitud: s, yo: carla, aceptar: true),
        throwsA(isA<AmistadException>()),
      );

      final hecha = await r.responderSolicitud(solicitud: s, yo: beto, aceptar: false);
      expect(
        () => r.responderSolicitud(solicitud: hecha, yo: beto, aceptar: true),
        throwsA(isA<AmistadException>()),
      );
    });

    test('hace falta tener acceso a Mi tiempo libre, quien pide y quien recibe', () async {
      final r = repo();
      final sinAcceso = alumno('dani', acceso: EstadoAccesoTiempoLibre.sinSolicitar);
      final bloqueado = alumno('eli', acceso: EstadoAccesoTiempoLibre.denegado);

      expect(() => r.enviarSolicitud(de: sinAcceso, para: ana), throwsA(isA<AmistadException>()));
      expect(() => r.enviarSolicitud(de: ana, para: bloqueado), throwsA(isA<AmistadException>()));
      expect(() => r.enviarSolicitud(de: ana, para: ana), throwsA(isA<AmistadException>()));
    });

    test('no se puede pedir dos veces ni a quien ya es amigo', () async {
      final r = repo();
      await r.enviarSolicitud(de: ana, para: beto);
      expect(() => r.enviarSolicitud(de: ana, para: beto), throwsA(isA<AmistadException>()));

      final r2 = await conAmigos();
      expect(() => r2.enviarSolicitud(de: ana, para: beto), throwsA(isA<AmistadException>()));
      expect(() => r2.enviarSolicitud(de: beto, para: ana), throwsA(isA<AmistadException>()));
    });

    test('si los dos se piden la amistad, quedan de amigos', () async {
      final r = repo();
      await r.enviarSolicitud(de: ana, para: beto);

      final s = await r.enviarSolicitud(de: beto, para: ana);

      expect(s.estaAceptada, isTrue);
      expect(await r.streamAmigosIds('ana').first, {'beto'});
    });

    test('tras un "ahora no" se puede volver a pedir', () async {
      final r = repo();
      final s = await r.enviarSolicitud(de: ana, para: beto);
      await r.responderSolicitud(solicitud: s, yo: beto, aceptar: false);

      final nueva = await r.enviarSolicitud(de: beto, para: ana);

      expect(nueva.estaPendiente, isTrue);
      expect(nueva.solicitanteId, 'beto');
    });
  });

  group('HU 37.2 - Invitaciones a planes', () {
    test('se puede invitar a un amigo al plan propio', () async {
      final r = await conAmigos();

      final enviadas = await r.invitarAmigos(anfitrion: ana, plan: plan(), amigos: [beto]);

      expect(enviadas, hasLength(1));
      expect(enviadas.single.estaPendiente, isTrue);
      final recibidas = await r.streamInvitacionesRecibidas('beto').first;
      expect(recibidas.single.tareaNombre, 'Parque');
      expect((await r.streamInvitacionesEnviadas('ana').first).single.invitadoId, 'beto');
    });

    test('solo se invita a amigos, no a cualquiera de la red', () async {
      final r = await conAmigos();

      expect(
        () => r.invitarAmigos(anfitrion: ana, plan: plan(), amigos: [carla]),
        throwsA(isA<AmistadException>()),
      );
      // Con una petición todavía sin aceptar tampoco
      await r.enviarSolicitud(de: ana, para: carla);
      expect(
        () => r.invitarAmigos(anfitrion: ana, plan: plan(), amigos: [carla]),
        throwsA(isA<AmistadException>()),
      );
    });

    test('solo se invita a los planes que uno mismo ha creado', () async {
      final r = await conAmigos();

      // Beto no es el creador del plan de Ana, aunque lo tenga en su agenda
      expect(
        () => r.invitarAmigos(
          anfitrion: beto,
          plan: plan(alumnoIds: const ['ana', 'beto']),
          amigos: [ana],
        ),
        throwsA(isA<AmistadException>()),
      );
      // El plan lo puso el profesor
      expect(
        () => r.invitarAmigos(anfitrion: ana, plan: plan(creadaPor: 'profe'), amigos: [beto]),
        throwsA(isA<AmistadException>()),
      );
    });

    test('un plan que ya ha terminado no admite invitaciones', () async {
      final r = await conAmigos();

      expect(
        () => r.invitarAmigos(
          anfitrion: ana,
          plan: plan(horaInicio: 14, horaFinal: 15),
          amigos: [beto],
        ),
        throwsA(isA<AmistadException>()),
      );
    });

    test('no se repite la invitación a quien ya está invitado o en el plan', () async {
      final r = await conAmigos();
      await r.invitarAmigos(anfitrion: ana, plan: plan(), amigos: [beto]);

      expect(await r.invitarAmigos(anfitrion: ana, plan: plan(), amigos: [beto]), isEmpty);
      expect(
        await r.invitarAmigos(
          anfitrion: ana,
          plan: plan(alumnoIds: const ['ana', 'beto']),
          amigos: [beto],
        ),
        isEmpty,
      );
    });

    test('el invitado acepta o dice "ahora no", y solo él puede contestar', () async {
      final r = await conAmigos();
      final inv = (await r.invitarAmigos(anfitrion: ana, plan: plan(), amigos: [beto])).single;

      expect(
        () => r.responderInvitacion(invitacion: inv, yo: ana, aceptar: true),
        throwsA(isA<AmistadException>()),
      );

      final hecha = await r.responderInvitacion(invitacion: inv, yo: beto, aceptar: true);
      expect(hecha.estaAceptada, isTrue);
      expect((await r.obtenerInvitacion(inv.id))!.estaAceptada, isTrue);
      expect(
        () => r.responderInvitacion(invitacion: hecha, yo: beto, aceptar: false),
        throwsA(isA<AmistadException>()),
      );
    });

    test('tras un "ahora no" el anfitrión puede volver a invitar', () async {
      final r = await conAmigos();
      final inv = (await r.invitarAmigos(anfitrion: ana, plan: plan(), amigos: [beto])).single;
      await r.responderInvitacion(invitacion: inv, yo: beto, aceptar: false);

      final otra = await r.invitarAmigos(anfitrion: ana, plan: plan(), amigos: [beto]);

      expect(otra, hasLength(1));
      expect((await r.obtenerInvitacion(inv.id))!.estaPendiente, isTrue);
    });

    test('no se puede aceptar un plan que ya ha pasado', () async {
      final r = await conAmigos();
      final inv = (await r.invitarAmigos(anfitrion: ana, plan: plan(), amigos: [beto])).single;
      final tarde = AmistadRepository(ahora: () => DateTime(2026, 12, 11, 19, 0));

      expect(
        () => tarde.responderInvitacion(invitacion: inv, yo: beto, aceptar: true),
        throwsA(isA<AmistadException>()),
      );
    });

    testWidgets(
      'InvitarAmigosDialog pagina la lista de amigos sin scroll cuando hay más de 4',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final amigos = [
          for (var i = 1; i <= 6; i++) alumno('amigo_$i'),
        ];

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: Builder(
              builder: (ctx) => Scaffold(
                body: Center(
                  child: FilledButton(
                    onPressed: () => mostrarInvitarAmigos(
                      ctx,
                      plan: plan(),
                      amigos: amigos,
                    ),
                    child: const Text('Abrir'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Abrir'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(ListView), findsNothing);
        expect(find.byType(SingleChildScrollView), findsNothing);
        expect(find.byType(FlechaPagina), findsNWidgets(2));
        expect(find.byType(PuntosPagina), findsOneWidget);
        expect(find.text('AMIGO_1'), findsOneWidget);
        expect(find.text('AMIGO_5'), findsNothing);

        await tester.tap(find.widgetWithIcon(FlechaPagina, Icons.chevron_right));
        await tester.pump();
        expect(find.text('AMIGO_5'), findsOneWidget);
        expect(find.text('AMIGO_6'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
      },
    );
  });
}
