import 'package:flutter_test/flutter_test.dart';
import 'package:manu/data/amistad_repository.dart';
import 'package:manu/models/estado_acceso_tiempo_libre.dart';
import 'package:manu/models/invitacion_plan.dart';
import 'package:manu/models/notificacion.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/models/usuario.dart';

void main() {
  final ahora = DateTime(2026, 12, 11, 16, 0);

  Usuario alumno(String id) => Usuario(
    id: id,
    nombreUsuario: id,
    nombre: id.toUpperCase(),
    rol: RolUsuario.alumno,
    accesoTiempoLibre: EstadoAccesoTiempoLibre.aprobado,
  );

  Tarea plan({List<String> alumnoIds = const ['ana'], String lugar = 'Plaza'}) {
    final d = DateTime(2026, 12, 11);
    return Tarea(
      id: 'plan_1',
      nombre: 'Parque',
      descripcion: '',
      fecha: d,
      horario: 'tarde',
      horaInicio: d.add(const Duration(hours: 17)),
      horaFinal: d.add(const Duration(hours: 18)),
      aulaId: lugar,
      creadaPor: 'ana',
      alumnoIds: alumnoIds,
    );
  }

  final ana = alumno('ana');
  final beto = alumno('beto');
  final carla = alumno('carla');

  AmistadRepository repo({DateTime? en}) =>
      AmistadRepository(ahora: () => en ?? ahora);

  /// Ana invita a Beto y devuelve la invitación pendiente.
  Future<(AmistadRepository, InvitacionPlan)> invitado() async {
    final r = repo();
    final s = await r.enviarSolicitud(de: ana, para: beto);
    await r.responderSolicitud(solicitud: s, yo: beto, aceptar: true);
    final inv = (await r.invitarAmigos(
      anfitrion: ana,
      plan: plan(),
      amigos: [beto],
    )).single;
    return (r, inv);
  }

  group('HU 39 - Modelo', () {
    test('la invitación guarda el lugar del plan', () async {
      final (_, inv) = await invitado();
      expect(inv.lugar, 'Plaza');
      expect(InvitacionPlan.fromMap(inv.toMap()).lugar, 'Plaza');
    });

    test('la alternativa se guarda y se lee igual', () {
      final inv = InvitacionPlan(
        tareaId: 'plan_1',
        tareaNombre: 'Parque',
        horaInicio: DateTime(2026, 12, 11, 17),
        horaFinal: DateTime(2026, 12, 11, 18),
        anfitrionId: 'ana',
        anfitrionNombre: 'Ana',
        invitadoId: 'beto',
        invitadoNombre: 'Beto',
        fecha: ahora,
        lugar: 'Plaza',
        estado: EstadoInvitacionPlan.contrapropuesta,
        propuestaActividad: 'Cine',
        fechaPropuesta: ahora,
      );
      final leida = InvitacionPlan.fromMap(inv.toMap());
      expect(leida.estaContrapropuesta, isTrue);
      expect(leida.propuestaActividad, 'Cine');
      expect(leida.propuestaLugar, isNull);
      expect(leida.cambiaActividad, isTrue);
      expect(leida.cambiaLugar, isFalse);
      // Lo que no cambia se queda como estaba
      expect(leida.textoPlanFinal, '«Cine» en «Plaza»');
    });

    test('una invitación antigua, sin los campos nuevos, se sigue leyendo', () {
      final leida = InvitacionPlan.fromMap({
        'tareaId': 'plan_1',
        'tareaNombre': 'Parque',
        'anfitrionId': 'ana',
        'invitadoId': 'beto',
        'estado': 'pendiente',
      });
      expect(leida.lugar, '');
      expect(leida.tieneAlternativa, isFalse);
    });

    test('solo cuenta como alternativa lo que de verdad cambia', () {
      expect(InvitacionPlan.alternativaDe('  parque ', 'Parque'), isNull);
      expect(InvitacionPlan.alternativaDe('', 'Parque'), isNull);
      expect(InvitacionPlan.alternativaDe(null, 'Parque'), isNull);
      expect(
        InvitacionPlan.alternativaDe('  Ir   al cine ', 'Parque'),
        'Ir al cine',
      );
    });

    test('el aviso de la alternativa pide respuesta, el informativo no', () {
      final pide = Notificacion(
        idNotificacion: 'n1',
        fecha: ahora,
        tipo: Notificacion.tipoContrapropuestaPlan,
      );
      final informa = Notificacion(
        idNotificacion: 'n2',
        fecha: ahora,
        tipo: Notificacion.tipoAvisoPlan,
      );
      expect(pide.requiereRespuestaDelAlumno, isTrue);
      expect(informa.requiereRespuestaDelAlumno, isFalse);
    });
  });

  group('HU 39 - Proponer una alternativa', () {
    test('el invitado propone otra actividad y otro lugar', () async {
      final (r, inv) = await invitado();

      final nueva = await r.proponerAlternativa(
        invitacion: inv,
        yo: beto,
        actividad: 'Cine',
        lugar: 'Nervión',
      );

      expect(nueva.estaContrapropuesta, isTrue);
      expect(nueva.propuestaActividad, 'Cine');
      expect(nueva.propuestaLugar, 'Nervión');
      // El anfitrión la ve entre las invitaciones que ha enviado
      final enviadas = await r.streamInvitacionesEnviadas('ana').first;
      expect(enviadas.single.estaContrapropuesta, isTrue);
      expect(enviadas.single.textoPlanFinal, '«Cine» en «Nervión»');
    });

    test('se puede cambiar solo la actividad o solo el lugar', () async {
      final (r, inv) = await invitado();
      final soloLugar = await r.proponerAlternativa(
        invitacion: inv,
        yo: beto,
        actividad: 'Parque', // igual que antes: no cuenta
        lugar: 'Jardines',
      );
      expect(soloLugar.cambiaActividad, isFalse);
      expect(soloLugar.cambiaLugar, isTrue);
      expect(soloLugar.textoPlanFinal, '«Parque» en «Jardines»');
    });

    test('hay que cambiar algo', () async {
      final (r, inv) = await invitado();
      expect(
        () => r.proponerAlternativa(
          invitacion: inv,
          yo: beto,
          actividad: 'Parque',
          lugar: 'Plaza',
        ),
        throwsA(isA<AmistadException>()),
      );
      expect(
        () => r.proponerAlternativa(invitacion: inv, yo: beto),
        throwsA(isA<AmistadException>()),
      );
    });

    test('un texto demasiado largo se rechaza', () async {
      final (r, inv) = await invitado();
      expect(
        () => r.proponerAlternativa(
          invitacion: inv,
          yo: beto,
          actividad: 'a' * (InvitacionPlan.maxTexto + 1),
        ),
        throwsA(isA<AmistadException>()),
      );
    });

    test('solo propone el invitado, y solo una vez', () async {
      final (r, inv) = await invitado();
      expect(
        () =>
            r.proponerAlternativa(invitacion: inv, yo: ana, actividad: 'Cine'),
        throwsA(isA<AmistadException>()),
      );
      expect(
        () => r.proponerAlternativa(
          invitacion: inv,
          yo: carla,
          actividad: 'Cine',
        ),
        throwsA(isA<AmistadException>()),
      );
      final hecha = await r.proponerAlternativa(
        invitacion: inv,
        yo: beto,
        actividad: 'Cine',
      );
      expect(
        () => r.proponerAlternativa(
          invitacion: hecha,
          yo: beto,
          actividad: 'Bolera',
        ),
        throwsA(isA<AmistadException>()),
      );
      // Y ya no puede aceptar la invitación de antes
      expect(
        () => r.responderInvitacion(invitacion: hecha, yo: beto, aceptar: true),
        throwsA(isA<AmistadException>()),
      );
    });

    test('no se propone nada sobre un plan que ya ha pasado', () async {
      final (_, inv) = await invitado();
      final tarde = repo(en: DateTime(2026, 12, 11, 19, 0));
      expect(
        () => tarde.proponerAlternativa(
          invitacion: inv,
          yo: beto,
          actividad: 'Cine',
        ),
        throwsA(isA<AmistadException>()),
      );
    });
  });

  group('HU 39 - El anfitrión contesta', () {
    Future<(AmistadRepository, InvitacionPlan)> conAlternativa() async {
      final (r, inv) = await invitado();
      final alt = await r.proponerAlternativa(
        invitacion: inv,
        yo: beto,
        actividad: 'Cine',
        lugar: 'Nervión',
      );
      return (r, alt);
    }

    test('si acepta, la invitación queda aceptada con el plan nuevo', () async {
      final (r, alt) = await conAlternativa();

      final hecha = await r.responderContrapropuesta(
        invitacion: alt,
        yo: ana,
        aceptar: true,
      );

      expect(hecha.estaAceptada, isTrue);
      expect(hecha.tareaNombre, 'Cine');
      expect(hecha.lugar, 'Nervión');
      final guardada = await r.obtenerInvitacion(alt.id);
      expect(guardada!.estaAceptada, isTrue);
      expect(guardada.tareaNombre, 'Cine');
    });

    test('si acepta, los dos tienen el plan nuevo en su agenda', () async {
      final (_, alt) = await conAlternativa();

      final agenda = AmistadRepository.planConAlternativa(
        plan(),
        alt,
        pictogramaId: '1234',
      );

      expect(agenda.nombre, 'Cine');
      expect(agenda.aulaId, 'Nervión');
      expect(agenda.alumnoIds, ['ana', 'beto']);
      expect(agenda.puedeParticipar('ana'), isTrue);
      expect(agenda.puedeParticipar('beto'), isTrue);
      // El dibujo es el de la actividad nueva y no se toma por una lista de pasos
      expect(agenda.pictogramaId, '1234');
      expect(agenda.tienePasos, isFalse);
    });

    test(
      'si solo cambia el lugar, la actividad y sus pasos se quedan',
      () async {
        final (r, inv) = await invitado();
        final alt = await r.proponerAlternativa(
          invitacion: inv,
          yo: beto,
          lugar: 'Jardines',
        );

        final agenda = AmistadRepository.planConAlternativa(plan(), alt);

        expect(agenda.nombre, 'Parque');
        expect(agenda.aulaId, 'Jardines');
        expect(agenda.alumnoIds, contains('beto'));
      },
    );

    test('el invitado no se añade dos veces', () async {
      final (_, alt) = await conAlternativa();
      final agenda = AmistadRepository.planConAlternativa(
        plan(alumnoIds: const ['ana', 'beto']),
        alt,
      );
      expect(agenda.alumnoIds, ['ana', 'beto']);
    });

    test(
      'con "ahora no" el plan no cambia y se puede volver a invitar',
      () async {
        final (r, alt) = await conAlternativa();

        final hecha = await r.responderContrapropuesta(
          invitacion: alt,
          yo: ana,
          aceptar: false,
        );

        expect(hecha.estaContrapropuestaRechazada, isTrue);
        expect(hecha.tareaNombre, 'Parque');

        final otra = await r.invitarAmigos(
          anfitrion: ana,
          plan: plan(),
          amigos: [beto],
        );
        expect(otra, hasLength(1));
        final nueva = await r.obtenerInvitacion(alt.id);
        expect(nueva!.estaPendiente, isTrue);
        expect(nueva.tieneAlternativa, isFalse);
      },
    );

    test('solo contesta el anfitrión, y una sola vez', () async {
      final (r, alt) = await conAlternativa();

      expect(
        () => r.responderContrapropuesta(
          invitacion: alt,
          yo: beto,
          aceptar: true,
        ),
        throwsA(isA<AmistadException>()),
      );
      expect(
        () => r.responderContrapropuesta(
          invitacion: alt,
          yo: carla,
          aceptar: true,
        ),
        throwsA(isA<AmistadException>()),
      );
      final hecha = await r.responderContrapropuesta(
        invitacion: alt,
        yo: ana,
        aceptar: true,
      );
      expect(
        () => r.responderContrapropuesta(
          invitacion: hecha,
          yo: ana,
          aceptar: false,
        ),
        throwsA(isA<AmistadException>()),
      );
    });

    test('no se acepta una alternativa de un plan que ya ha pasado', () async {
      final (_, alt) = await conAlternativa();
      final tarde = repo(en: DateTime(2026, 12, 11, 19, 0));
      expect(
        () => tarde.responderContrapropuesta(
          invitacion: alt,
          yo: ana,
          aceptar: true,
        ),
        throwsA(isA<AmistadException>()),
      );
    });

    test(
      'no se puede contestar a una invitación que no tiene alternativa',
      () async {
        final (r, inv) = await invitado();
        expect(
          () => r.responderContrapropuesta(
            invitacion: inv,
            yo: ana,
            aceptar: true,
          ),
          throwsA(isA<AmistadException>()),
        );
      },
    );
  });
}
