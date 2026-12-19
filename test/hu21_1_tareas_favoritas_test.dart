import 'package:flutter_test/flutter_test.dart';
import 'package:manu/data/agenda_repository.dart';
import 'package:manu/data/audio_service.dart';
import 'package:manu/data/avisos_tareas_service.dart';
import 'package:manu/data/tarea_repository.dart';
import 'package:manu/data/usuario_repository.dart';
import 'package:manu/models/paso.dart';
import 'package:manu/models/resultado_favorita.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/models/tarea_favorita.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/viewmodels/agenda_view_model.dart';
import 'package:manu/views/tarea_detalle_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Tareas de hoy sin Firebase.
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

/// Apunta lo que se lee en voz alta.
class _FakeAudioService extends AudioService {
  final leidos = <String>[];

  @override
  Future<void> reproducirExito() async {}

  @override
  Future<void> leerTexto(String texto) async {
    leidos.add(texto);
  }
}

void main() {
  const alumno = 'alum_1';
  final hoy = DateTime(2026, 12, 10, 9, 0);

  Tarea tarea(String id, String nombre, {DateTime? dia, List<Paso> pasos = const []}) {
    final d = dia ?? DateTime(2026, 12, 10);
    return Tarea(
      id: id,
      nombre: nombre,
      descripcion: '',
      fecha: d,
      horario: 'mañana',
      horaInicio: d.add(const Duration(hours: 10)),
      horaFinal: d.add(const Duration(hours: 10, minutes: 45)),
      aulaId: 'Aula 1',
      creadaPor: 'profe_1',
      alumnoIds: const [alumno],
      pasos: pasos,
    );
  }

  final asamblea = tarea('asamblea', 'Asamblea');
  final manos = tarea('manos', 'Lavarse las manos', pasos: const [Paso(id: 'p1', descripcion: 'Abrir el grifo', orden: 1), Paso(id: 'p2', descripcion: 'Echar jabón', orden: 2)]);
  final recreo = tarea('recreo', 'Recreo');
  final lectura = tarea('lectura', 'Lectura');

  Future<AgendaViewModel> agenda(UsuarioRepository usuarios, {_FakeAudioService? audio}) async {
    final vm = AgendaViewModel(
      alumnoId: alumno,
      repository: AgendaRepository(),
      tareaRepository: _FakeTareaRepository([asamblea, manos, recreo, lectura]),
      notificaciones: _FakeNotificationService(),
      usuarioRepository: usuarios,
      audioService: audio ?? _FakeAudioService(),
      today: hoy,
    );
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    return vm;
  }

  group('HU 21.1 - Tareas favoritas ancladas', () {
    test('la favorita reconoce la misma tarea otro día aunque sea otro documento', () {
      final favorita = TareaFavorita.desdeTarea(manos);
      final manosManana = tarea('manos-11', '  lavarse las MANOS ', dia: DateTime(2026, 12, 11));

      expect(favorita.corresponde(manosManana), isTrue);
      expect(favorita.corresponde(recreo), isFalse);
      expect(favorita.duracionMinutos, 45);
      expect(favorita.pasos.length, 2);
    });

    test('las favoritas se guardan y se leen con el usuario', () {
      final usuario = Usuario(id: alumno, nombreUsuario: 'lola', nombre: 'Lola', rol: RolUsuario.alumno, tareasFavoritas: [TareaFavorita.desdeTarea(manos)]);

      final leido = Usuario.fromMap(alumno, usuario.toMap());

      expect(leido.tareasFavoritas.single.nombre, 'Lavarse las manos');
      expect(leido.tareasFavoritas.single.pasos.map((p) => p.descripcion), ['Abrir el grifo', 'Echar jabón']);
    });

    test('se anclan hasta 3 y la cuarta se rechaza avisando en voz alta', () async {
      final usuarios = UsuarioRepository();
      final audio = _FakeAudioService();
      final vm = await agenda(usuarios, audio: audio);

      expect(await vm.alternarFavorita(asamblea), ResultadoFavorita.anclada);
      expect(await vm.alternarFavorita(manos), ResultadoFavorita.anclada);
      expect(await vm.alternarFavorita(recreo), ResultadoFavorita.anclada);
      expect(await vm.alternarFavorita(lectura), ResultadoFavorita.limiteAlcanzado);

      expect(vm.favoritas.length, Usuario.maxTareasFavoritas);
      expect(vm.esFavorita(lectura), isFalse);
      expect(audio.leidos, [AgendaViewModel.textoLimiteFavoritas]);

      final guardado = await usuarios.obtenerUsuarioPorId(alumno);
      expect(guardado!.tareasFavoritas.map((f) => f.nombre), ['Asamblea', 'Lavarse las manos', 'Recreo']);

      vm.dispose();
    });

    test('al quitar un corazón queda hueco para otra', () async {
      final vm = await agenda(UsuarioRepository());
      await vm.alternarFavorita(asamblea);
      await vm.alternarFavorita(manos);
      await vm.alternarFavorita(recreo);

      expect(await vm.alternarFavorita(manos), ResultadoFavorita.quitada);
      expect(await vm.alternarFavorita(lectura), ResultadoFavorita.anclada);
      expect(vm.favoritas.map((f) => f.nombre), ['Asamblea', 'Recreo', 'Lectura']);

      vm.dispose();
    });

    test('el repositorio no deja guardar más de 3', () {
      final cuatro = [asamblea, manos, recreo, lectura].map(TareaFavorita.desdeTarea).toList();

      expect(() => UsuarioRepository().guardarTareasFavoritas(alumno, cuatro), throwsArgumentError);
    });

    testWidgets('el corazón al lado de la hora se vacía y se llena al pulsarlo', (tester) async {
      final vm = AgendaViewModel(
        alumnoId: alumno,
        repository: AgendaRepository(),
        tareaRepository: _FakeTareaRepository([asamblea]),
        notificaciones: _FakeNotificationService(),
        usuarioRepository: UsuarioRepository(),
        audioService: _FakeAudioService(),
        today: hoy,
      );
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: vm,
          child: MaterialApp(home: TareaDetallePage(tareaId: asamblea.id)),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.byIcon(Icons.favorite_border), findsOneWidget);
      expect(find.byIcon(Icons.favorite), findsNothing);

      await tester.tap(find.byTooltip('Añadir a favoritas'));
      await tester.pump();

      expect(find.byIcon(Icons.favorite), findsOneWidget);
      expect(vm.esFavorita(asamblea), isTrue);

      await tester.tap(find.byTooltip('Quitar de favoritas'));
      await tester.pump();

      expect(find.byIcon(Icons.favorite_border), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      vm.dispose();
    });
  });
}
