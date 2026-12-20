import 'package:flutter_test/flutter_test.dart';
import 'package:manu/core/app_theme.dart';
import 'package:manu/data/agenda_repository.dart';
import 'package:manu/data/audio_service.dart';
import 'package:manu/data/notificacion_repository.dart';
import 'package:manu/data/avisos_tareas_service.dart';
import 'package:manu/data/tarea_repository.dart';
import 'package:manu/data/usuario_repository.dart';
import 'package:manu/models/paso.dart';
import 'package:manu/models/pictograma.dart';
import 'package:manu/models/plan_b.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/viewmodels/agenda_view_model.dart';
import 'package:manu/viewmodels/auth_view_model.dart';
import 'package:manu/viewmodels/gestor_tareas_view_model.dart';
import 'package:manu/views/widgets/pictograma_imagen.dart';
import 'package:manu/views/widgets/seccion_rutina.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _FakeTareaRepository extends TareaRepository {
  String? ultimoEnlace;

  @override
  Future<void> actualizarRecursosMultimedia(
    String tareaId, {
    String? videoUrl,
    String? audioUrl,
    String? enlaceWeb,
  }) async {
    ultimoEnlace = enlaceWeb;
  }

  @override
  Future<List<Tarea>> getTareasPorFecha(DateTime fecha) async => const [];

  @override
  Stream<List<Tarea>> streamTareasAlumnoDesde(String alumnoId, DateTime d) =>
      Stream.value(const []);
}

class _FakeUsuarioRepository extends UsuarioRepository {
  @override
  Future<List<Usuario>> getAlumnos({bool soloActivos = true}) async => const [];
}

class _FakeAudioService extends AudioService {
  final List<String> reproducidos = [];

  @override
  Future<void> reproducirAudio(String url) async => reproducidos.add(url);
}

class _FakeNotificationService extends AvisosTareasService {
  @override
  Future<void> init() async {}

  @override
  Future<void> reprogramar(List<Tarea> tareas) async {}

  @override
  Future<void> cancelarTodos() async {}
}

class _FakeAuthViewModel extends ChangeNotifier implements AuthViewModel {
  @override
  Usuario? get usuario => const Usuario(
    id: 'alum_1',
    nombreUsuario: 'alum1',
    nombre: 'Alumno 1',
    rol: RolUsuario.alumno,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final dia = DateTime(2026, 12, 10);

  group('HU 08.1 y 08.2 - Recursos visuales y multimedia en tareas', () {
    test('Pictograma resuelve URLs PNG y valida extensiones', () {
      const arasaac = Pictograma(idPictograma: '2869', nombre: 'Parque');
      expect(
        arasaac.urlResuelta,
        'https://static.arasaac.org/pictograms/2869/2869_500.png',
      );

      const propio = Pictograma(
        idPictograma: 'custom_1',
        nombre: 'Aula Azul',
        imagenUrl: 'https://mi.cdn/aula.png',
        esDeArasaac: false,
      );
      expect(propio.urlResuelta, 'https://mi.cdn/aula.png');

      expect(Pictograma.esFormatoValido('foto.png'), isTrue);
      expect(Pictograma.esFormatoValido('FOTO.PNG '), isTrue);
      expect(Pictograma.esFormatoValido('documento.pdf'), isFalse);
      expect(Pictograma.esFormatoValido('foto.jpg'), isFalse);
    });

    test('Tarea serializa pictogramas y URLs visuales/multimedia', () {
      final t = Tarea(
        id: 't1',
        nombre: 'Música',
        descripcion: 'Escuchar canción',
        fecha: dia,
        horario: 'mañana',
        horaInicio: dia.add(const Duration(hours: 10)),
        horaFinal: dia.add(const Duration(hours: 11)),
        aulaId: 'Aula 1',
        creadaPor: 'profe_1',
        pasos: const [
          Paso(id: '1', descripcion: 'Oír', orden: 1, pictogramaId: '999'),
        ],
        pictogramas: const [
          Pictograma(idPictograma: '111', nombre: 'Nota'),
        ],
        imagenAdjuntaUrl: 'https://cdn.test/img.png',
        audioUrl: 'https://cdn.test/voz.mp3',
        videoUrl: 'https://cdn.test/video.mp4',
        enlaceWeb: 'https://cole.test/recurso',
      );

      expect(t.pictogramaId, '999');
      expect(t.pictogramaIds, ['111']);

      final sinPictos = t.toMap();
      expect(sinPictos.containsKey('pictogramas'), isFalse);
      expect(sinPictos['imagenAdjuntaUrl'], 'https://cdn.test/img.png');
      expect(sinPictos['audioUrl'], 'https://cdn.test/voz.mp3');
      expect(sinPictos['videoUrl'], 'https://cdn.test/video.mp4');
      expect(sinPictos['enlaceWeb'], 'https://cole.test/recurso');

      final conPictos = t.toMap(includePictogramas: true);
      expect(conPictos['pictogramas'], hasLength(1));

      final leida = Tarea.fromMap('t1', conPictos);
      expect(leida.imagenAdjuntaUrl, 'https://cdn.test/img.png');
      expect(leida.audioUrl, 'https://cdn.test/voz.mp3');
      expect(leida.videoUrl, 'https://cdn.test/video.mp4');
      expect(leida.enlaceWeb, 'https://cole.test/recurso');
      expect(leida.pictogramaIds, ['111']);

      // Plan B hereda audioUrl de respaldo si no define uno propio
      final conPlanB = t.copyWith(
        planesBPropuestos: {
          'alum_1': PropuestaPlanB(
            incidenciaId: 'inc_1',
            motivo: 'Cambio',
            planB: const PlanB(descripcion: 'Pintar'),
            estado: EstadoPropuestaPlanB.aceptado,
            fechaPropuesta: dia,
          ),
        },
      );
      expect(conPlanB.paraAlumno('alum_1').audioUrl, 'https://cdn.test/voz.mp3');
    });

    test('GestorTareasViewModel y AgendaViewModel gestionan recursos multimedia', () async {
      final repo = _FakeTareaRepository();
      final gestor = GestorTareasViewModel(
        tareaRepo: repo,
        usuarioRepo: _FakeUsuarioRepository(),
        notificacionService: NotificacionRepository(),
      );

      await gestor.adjuntarEnlaceWeb('t1', 'https://cole.test/ficha');
      expect(repo.ultimoEnlace, 'https://cole.test/ficha');

      final audio = _FakeAudioService();
      final agenda = AgendaViewModel(
        alumnoId: 'alum_1',
        repository: AgendaRepository(),
        tareaRepository: repo,
        notificaciones: _FakeNotificationService(),
        audioService: audio,
        today: dia,
      );
      agenda.playTaskAudio('https://cdn.test/audio.mp3');
      expect(audio.reproducidos, ['https://cdn.test/audio.mp3']);
      agenda.dispose();
    });

    testWidgets('TarjetaTarea muestra PictogramaImagen y botones de vídeo/enlace cuando hay URLs', (tester) async {
      final conExtras = Tarea(
        id: 't1',
        nombre: 'Ciencias',
        descripcion: '',
        fecha: dia,
        horario: 'mañana',
        horaInicio: dia.add(const Duration(hours: 10)),
        horaFinal: dia.add(const Duration(hours: 11)),
        aulaId: 'Aula 1',
        creadaPor: 'profe_1',
        videoUrl: 'https://cdn.test/video.mp4',
        enlaceWeb: 'https://cole.test',
      );
      final sinExtras = Tarea(
        id: 't2',
        nombre: 'Ciencias',
        descripcion: '',
        fecha: dia,
        horario: 'mañana',
        horaInicio: dia.add(const Duration(hours: 10)),
        horaFinal: dia.add(const Duration(hours: 11)),
        aulaId: 'Aula 1',
        creadaPor: 'profe_1',
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<AuthViewModel>.value(
          value: _FakeAuthViewModel(),
          child: MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: Scaffold(
              body: Row(
                children: [
                  SizedBox(
                    width: 300,
                    height: 520,
                    child: TarjetaTarea(
                      tarea: conExtras,
                      indice: 0,
                      actual: false,
                      completada: false,
                      onToggle: () {},
                    ),
                  ),
                  SizedBox(
                    width: 300,
                    height: 520,
                    child: TarjetaTarea(
                      tarea: sinExtras,
                      indice: 1,
                      actual: false,
                      completada: false,
                      onToggle: () {},
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(PictogramaImagen), findsNWidgets(2));
      expect(find.byTooltip('Ver vídeo'), findsOneWidget);
      expect(find.byTooltip('Abrir enlace'), findsOneWidget);
    });
  });
}
