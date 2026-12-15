import 'package:flutter_test/flutter_test.dart';
import 'package:manu/core/app_theme.dart';
import 'package:manu/data/asistencia_repository.dart';
import 'package:manu/data/auth_repository.dart';
import 'package:manu/data/usuario_repository.dart';
import 'package:manu/models/asistencia.dart';
import 'package:manu/models/tarea.dart';
import 'package:manu/models/tipo_comida.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/viewmodels/auth_view_model.dart';
import 'package:manu/views/familiar/agenda_familiar_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository(this.sesion);
  final Usuario sesion;

  @override
  Future<Usuario?> restaurarSesion() async => sesion;
}

void main() {
  const profe = Usuario(
    id: 'profe_1',
    nombreUsuario: 'profe.hu33',
    nombre: 'Carlos Tutor',
    rol: RolUsuario.profesor,
  );

  const admin = Usuario(
    id: 'admin_1',
    nombreUsuario: 'admin.hu33',
    nombre: 'Admin Centro',
    rol: RolUsuario.administrador,
  );

  const alumnoBase = Usuario(
    id: 'alum_1',
    nombreUsuario: 'alum1',
    nombre: 'Alumno Uno',
    rol: RolUsuario.alumno,
  );

  final alumnoPasarLista = Usuario(
    id: 'alum_delegado',
    nombreUsuario: 'delegado',
    nombre: 'Alumno Delegado',
    rol: RolUsuario.alumno,
    permisos: {PermisoUsuario.pasarLista},
  );

  const familiarSinHijos = Usuario(
    id: 'fam_0',
    nombreUsuario: 'fam.sin',
    nombre: 'Laura Madre',
    rol: RolUsuario.familiar,
  );

  const familiarVinculado = Usuario(
    id: 'fam_1',
    nombreUsuario: 'fam.con',
    nombre: 'Ana Familiar',
    rol: RolUsuario.familiar,
    alumnoIds: ['alum_1'],
  );

  group('HU 33 - Asistencia, ausencias y agrupación por aula', () {
    test('claveDia, idDoc y RegistroAsistencia.fromMap funcionan correctamente',
        () {
      final fecha = DateTime(2026, 11, 5);
      expect(claveDia(fecha), '2026-11-05');
      expect(RegistroAsistencia.idDoc('2026-11-05', 'alum_1'), '2026-11-05_alum_1');

      final reg = RegistroAsistencia.fromMap({
        'alumnoId': 'alum_1',
        'alumnoNombre': 'Alumno Uno',
        'dia': '2026-11-05',
        'estado': 'ausente',
        'aula': 'Aula Azul',
        'registradoPor': 'profe_1',
        'registradoPorNombre': 'Carlos Tutor',
        'tipoComida': 'sinGluten',
      });

      expect(reg.estado, EstadoAsistencia.ausente);
      expect(reg.aula, 'Aula Azul');
      expect(reg.tipoComida, TipoComida.sinGluten);
    });

    test(
      'agruparPorAula ordena por hora de inicio, ignora Casa y agrupa sin aula',
      () {
        final dia = DateTime(2026, 11, 5);
        const a2 = Usuario(
          id: 'alum_2',
          nombreUsuario: 'alum2',
          nombre: 'Bea',
          rol: RolUsuario.alumno,
        );
        const a3 = Usuario(
          id: 'alum_3',
          nombreUsuario: 'alum3',
          nombre: 'Carlos',
          rol: RolUsuario.alumno,
        );

        final tareas = [
          Tarea(
            id: 't_casa',
            nombre: 'Desayunar',
            descripcion: '',
            fecha: dia,
            horario: 'mañana',
            horaInicio: DateTime(2026, 11, 5, 8, 0),
            horaFinal: DateTime(2026, 11, 5, 8, 30),
            aulaId: 'Casa',
            creadaPor: 'fam_1',
            alumnoIds: const ['alum_1', 'alum_3'],
          ),
          Tarea(
            id: 't_tarde',
            nombre: 'Música',
            descripcion: '',
            fecha: dia,
            horario: 'mañana',
            horaInicio: DateTime(2026, 11, 5, 11, 0),
            horaFinal: DateTime(2026, 11, 5, 12, 0),
            aulaId: 'Aula Música',
            creadaPor: 'profe_1',
            alumnoIds: const ['alum_2'],
          ),
          Tarea(
            id: 't_primera',
            nombre: 'Asamblea',
            descripcion: '',
            fecha: dia,
            horario: 'mañana',
            horaInicio: DateTime(2026, 11, 5, 9, 0),
            horaFinal: DateTime(2026, 11, 5, 9, 45),
            aulaId: 'Aula 1',
            creadaPor: 'profe_1',
            alumnoIds: const ['alum_1'],
          ),
        ];

        final grupos = agruparPorAula(tareas, [alumnoBase, a2, a3]);
        expect(grupos.map((g) => g.aula).toList(), [
          'Aula 1',
          'Aula Música',
          'Sin aula hoy',
        ]);
        expect(grupos[0].alumnos.single.id, 'alum_1');
        expect(grupos[1].alumnos.single.id, 'alum_2');
        expect(grupos[2].alumnos.single.id, 'alum_3');
      },
    );

    test(
      'AsistenciaRepository valida permisos al registrar asistencia o ausencia',
      () async {
        expect(AsistenciaRepository.puedeRegistrar(profe), isTrue);
        expect(AsistenciaRepository.puedeRegistrar(admin), isTrue);
        expect(AsistenciaRepository.puedeRegistrar(alumnoPasarLista), isTrue);
        expect(AsistenciaRepository.puedeRegistrar(alumnoBase), isFalse);
        expect(AsistenciaRepository.puedeRegistrar(familiarVinculado), isFalse);

        final repo = AsistenciaRepository();
        await expectLater(
          repo.marcar(
            autor: familiarVinculado,
            alumno: alumnoBase,
            estado: EstadoAsistencia.ausente,
          ),
          throwsA(isA<AccesoDenegadoException>()),
        );

        await expectLater(
          repo.marcar(
            autor: profe,
            alumno: alumnoBase,
            estado: EstadoAsistencia.ausente,
            aula: 'Aula 1',
          ),
          completes,
        );
        expect(await repo.streamDia(DateTime.now()).first, isEmpty);
        expect(await repo.streamAusentes(DateTime.now()).first, 0);
      },
    );
  });

  group('HU 34 - AgendaFamiliarPage y tareas domésticas', () {
    testWidgets(
      'muestra aviso claro cuando la familia no tiene alumnos vinculados',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final auth = AuthViewModel(_FakeAuthRepository(familiarSinHijos));

        await tester.pumpWidget(
          ChangeNotifierProvider<AuthViewModel>.value(
            value: auth,
            child: MaterialApp(
              theme: AppTheme.build(tema: TemaColor.azul),
              home: const AgendaFamiliarPage(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        expect(
          find.text('No tienes ningún alumno asignado a tu cuenta.'),
          findsOneWidget,
        );
        expect(find.text('Añadir tarea en casa'), findsNothing);
      },
    );

    testWidgets(
      'permite al familiar crear una tarea doméstica para su alumno asignado',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final auth = AuthViewModel(_FakeAuthRepository(familiarVinculado));

        await tester.pumpWidget(
          ChangeNotifierProvider<AuthViewModel>.value(
            value: auth,
            child: MaterialApp(
              theme: AppTheme.build(tema: TemaColor.azul),
              home: const AgendaFamiliarPage(),
            ),
          ),
        );
        await tester.pump();
        await tester.pumpAndSettle();

        expect(find.text('Agenda de:'), findsOneWidget);
        expect(find.text('Añadir tarea en casa'), findsOneWidget);

        await tester.tap(find.text('Añadir tarea en casa'));
        await tester.pumpAndSettle();

        expect(find.text('Nueva tarea doméstica / en casa'), findsOneWidget);

        await tester.tap(find.text('Hacer la cama'));
        await tester.pump();
        await tester.tap(find.text('Crear tarea'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(
          find.text('Tarea doméstica añadida a la agenda.'),
          findsOneWidget,
        );
      },
    );
  });
}
