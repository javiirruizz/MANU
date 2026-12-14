import 'package:flutter_test/flutter_test.dart';
import 'package:manu/data/consentimiento_repository.dart';
import 'package:manu/data/usuario_repository.dart';
import 'package:manu/models/consentimientos_alumno.dart';
import 'package:manu/models/estado_acceso_tiempo_libre.dart';
import 'package:manu/models/tipo_consentimiento.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/views/admin/consentimientos_page.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const alumno = 'alum_1';
  const otroAlumno = 'alum_2';

  late UsuarioRepository usuarios;
  late ConsentimientoRepository repo;
  late Usuario admin;
  late Usuario familiar;

  setUp(() async {
    usuarios = UsuarioRepository();
    repo = ConsentimientoRepository(usuarios: usuarios);
    admin = (await usuarios.obtenerUsuarioPorId('admin_1'))!;
    // fam_1 es la familia de alum_1 en los datos de ejemplo
    familiar = (await usuarios.obtenerUsuarioPorId('fam_1'))!;
  });

  Future<void> concederTodo(String alumnoId) async {
    final fam = familiar.copyWith(alumnoIds: [alumnoId]);
    for (final tipo in TipoConsentimiento.values) {
      await repo.cambiarPorFamilia(familiar: fam, alumnoId: alumnoId, tipo: tipo, conceder: true);
    }
  }

  group('HU 46 - Supervisión de consentimientos y accesos', () {
    test('sin documento ningún consentimiento cuenta como concedido', () async {
      final c = await repo.obtener(alumno);

      expect(TipoConsentimiento.values.any(c.concedido), isFalse);
    });

    test('los consentimientos se guardan y se leen', () {
      const c = ConsentimientosAlumno(alumnoId: alumno, concedidos: {TipoConsentimiento.redSocial});
      final leido = ConsentimientosAlumno.fromMap(alumno, c.toMap());

      expect(leido.concedido(TipoConsentimiento.redSocial), isTrue);
      expect(leido.concedido(TipoConsentimiento.etiquetado), isFalse);
    });

    test('la familia vinculada los da y la administración ve el estado', () async {
      await repo.cambiarPorFamilia(familiar: familiar, alumnoId: alumno, tipo: TipoConsentimiento.subirImagenes, conceder: true);

      final todos = await repo.streamTodos().first;

      expect(todos[alumno]!.concedido(TipoConsentimiento.subirImagenes), isTrue);
      expect(todos.containsKey(otroAlumno), isFalse);
    });

    test('una familia no puede cambiar los de un alumno que no es suyo', () {
      expect(() => repo.cambiarPorFamilia(familiar: familiar, alumnoId: otroAlumno, tipo: TipoConsentimiento.redSocial, conceder: true), throwsA(isA<AccesoDenegadoException>()));
    });

    test('la administración revoca a un alumno y queda en el historial', () async {
      await concederTodo(alumno);

      await repo.revocar(solicitante: admin, alumnoIds: [alumno], tipo: TipoConsentimiento.etiquetado);

      final c = await repo.obtener(alumno);
      expect(c.concedido(TipoConsentimiento.etiquetado), isFalse);
      expect(c.concedido(TipoConsentimiento.subirImagenes), isTrue);

      final historial = await repo.streamHistorial().first;
      expect(historial.first.tipo, TipoConsentimiento.etiquetado);
      expect(historial.first.concedido, isFalse);
      expect(historial.first.porNombre, admin.nombre);
    });

    test('la administración revoca a varios alumnos a la vez', () async {
      await concederTodo(alumno);
      await concederTodo(otroAlumno);

      await repo.revocar(solicitante: admin, alumnoIds: [alumno, otroAlumno], tipo: TipoConsentimiento.subirImagenes);

      expect((await repo.obtener(alumno)).concedido(TipoConsentimiento.subirImagenes), isFalse);
      expect((await repo.obtener(otroAlumno)).concedido(TipoConsentimiento.subirImagenes), isFalse);
    });

    test('al revocar la red social sale de Mi tiempo libre al momento', () async {
      final profesor = (await usuarios.obtenerUsuarioPorId('profe_1'))!;
      await concederTodo(alumno);
      await usuarios.cambiarAccesoTiempoLibre(solicitante: profesor, usuarioId: alumno, nuevoEstado: EstadoAccesoTiempoLibre.aprobado);
      expect((await usuarios.obtenerUsuarioPorId(alumno))!.puedeUsarTiempoLibre, isTrue);

      await repo.revocar(solicitante: admin, alumnoIds: [alumno], tipo: TipoConsentimiento.redSocial);

      final usuario = (await usuarios.obtenerUsuarioPorId(alumno))!;
      expect(usuario.accesoTiempoLibre, EstadoAccesoTiempoLibre.denegado);
      expect(usuario.puedeUsarTiempoLibre, isFalse);
    });

    test('solo la administración puede revocar', () async {
      final profesor = (await usuarios.obtenerUsuarioPorId('profe_1'))!;

      expect(() => repo.revocar(solicitante: profesor, alumnoIds: [alumno], tipo: TipoConsentimiento.redSocial), throwsA(isA<AccesoDenegadoException>()));
    });

    testWidgets('la página muestra quién tiene el consentimiento de imagen y revoca a los seleccionados', (tester) async {
      await tester.runAsync(() => repo.cambiarPorFamilia(familiar: familiar, alumnoId: alumno, tipo: TipoConsentimiento.subirImagenes, conceder: true));

      await tester.pumpWidget(MaterialApp(home: ConsentimientosPage(solicitante: admin, consentimientos: repo, usuarios: usuarios)));
      await tester.pumpAndSettle();

      expect(find.textContaining('1 de 2 alumnos'), findsOneWidget);

      await tester.tap(find.text('Solo sin consentimiento de imagen'));
      await tester.pumpAndSettle();
      expect(find.text('Usuario Alumno 1'), findsNothing);
      expect(find.text('Usuario Alumno 2'), findsOneWidget);

      await tester.tap(find.text('Solo sin consentimiento de imagen'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Seleccionar a Usuario Alumno 1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Revocar a 1 seleccionado(s)'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Revocar'));
      await tester.pumpAndSettle();

      expect(find.textContaining('0 de 2 alumnos'), findsOneWidget);
    });
  });
}
