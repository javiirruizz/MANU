import 'package:flutter_test/flutter_test.dart';
import 'package:manu/core/app_theme.dart';
import 'package:manu/data/consentimiento_repository.dart';
import 'package:manu/data/usuario_repository.dart';
import 'package:manu/models/consentimientos_alumno.dart';
import 'package:manu/models/estado_acceso_tiempo_libre.dart';
import 'package:manu/models/tipo_consentimiento.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/views/familiar/privacidad_familiar_page.dart';
import 'package:material_ui/material_ui.dart';

class _FakeUsuarioRepository extends UsuarioRepository {
  _FakeUsuarioRepository(this.alumnosLista);
  final List<Usuario> alumnosLista;
  final List<String> bloqueadosTiempoLibre = [];

  @override
  Future<List<Usuario>> getAlumnos({bool soloActivos = true}) async {
    if (!soloActivos) return List.of(alumnosLista);
    return alumnosLista
        .where((u) => u.estado == EstadoCuenta.activa)
        .toList();
  }

  @override
  Future<void> bloquearTiempoLibrePorConsentimiento(
    String usuarioId,
    String porId,
  ) async {
    bloqueadosTiempoLibre.add('$usuarioId:$porId');
  }
}

void main() {
  const familiar = Usuario(
    id: 'fam_1',
    nombreUsuario: 'ana.fam',
    nombre: 'Ana Familiar',
    rol: RolUsuario.familiar,
    alumnoIds: ['alum_1'],
  );

  const otroFamiliar = Usuario(
    id: 'fam_2',
    nombreUsuario: 'pepe.fam',
    nombre: 'Pepe Ajeno',
    rol: RolUsuario.familiar,
    alumnoIds: ['alum_99'],
  );

  const alumnoConOcio = Usuario(
    id: 'alum_1',
    nombreUsuario: 'leo.1',
    nombre: 'Leo Alumno',
    rol: RolUsuario.alumno,
    accesoTiempoLibre: EstadoAccesoTiempoLibre.aprobado,
  );

  const alumnoSinOcio = Usuario(
    id: 'alum_2',
    nombreUsuario: 'sara.2',
    nombre: 'Sara Alumna',
    rol: RolUsuario.alumno,
    accesoTiempoLibre: EstadoAccesoTiempoLibre.sinSolicitar,
  );

  const exalumno = Usuario(
    id: 'ex_1',
    nombreUsuario: 'ex.1',
    nombre: 'Mario Exalumno',
    rol: RolUsuario.exalumno,
    accesoTiempoLibre: EstadoAccesoTiempoLibre.aprobado,
  );

  group('HU 44 - Consentimientos RGPD y repositorio de privacidad', () {
    test('ConsentimientosAlumno serializa e interpreta permisos por defecto',
        () {
      const vacio = ConsentimientosAlumno(alumnoId: 'alum_1');
      expect(vacio.concedido(TipoConsentimiento.redSocial), isFalse);

      final conImagen = vacio.cambiar(
        TipoConsentimiento.subirImagenes,
        true,
        porId: 'fam_1',
        fecha: DateTime(2026, 11, 20),
      );
      expect(conImagen.concedido(TipoConsentimiento.subirImagenes), isTrue);

      final restaurado = ConsentimientosAlumno.fromMap(
        'alum_1',
        conImagen.toMap(),
      );
      expect(
        restaurado.concedido(TipoConsentimiento.subirImagenes),
        isTrue,
      );
      expect(restaurado.concedido(TipoConsentimiento.etiquetado), isFalse);
    });

    test(
      'controla permisos por familia, exención de exalumno, bloqueo de tiempo libre e historial',
      () async {
        final fakeUsuarios = _FakeUsuarioRepository([alumnoConOcio, alumnoSinOcio]);
        final repo = ConsentimientoRepository(usuarios: fakeUsuarios);
        addTearDown(repo.dispose);

        // Por defecto todo denegado para alumnos; exalumnos están exentos
        expect(
          await repo.puedeSerEtiquetado(alumnoConOcio),
          isFalse,
        );
        expect(
          await repo.puedeRecibirInvitaciones(alumnoConOcio),
          isFalse,
        );
        expect(await repo.puedeSubirImagenes(exalumno), isTrue);
        expect(await repo.puedeRecibirInvitaciones(exalumno), isTrue);

        // Un familiar no vinculado no puede cambiar consentimientos
        await expectLater(
          repo.cambiarPorFamilia(
            familiar: otroFamiliar,
            alumnoId: 'alum_1',
            tipo: TipoConsentimiento.redSocial,
            conceder: true,
          ),
          throwsA(isA<AccesoDenegadoException>()),
        );

        // El familiar vinculado concede red social y etiquetado
        await repo.cambiarPorFamilia(
          familiar: familiar,
          alumnoId: 'alum_1',
          tipo: TipoConsentimiento.redSocial,
          conceder: true,
        );
        await repo.cambiarPorFamilia(
          familiar: familiar,
          alumnoId: 'alum_1',
          tipo: TipoConsentimiento.etiquetado,
          conceder: true,
        );

        expect(await repo.puedeSerEtiquetado(alumnoConOcio), isTrue);
        expect(await repo.puedeRecibirInvitaciones(alumnoConOcio), isTrue);
        // Si alumnoSinOcio no tiene acceso aprobado, tampoco recibe invitaciones aunque tuviera permiso
        await repo.cambiarPorFamilia(
          familiar: const Usuario(
            id: 'fam_2_ok',
            nombreUsuario: 'f2',
            nombre: 'Fam 2',
            rol: RolUsuario.familiar,
            alumnoIds: ['alum_2'],
          ),
          alumnoId: 'alum_2',
          tipo: TipoConsentimiento.redSocial,
          conceder: true,
        );
        expect(await repo.puedeRecibirInvitaciones(alumnoSinOcio), isFalse);

        final filtrados = await repo.filtrarConPermiso(
          [alumnoConOcio, alumnoSinOcio, exalumno],
          TipoConsentimiento.redSocial,
        );
        expect(filtrados.map((u) => u.id).toList(), ['alum_1', 'ex_1']);

        // verificarPermiso lanza excepción cuando falta el consentimiento
        await expectLater(
          repo.verificarPermiso(
            alumno: alumnoConOcio,
            tipo: TipoConsentimiento.subirImagenes,
          ),
          throwsA(isA<AccesoDenegadoException>()),
        );

        // Revocar redSocial bloquea Mi tiempo libre y deja traza en historial
        await repo.cambiarPorFamilia(
          familiar: familiar,
          alumnoId: 'alum_1',
          tipo: TipoConsentimiento.redSocial,
          conceder: false,
        );
        expect(fakeUsuarios.bloqueadosTiempoLibre, ['alum_1:fam_1']);
        expect(await repo.puedeRecibirInvitaciones(alumnoConOcio), isFalse);

        final historial = await repo.streamHistorial().first;
        expect(historial.length, greaterThanOrEqualTo(3));
        expect(historial.first.tipo, TipoConsentimiento.redSocial);
        expect(historial.first.concedido, isFalse);
      },
    );
  });

  group('HU 44 - Widget PrivacidadFamiliarPage', () {
    testWidgets(
      'muestra los 4 consentimientos LOPDGDD y permite al familiar activarlos',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final fakeUsuarios = _FakeUsuarioRepository([alumnoConOcio]);
        final repo = ConsentimientoRepository(usuarios: fakeUsuarios);
        addTearDown(repo.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: PrivacidadFamiliarPage(
              familiar: familiar,
              consentimientos: repo,
              usuarios: fakeUsuarios,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Protección de datos y privacidad (LOPDGDD / RGPD)'),
          findsOneWidget,
        );
        for (final tipo in TipoConsentimiento.values) {
          expect(find.text(tipo.nombre), findsOneWidget);
        }

        await tester.tap(find.text(TipoConsentimiento.redSocial.nombre));
        await tester.pumpAndSettle();

        final estado = await repo.obtener('alum_1');
        expect(estado.concedido(TipoConsentimiento.redSocial), isTrue);
      },
    );
  });
}
