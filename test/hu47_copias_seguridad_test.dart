import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:manu/data/codificador_copia.dart';
import 'package:manu/data/copia_seguridad_repository.dart';
import 'package:manu/data/usuario_repository.dart';
import 'package:manu/models/politica_copias.dart';
import 'package:manu/models/registro_copia.dart';
import 'package:manu/models/tipo_copia.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/views/admin/copias_seguridad_page.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const admin = Usuario(
    id: 'admin_1',
    nombreUsuario: 'admin',
    nombre: 'Admin',
    rol: RolUsuario.administrador,
  );
  const profesor = Usuario(
    id: 'profe_1',
    nombreUsuario: 'profe',
    nombre: 'Profe',
    rol: RolUsuario.profesor,
  );
  final inicio = DateTime(2026, 12, 10, 9);

  final datos = <String, Map<String, Map<String, dynamic>>>{
    'usuarios': {
      'alum_1': {'nombre': 'Lola', 'rol': 'alumno'},
      'fam_1': {'nombre': 'Familia de Lola', 'rol': 'familiar'},
    },
    'tareas': {
      'asamblea': {
        'nombre': 'Asamblea',
        'fecha': Timestamp.fromDate(DateTime.utc(2026, 12, 10)),
      },
    },
  };

  /// Repositorio en memoria con un reloj que se puede adelantar.
  ({CopiaSeguridadRepository repo, void Function(Duration) avanzar}) crear() {
    var ahora = inicio;
    final repo = CopiaSeguridadRepository(
      datosLocales: datos,
      reloj: () => ahora,
    );
    return (repo: repo, avanzar: (d) => ahora = ahora.add(d));
  }

  group('HU 47 - Política de copias', () {
    test('la automática toca cada 15 días y solo si está activada', () {
      expect(
        PoliticaCopias.tocaCopiaAutomatica(
          activada: true,
          ultimaCorrecta: null,
          ahora: inicio,
        ),
        isTrue,
      );
      expect(
        PoliticaCopias.tocaCopiaAutomatica(
          activada: true,
          ultimaCorrecta: inicio,
          ahora: inicio.add(const Duration(days: 14)),
        ),
        isFalse,
      );
      expect(
        PoliticaCopias.tocaCopiaAutomatica(
          activada: true,
          ultimaCorrecta: inicio,
          ahora: inicio.add(const Duration(days: 15)),
        ),
        isTrue,
      );
      expect(
        PoliticaCopias.tocaCopiaAutomatica(
          activada: false,
          ultimaCorrecta: null,
          ahora: inicio,
        ),
        isFalse,
      );
    });

    test('las copias caducan al cumplir un año', () {
      expect(
        PoliticaCopias.estaCaducada(
          inicio,
          inicio.add(const Duration(days: 364)),
        ),
        isFalse,
      );
      expect(
        PoliticaCopias.estaCaducada(
          inicio,
          inicio.add(const Duration(days: 366)),
        ),
        isTrue,
      );
    });
  });

  group('HU 47 - Contenido de la copia', () {
    test(
      'las fechas de Firestore se guardan marcadas y se cuentan los documentos',
      () {
        final json = CodificadorCopia.aJson(datos, inicio);
        final leido = jsonDecode(json) as Map<String, dynamic>;
        final fecha =
            leido['colecciones']['tareas']['asamblea']['fecha']
                as Map<String, dynamic>;

        expect(fecha['__tipo'], 'timestamp');
        expect(
          DateTime.parse(fecha['valor'] as String),
          DateTime.utc(2026, 12, 10),
        );
        expect(CodificadorCopia.contarDocumentos(json), 3);
      },
    );

    test('al trocear y volver a unir la huella es la misma', () {
      final largo = 'a' * (CodificadorCopia.tamanoParte * 2 + 10);
      final partes = CodificadorCopia.trocear(largo);

      expect(partes.length, 3);
      expect(
        CodificadorCopia.huella(partes.join()),
        CodificadorCopia.huella(largo),
      );
      expect(
        CodificadorCopia.huella('${largo}b'),
        isNot(CodificadorCopia.huella(largo)),
      );
    });
  });

  group('HU 47 - Copias de seguridad', () {
    test('la copia manual se comprueba y queda en el registro', () async {
      final c = crear();

      final registro = await c.repo.hacerCopia(
        solicitante: admin,
        tipo: TipoCopia.manual,
      );

      expect(registro.correcta, isTrue);
      expect(registro.documentos, 3);
      expect(registro.checksum, isNotEmpty);
      expect((await c.repo.streamRegistros().first).single.id, registro.id);

      final contenido = await c.repo.leerContenido(
        solicitante: admin,
        registro: registro,
      );
      expect(CodificadorCopia.huella(contenido), registro.checksum);
      expect(CodificadorCopia.contarDocumentos(contenido), 3);
    });

    test('si la copia no coincide con su huella no se entrega', () async {
      final c = crear();
      final buena = await c.repo.hacerCopia(
        solicitante: admin,
        tipo: TipoCopia.manual,
      );
      final danada = RegistroCopia(
        id: buena.id,
        fecha: buena.fecha,
        tipo: buena.tipo,
        correcta: true,
        checksum: 'otra-huella',
      );

      expect(
        () => c.repo.leerContenido(solicitante: admin, registro: danada),
        throwsStateError,
      );
    });

    test(
      'la copia automática se hace al entrar y no se repite hasta pasados 15 días',
      () async {
        final c = crear();

        expect(
          (await c.repo.comprobarCopiaAutomatica(admin))?.tipo,
          TipoCopia.automatica,
        );

        c.avanzar(const Duration(days: 10));
        expect(await c.repo.comprobarCopiaAutomatica(admin), isNull);

        c.avanzar(const Duration(days: 5));
        expect(
          (await c.repo.comprobarCopiaAutomatica(admin))?.correcta,
          isTrue,
        );
        expect((await c.repo.streamRegistros().first).length, 2);
      },
    );

    test('con la automática desactivada no se hace sola', () async {
      final c = crear();
      await c.repo.activarAutomatica(solicitante: admin, activar: false);

      expect(await c.repo.comprobarCopiaAutomatica(admin), isNull);
      expect(await c.repo.streamRegistros().first, isEmpty);
    });

    test('las copias de más de un año se borran', () async {
      final c = crear();
      await c.repo.hacerCopia(solicitante: admin, tipo: TipoCopia.manual);
      c.avanzar(const Duration(days: 200));
      await c.repo.hacerCopia(solicitante: admin, tipo: TipoCopia.manual);

      c.avanzar(const Duration(days: 170));
      expect(await c.repo.purgarCaducadas(admin), 1);
      expect((await c.repo.streamRegistros().first).length, 1);
    });

    test('solo la administración puede hacer copias', () {
      final c = crear();

      expect(
        () => c.repo.hacerCopia(solicitante: profesor, tipo: TipoCopia.manual),
        throwsA(isA<AccesoDenegadoException>()),
      );
    });

    test('al entrar un profesor no se hace la copia automática', () async {
      final c = crear();

      expect(await c.repo.comprobarCopiaAutomatica(profesor), isNull);
    });

    testWidgets('desde la página se hace la copia y se descarga el archivo', (
      tester,
    ) async {
      final c = crear();
      final descargas = <String, String>{};

      await tester.pumpWidget(
        MaterialApp(
          home: CopiasSeguridadPage(
            solicitante: admin,
            repositorio: c.repo,
            guardarArchivo: (nombre, contenido) async {
              descargas[nombre] = contenido;
              return true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Todavía no hay ninguna copia.'), findsOneWidget);

      await tester.runAsync(() async {
        await tester.tap(find.text('Hacer copia ahora'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
      expect(find.textContaining('Manual ·'), findsOneWidget);
      expect(find.textContaining('3 documentos ·'), findsOneWidget);

      await tester.ensureVisible(find.byTooltip('Descargar'));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.byTooltip('Descargar'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
      expect(descargas.keys.single, startsWith('copia_manu_2026-12-10'));
      expect(CodificadorCopia.contarDocumentos(descargas.values.single), 3);
    });
  });
  group('HU 47 - Restaurar copias', () {
    test('al leer la copia las fechas vuelven a ser de Firestore', () {
      final contenido = CodificadorCopia.desdeJson(
        CodificadorCopia.aJson(datos, inicio),
      );

      expect(contenido.documentos, 3);
      expect(
        contenido.colecciones['tareas']!['asamblea']!['fecha'],
        Timestamp.fromDate(DateTime.utc(2026, 12, 10)),
      );
      expect(contenido.colecciones['usuarios']!['alum_1']!['nombre'], 'Lola');
    });

    test('un archivo que no es una copia no se restaura', () {
      expect(
        () => CodificadorCopia.desdeJson('no es json'),
        throwsFormatException,
      );
      expect(
        () => CodificadorCopia.desdeJson('{"hola": 1}'),
        throwsFormatException,
      );
    });

    test(
      'desde archivo vuelven los datos y antes se guarda lo que había',
      () async {
        final archivo = CodificadorCopia.aJson(datos, inicio);
        final otro = CopiaSeguridadRepository(
          datosLocales: {
            'usuarios': {
              'alum_1': {
                'nombre': 'Nombre cambiado por error',
                'rol': 'alumno',
              },
            },
          },
          reloj: () => inicio,
        );

        expect(await otro.restaurar(solicitante: admin, contenido: archivo), 3);

        final registros = await otro.streamRegistros().first;
        expect(registros.single.tipo, TipoCopia.previaRestauracion);
        final manual = await otro.hacerCopia(
          solicitante: admin,
          tipo: TipoCopia.manual,
        );
        final ahora = CodificadorCopia.desdeJson(
          await otro.leerContenido(solicitante: admin, registro: manual),
        );
        expect(ahora.colecciones['usuarios']!['alum_1']!['nombre'], 'Lola');
        expect(ahora.colecciones['tareas']!.keys, ['asamblea']);
      },
    );

    test('se restaura la última copia buena', () async {
      final c = crear();
      await c.repo.hacerCopia(solicitante: admin, tipo: TipoCopia.manual);

      expect(await c.repo.restaurarUltima(admin), 3);
    });

    test('sin ninguna copia no hay nada que restaurar', () {
      final c = crear();

      expect(() => c.repo.restaurarUltima(admin), throwsStateError);
    });

    test('los chats de copias antiguas no se restauran', () async {
      final c = crear();
      final antigua = CodificadorCopia.aJson({
        ...datos,
        'conversaciones/mensajes': {
          'conversaciones/c1/mensajes/m1': {'texto': 'hola'},
        },
      }, inicio);

      expect(await c.repo.restaurar(solicitante: admin, contenido: antigua), 3);
    });

    test('solo la administración puede restaurar', () {
      final c = crear();

      expect(
        () => c.repo.restaurar(
          solicitante: profesor,
          contenido: CodificadorCopia.aJson(datos, inicio),
        ),
        throwsA(isA<AccesoDenegadoException>()),
      );
    });

    testWidgets('desde la página se restaura un archivo tras confirmar', (
      tester,
    ) async {
      final c = crear();
      final archivo = CodificadorCopia.aJson(datos, inicio);

      await tester.pumpWidget(
        MaterialApp(
          home: CopiasSeguridadPage(
            solicitante: admin,
            repositorio: c.repo,
            elegirArchivo: () async => archivo,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.runAsync(() async {
        await tester.tap(find.text('Restaurar desde archivo'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
      expect(find.text('¿Restaurar desde el archivo?'), findsOneWidget);

      await tester.runAsync(() async {
        await tester.tap(find.text('Sí, restaurar'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
      expect(find.text('Datos restaurados: 3 documentos.'), findsOneWidget);
      expect(find.textContaining('Antes de restaurar ·'), findsOneWidget);
    });
  });
}
