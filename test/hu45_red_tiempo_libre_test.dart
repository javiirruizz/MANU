import 'package:flutter_test/flutter_test.dart';
import 'package:manu/data/agenda_repository.dart';
import 'package:manu/data/audio_service.dart';
import 'package:manu/data/avisos_tareas_service.dart';
import 'package:manu/data/tarea_repository.dart';
import 'package:manu/data/usuario_repository.dart';
import 'package:manu/models/estado_acceso_tiempo_libre.dart';
import 'package:manu/models/franja_dia.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/viewmodels/agenda_view_model.dart';
import 'package:manu/views/profesor/red_tiempo_libre_page.dart';
import 'package:manu/views/widgets/barra_fecha.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _FakeTareaRepository extends TareaRepository {
  _FakeTareaRepository(this.tareas);

  final List<Tarea> tareas;

  @override
  Stream<List<Tarea>> streamTareasAlumnoDesde(String alumnoId, DateTime d) {
    return Stream.value(tareas);
  }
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
  @override
  Future<void> reproducirExito() async {}

  @override
  Future<void> leerTexto(String texto) async {}
}

void main() {
  const alumno = 'alum_1';
  final hoy = DateTime(2026, 12, 10, 10, 0);

  Tarea tarea(String id, int hora) {
    final d = DateTime(2026, 12, 10);
    return Tarea(
      id: id,
      nombre: id,
      descripcion: '',
      fecha: d,
      horario: hora < FranjaDia.horaInicioTarde ? 'mañana' : 'tarde',
      horaInicio: d.add(Duration(hours: hora)),
      horaFinal: d.add(Duration(hours: hora, minutes: 45)),
      aulaId: '',
      creadaPor: 'profe_1',
      alumnoIds: const [alumno],
    );
  }

  final tareas = [tarea('Asamblea', 9), tarea('Recreo', 11), tarea('Parque', 17)];

  Future<Usuario> profesor(UsuarioRepository repo) async {
    return (await repo.obtenerUsuarioPorId('profe_1'))!;
  }

  AgendaViewModel crearVm(UsuarioRepository usuarios) {
    return AgendaViewModel(
      alumnoId: alumno,
      repository: AgendaRepository(),
      tareaRepository: _FakeTareaRepository(tareas),
      notificaciones: _FakeNotificationService(),
      usuarioRepository: usuarios,
      audioService: _FakeAudioService(),
      today: hoy,
    );
  }

  Future<AgendaViewModel> agenda(UsuarioRepository usuarios) async {
    final vm = crearVm(usuarios);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    return vm;
  }

  group('HU 45 - Acceso a la red Mi tiempo libre', () {
    test('solo puede usarla un alumno o exalumno activo con acceso aprobado', () {
      const base = Usuario(id: 'a', nombreUsuario: 'a', nombre: 'A', rol: RolUsuario.alumno, accesoTiempoLibre: EstadoAccesoTiempoLibre.aprobado);

      expect(base.puedeUsarTiempoLibre, isTrue);
      expect(base.copyWith(rol: RolUsuario.exalumno).puedeUsarTiempoLibre, isTrue);
      expect(base.copyWith(accesoTiempoLibre: EstadoAccesoTiempoLibre.sinSolicitar).puedeUsarTiempoLibre, isFalse);
      expect(base.copyWith(accesoTiempoLibre: EstadoAccesoTiempoLibre.denegado).puedeUsarTiempoLibre, isFalse);
      expect(base.copyWith(estado: EstadoCuenta.suspendida).puedeUsarTiempoLibre, isFalse);
      expect(base.copyWith(rol: RolUsuario.familiar).puedeUsarTiempoLibre, isFalse);
    });

    test('el estado de acceso se guarda y se lee con el usuario', () {
      const u = Usuario(id: 'a', nombreUsuario: 'a', nombre: 'A', rol: RolUsuario.alumno, accesoTiempoLibre: EstadoAccesoTiempoLibre.aprobado);

      expect(Usuario.fromMap('a', u.toMap()).accesoTiempoLibre, EstadoAccesoTiempoLibre.aprobado);
      expect(Usuario.fromMap('a', {'rol': 'alumno'}).accesoTiempoLibre, EstadoAccesoTiempoLibre.sinSolicitar);
    });

    test('cuando el profesor le da acceso el alumno puede usar el tiempo libre', () async {
      final repo = UsuarioRepository();
      expect((await repo.obtenerUsuarioPorId(alumno))!.puedeUsarTiempoLibre, isFalse);

      await repo.cambiarAccesoTiempoLibre(solicitante: await profesor(repo), usuarioId: alumno, nuevoEstado: EstadoAccesoTiempoLibre.aprobado);

      expect((await repo.obtenerUsuarioPorId(alumno))!.puedeUsarTiempoLibre, isTrue);
    });

    test('al bloquear el acceso el alumno queda fuera del módulo', () async {
      final repo = UsuarioRepository();
      await repo.cambiarAccesoTiempoLibre(solicitante: await profesor(repo), usuarioId: alumno, nuevoEstado: EstadoAccesoTiempoLibre.aprobado);

      await repo.cambiarAccesoTiempoLibre(solicitante: await profesor(repo), usuarioId: alumno, nuevoEstado: EstadoAccesoTiempoLibre.denegado);

      final usuario = (await repo.obtenerUsuarioPorId(alumno))!;
      expect(usuario.accesoTiempoLibre, EstadoAccesoTiempoLibre.denegado);
      expect(usuario.puedeUsarTiempoLibre, isFalse);
    });

    test('una familia no puede dar acceso a la red', () async {
      final repo = UsuarioRepository();
      final familiar = (await repo.obtenerUsuarioPorId('fam_1'))!;

      expect(() => repo.cambiarAccesoTiempoLibre(solicitante: familiar, usuarioId: alumno, nuevoEstado: EstadoAccesoTiempoLibre.aprobado), throwsA(isA<AccesoDenegadoException>()));
    });

    test('sin acceso se ve el día entero, sin mañana ni tarde', () async {
      final vm = await agenda(UsuarioRepository());

      expect(vm.tiempoLibreHabilitado, isFalse);
      expect(vm.tasks.map((t) => t.id), ['Asamblea', 'Recreo', 'Parque']);

      vm.dispose();
    });

    test('con acceso la agenda se separa en mañana y tarde', () async {
      final repo = UsuarioRepository();
      await repo.cambiarAccesoTiempoLibre(solicitante: await profesor(repo), usuarioId: alumno, nuevoEstado: EstadoAccesoTiempoLibre.aprobado);
      final vm = await agenda(repo);

      expect(vm.tiempoLibreHabilitado, isTrue);
      expect(vm.franja, FranjaDia.manana);
      expect(vm.tasks.map((t) => t.id), ['Asamblea', 'Recreo']);

      vm.setFranja(FranjaDia.tarde);
      expect(vm.tasks.map((t) => t.id), ['Parque']);

      vm.dispose();
    });

    testWidgets('el botón Mañana / Tarde solo sale a quien tiene acceso', (tester) async {
      Future<AgendaViewModel> mostrar(UsuarioRepository repo) async {
        final vm = crearVm(repo);
        await tester.pumpWidget(ChangeNotifierProvider.value(value: vm, child: const MaterialApp(home: Scaffold(body: BarraFecha()))));
        await tester.pump();
        await tester.pump();
        return vm;
      }

      var vm = await mostrar(UsuarioRepository());
      expect(find.text('Tarde'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      vm.dispose();

      final repo = UsuarioRepository();
      await repo.cambiarAccesoTiempoLibre(solicitante: await profesor(repo), usuarioId: alumno, nuevoEstado: EstadoAccesoTiempoLibre.aprobado);
      vm = await mostrar(repo);
      expect(find.text('Mañana'), findsOneWidget);
      expect(find.text('Tarde'), findsOneWidget);

      await tester.tap(find.text('Tarde'));
      await tester.pump();
      expect(vm.franja, FranjaDia.tarde);

      await tester.pumpWidget(const SizedBox());
      vm.dispose();
    });

    testWidgets('el profesor da acceso a un alumno desde la red', (tester) async {
      final repo = UsuarioRepository();
      final profe = await profesor(repo);

      await tester.pumpWidget(MaterialApp(home: RedTiempoLibrePage(solicitante: profe, repositorio: repo)));
      await tester.pump();

      expect(find.text('Con acceso (0)'), findsOneWidget);
      await tester.tap(find.text('Dar acceso').first);
      await tester.pumpAndSettle();

      expect(find.text('Con acceso (1)'), findsOneWidget);
      expect((await repo.obtenerUsuarioPorId(alumno))!.puedeUsarTiempoLibre, isTrue);
    });
  });
}
