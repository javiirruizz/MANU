import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:manu/core/app_theme.dart';
import 'package:manu/data/clase_repository.dart';
import 'package:manu/data/usuario_repository.dart';
import 'package:manu/models/aula.dart';
import 'package:manu/models/clase.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/viewmodels/usuario_view_model.dart';
import 'package:manu/views/widgets/crear_clase_dialog.dart';
import 'package:material_ui/material_ui.dart';

class _FakeUsuarioRepository extends UsuarioRepository {
  @override
  Future<List<Usuario>> listarUsuarios({RolUsuario? filtroRol}) async =>
      List.of(await super.listarUsuarios(filtroRol: filtroRol));
}

class _FakeClaseRepository implements ClaseRepository {
  final List<Clase> clases = [];
  final StreamController<List<Clase>> _ctrl =
      StreamController<List<Clase>>.broadcast();
  int _seq = 1;

  @override
  Stream<List<Clase>> getClasesStream() async* {
    yield List<Clase>.unmodifiable(clases);
    yield* _ctrl.stream;
  }

  @override
  Future<List<Clase>> getClases() async => List<Clase>.unmodifiable(clases);

  @override
  Future<String> crearClase({
    required String nombre,
    String descripcion = '',
    String animal = '',
  }) async {
    final id = 'clase_${_seq++}';
    clases.add(
      Clase(
        id: id,
        nombre: nombre.trim(),
        descripcion: descripcion.trim(),
        animal: animal,
        creadoEn: DateTime(2026, 5, 1),
      ),
    );
    clases.sort((a, b) => a.nombre.compareTo(b.nombre));
    _ctrl.add(List<Clase>.unmodifiable(clases));
    return id;
  }

  @override
  Future<void> eliminarClase(String id) async {
    clases.removeWhere((c) => c.id == id);
    _ctrl.add(List<Clase>.unmodifiable(clases));
  }
}

void main() {
  const admin = Usuario(
    id: 'admin_1',
    nombreUsuario: 'admin.hu04',
    nombre: 'Admin Centro',
    rol: RolUsuario.administrador,
  );

  const alumnoSinPermiso = Usuario(
    id: 'alum_solo',
    nombreUsuario: 'alum.hu04',
    nombre: 'Alumno',
    rol: RolUsuario.alumno,
  );

  group('HU 04 - Modelos Clase y Aula', () {
    test('Clase y Aula serializan y deserializan correctamente', () {
      final fecha = DateTime(2026, 9, 1, 9, 0);
      final clase = Clase(
        id: 'c_1',
        nombre: '1º Primaria A',
        descripcion: 'Aula inclusiva',
        creadoEn: fecha,
      );
      final mapClase = clase.toMap();
      final restaurada = Clase.fromMap('c_1', {
        ...mapClase,
        'creadoEn': fecha.toIso8601String(),
      });
      expect(restaurada.nombre, '1º Primaria A');
      expect(restaurada.descripcion, 'Aula inclusiva');
      expect(restaurada.creadoEn, fecha);

      const aula = Aula(
        id: 'a_1',
        nombre: 'Aula Azul',
        descripcion: 'Planta baja',
        capacidad: 12,
      );
      final aulaRestaurada = Aula.fromMap('a_1', aula.toMap());
      expect(aulaRestaurada.nombre, 'Aula Azul');
      expect(aulaRestaurada.descripcion, 'Planta baja');
      expect(aulaRestaurada.capacidad, 12);
    });
  });

  group('HU 04 - Asignación de estudiantes a clase/aula', () {
    test(
      'UsuarioRepository.asignarClase exige permiso y actualiza claseId',
      () async {
        final repo = UsuarioRepository();
        final alumnos = await repo.getAlumnos();
        final alumno = alumnos.first;

        await expectLater(
          repo.asignarClase(
            solicitante: alumnoSinPermiso,
            alumnoId: alumno.id,
            claseId: 'c_1',
          ),
          throwsA(isA<AccesoDenegadoException>()),
        );

        await repo.asignarClase(
          solicitante: admin,
          alumnoId: alumno.id,
          claseId: 'c_1',
        );
        final actualizado = await repo.obtenerUsuarioPorId(alumno.id);
        expect(actualizado?.claseId, 'c_1');

        await repo.modificarUsuario(
          solicitante: admin,
          usuarioId: alumno.id,
          nombre: alumno.nombre,
          nombreUsuario: alumno.nombreUsuario,
          limpiarClase: true,
        );
        final sinClase = await repo.obtenerUsuarioPorId(alumno.id);
        expect(sinClase?.claseId, isNull);
      },
    );

    test(
      'UsuarioViewModel.asignarClase actualiza el alumno y mantiene el listado',
      () async {
        final repo = _FakeUsuarioRepository();
        final alumnos = await repo.getAlumnos();
        final alumno = alumnos.first;
        final vm = UsuarioViewModel(repo, solicitante: admin);
        await vm.cargarUsuarios();

        final ok = await vm.asignarClase(
          alumnoId: alumno.id,
          claseId: 'aula_arcoiris',
        );
        expect(ok, isTrue, reason: vm.mensajeError ?? 'sin error');
        expect(
          vm.alumnos.firstWhere((a) => a.id == alumno.id).claseId,
          'aula_arcoiris',
        );
      },
    );
  });

  group('HU 04 - Widget CrearClaseDialog', () {
    testWidgets(
      'valida nombre obligatorio, crea una clase, la lista y la elimina',
      (tester) async {
        tester.view.physicalSize = const Size(600, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final repo = _FakeClaseRepository();

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: Scaffold(
              body: Center(child: CrearClaseDialog(repository: repo)),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Crear y Gestionar Clases'), findsOneWidget);
        expect(find.text('No hay clases creadas todavía.'), findsOneWidget);

        // Enviar vacío muestra validación
        await tester.tap(find.text('Crear clase'));
        await tester.pump();
        expect(find.text('El nombre de la clase es obligatorio'), findsOneWidget);

        // Crear nueva clase
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nombre de la clase *'),
          '1º Primaria A',
        );
        await tester.enterText(
          find.widgetWithText(
            TextFormField,
            'Descripción / Observaciones (opcional)',
          ),
          'Grupo de mañana',
        );
        // Cada clase lleva su animal (solo para clases)
        await tester.tap(find.text('🐜'));
        await tester.pump();
        await tester.tap(find.text('Crear clase'));
        await tester.pump();
        await tester.pump();

        expect(find.text('1º Primaria A'), findsOneWidget);
        expect(find.text('0 alumnos · Grupo de mañana'), findsOneWidget);
        expect(repo.clases.single.animal, 'hormiga');
        expect(find.text('1 clase(s)'), findsOneWidget);
        expect(repo.clases.length, 1);

        // Eliminar con confirmación
        // El formulario es más alto (animales): la lista queda más abajo
        await tester.ensureVisible(find.byTooltip('Eliminar clase'));
        await tester.pump();
        await tester.tap(find.byTooltip('Eliminar clase'));
        await tester.pump();
        expect(find.text('¿Eliminar clase?'), findsOneWidget);

        await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
        await tester.pump();
        await tester.pump();

        expect(repo.clases, isEmpty);
        expect(find.text('No hay clases creadas todavía.'), findsOneWidget);
      },
    );
  });
}
