import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:manu/core/app_theme.dart';
import 'package:manu/data/audio_service.dart';
import 'package:manu/data/notificacion_repository.dart';
import 'package:manu/data/usuario_repository.dart';
import 'package:manu/models/estado_acceso_tiempo_libre.dart';
import 'package:manu/models/notificacion.dart';
import 'package:manu/models/tarea_favorita.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/viewmodels/theme_view_model.dart';
import 'package:manu/views/widgets/boton_avisos.dart';
import 'package:manu/views/widgets/foco_aviso.dart';
import 'package:material_ui/material_ui.dart';

/// Avisos en un stream controlado por la prueba.
class _AvisosFalsos extends NotificacionRepository {
  final controlador = StreamController<List<Notificacion>>.broadcast();

  @override
  Stream<List<Notificacion>> watchNotificacionesAlumno(String idAlumno) =>
      controlador.stream;
}

/// Apunta lo que se lee en voz alta en vez de hablar.
class _VozFalsa extends AudioService {
  final leidos = <String>[];

  @override
  Future<void> leerTexto(String texto) async => leidos.add(texto);
}

void main() {
  const alumno = Usuario(
    id: 'alum_1',
    nombreUsuario: 'lola',
    nombre: 'Lola',
    rol: RolUsuario.alumno,
  );

  Notificacion aviso(String id, {List<String> leidaPor = const []}) {
    return Notificacion(
      idNotificacion: id,
      idAlumnos: const ['alum_1'],
      fecha: DateTime(2026, 12, 11),
      titulo: 'Excursión',
      mensaje: 'Mañana vamos al parque',
      leidaPor: leidaPor,
    );
  }

  group('Botón de avisos', () {
    Future<({_AvisosFalsos avisos, _VozFalsa voz})> mostrar(
      WidgetTester tester,
    ) async {
      final avisos = _AvisosFalsos();
      final voz = _VozFalsa();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BotonAvisos(usuario: alumno, servicio: avisos, audio: voz),
          ),
        ),
      );
      return (avisos: avisos, voz: voz);
    }

    Color fondo(WidgetTester tester) {
      return tester
          .widget<Material>(
            find
                .descendant(
                  of: find.byType(BotonAvisos),
                  matching: find.byType(Material),
                )
                .first,
          )
          .color!;
    }

    testWidgets('sin avisos no parpadea ni salta ninguna ventana', (
      tester,
    ) async {
      final f = await mostrar(tester);
      f.avisos.controlador.add([
        aviso('a1', leidaPor: const ['alum_1']),
      ]);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.byIcon(Icons.notifications_none), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      expect(fondo(tester), isNot(colorAvisoPendiente));
      expect(f.voz.leidos, isEmpty);
    });

    testWidgets(
      'al llegar un aviso se oscurece la pantalla y se quita al tocar en cualquier sitio',
      (tester) async {
        final f = await mostrar(tester);
        f.avisos.controlador.add([
          aviso('a1', leidaPor: const ['alum_1']),
        ]);
        await tester.pump();
        await tester.pump();
        expect(find.byType(FocoAviso), findsNothing);

        f.avisos.controlador.add([
          aviso('a1', leidaPor: const ['alum_1']),
          aviso('a2'),
        ]);
        await tester.pump();
        await tester.pump();
        await tester.pump();
        expect(find.byType(FocoAviso), findsOneWidget);
        // El hueco transparente está justo encima de la campana
        final foco = tester.widget<FocoAviso>(find.byType(FocoAviso));
        final campana = tester.getRect(find.byType(BotonAvisos));
        expect(foco.hueco.outerRect.contains(campana.topLeft), isTrue);
        expect(foco.hueco.outerRect.contains(campana.bottomRight), isTrue);

        // Toca lejos de la campana: se quita el fondo y no se abre nada
        await tester.tapAt(const Offset(700, 500));
        await tester.pump();
        expect(find.byType(FocoAviso), findsNothing);
        expect(find.byType(BotonAvisos), findsOneWidget);

        // El mismo aviso no vuelve a oscurecer la pantalla
        f.avisos.controlador.add([aviso('a2')]);
        await tester.pump();
        await tester.pump();
        expect(find.byType(FocoAviso), findsNothing);

        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'con un aviso nuevo parpadea despacio en naranja clarito y lo dice en voz alta',
      (tester) async {
        final f = await mostrar(tester);
        f.avisos.controlador.add([aviso('a1')]);
        await tester.pump();
        await tester.pump();

        expect(find.byIcon(Icons.notifications_active), findsOneWidget);
        expect(find.text('1'), findsNothing);
        expect(find.byType(AlertDialog), findsNothing);
        expect(f.voz.leidos, ['Tienes un aviso nuevo: Excursión']);

        // A mitad del parpadeo ya está casi en naranja; tarda segundos, no es un destello
        final alEmpezar = fondo(tester);
        await tester.pump(BotonAvisos.duracionParpadeo);
        expect(fondo(tester), colorAvisoPendiente);
        expect(alEmpezar, isNot(colorAvisoPendiente));

        // El mismo aviso no se repite en voz alta
        f.avisos.controlador.add([aviso('a1')]);
        await tester.pump();
        await tester.pump();
        expect(f.voz.leidos, hasLength(1));

        await tester.pumpWidget(const SizedBox());
      },
    );
  });

  group('Colores como preferencia', () {
    test('se guardan y se leen con el usuario', () {
      const u = Usuario(
        id: 'a',
        nombreUsuario: 'a',
        nombre: 'A',
        rol: RolUsuario.alumno,
        temaInterfaz: 'oceano',
        altoContraste: true,
      );
      final leido = Usuario.fromMap('a', u.toMap());

      expect(leido.temaInterfaz, 'oceano');
      expect(leido.altoContraste, isTrue);
      expect(Usuario.fromMap('a', {'rol': 'alumno'}).temaInterfaz, '');
    });

    test(
      'al entrar se ponen los colores del usuario y al salir los de siempre',
      () {
        final vm = ThemeViewModel(usuarios: UsuarioRepository());

        vm.usarPreferenciasDe(
          alumno.copyWith(temaInterfaz: 'morado', altoContraste: true),
        );
        expect(vm.temaActual, TemaColor.morado);
        expect(vm.altoContraste, isTrue);

        vm.usarPreferenciasDe(null);
        expect(vm.temaActual, ThemeViewModel.temaPorDefecto);
        expect(vm.altoContraste, isFalse);
      },
    );

    test('al cambiar los colores se guardan en su perfil', () async {
      final repo = UsuarioRepository();
      final vm = ThemeViewModel(usuarios: repo);
      vm.usarPreferenciasDe((await repo.obtenerUsuarioPorId('alum_1'))!);

      vm.cambiarTema(TemaColor.verde);
      vm.toggleAltoContraste(true);
      await Future<void>.delayed(Duration.zero);

      final guardado = (await repo.obtenerUsuarioPorId('alum_1'))!;
      expect(guardado.temaInterfaz, 'verde');
      expect(guardado.altoContraste, isTrue);
    });

    test(
      'editar los datos de un usuario no borra sus favoritas, su acceso ni sus colores',
      () async {
        final repo = UsuarioRepository();
        final admin = (await repo.obtenerUsuarioPorId('admin_1'))!;
        await repo.guardarTareasFavoritas('alum_1', const [
          TareaFavorita(nombre: 'Asamblea'),
        ]);
        await repo.guardarPreferenciaTema(
          'alum_1',
          tema: 'calido',
          altoContraste: false,
        );
        await repo.cambiarAccesoTiempoLibre(
          solicitante: admin,
          usuarioId: 'alum_1',
          nuevoEstado: EstadoAccesoTiempoLibre.aprobado,
        );
        final antes = (await repo.obtenerUsuarioPorId('alum_1'))!;

        final despues = await repo.modificarUsuario(
          solicitante: admin,
          usuarioId: 'alum_1',
          nombre: 'Lola Nueva',
          nombreUsuario: antes.nombreUsuario,
        );

        expect(despues.nombre, 'Lola Nueva');
        expect(despues.tareasFavoritas.single.nombre, 'Asamblea');
        expect(despues.temaInterfaz, 'calido');
        expect(despues.accesoTiempoLibre, EstadoAccesoTiempoLibre.aprobado);
      },
    );
  });
}
