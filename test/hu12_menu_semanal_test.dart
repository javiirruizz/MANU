import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:manu/core/app_theme.dart';
import 'package:manu/data/menu_repository.dart';
import 'package:manu/models/menu.dart';
import 'package:manu/views/widgets/gestion_menu_dialog.dart';
import 'package:manu/views/widgets/menu_section.dart';
import 'package:material_ui/material_ui.dart';

class _FakeMenuRepository extends MenuRepository {
  Menu? menuDeHoy;
  List<Menu> menusSemana = [];
  Menu? ultimoGuardado;

  @override
  Stream<Menu?> watchMenuDeHoy(String comedorId) => Stream.value(menuDeHoy);

  @override
  Stream<List<Menu>> watchMenusSemana(String comedorId, DateTime lunes) =>
      Stream.value(menusSemana);

  @override
  Future<List<Menu>> getMenus(
    String comedorId, {
    required DateTime desde,
    required DateTime hasta,
  }) async {
    return menusSemana
        .where((m) => !m.fecha.isBefore(desde) && m.fecha.isBefore(hasta))
        .toList();
  }

  @override
  Future<void> guardarMenuDia(Menu menu) async {
    ultimoGuardado = menu;
    menusSemana = [
      ...menusSemana.where((m) => m.id != menu.id),
      menu,
    ];
  }
}

void main() {
  group('HU 12 - Modelo Menu y MenuRepository', () {
    test('Menu soporta formato estructurado y formato legado de platos', () {
      final fecha = DateTime(2026, 11, 19);
      final menu = Menu(
        id: 'comedor_principal_2026-11-19',
        primerPlato: const PlatoMenu(nombre: 'Lentejas'),
        segundoPlato: const PlatoMenu(nombre: 'Merluza'),
        postre: const PlatoMenu(nombre: 'Yogur'),
        fecha: fecha,
        comedorId: 'comedor_principal',
      );
      final mapa = menu.toMap();
      final restaurado = Menu.fromMap('comedor_principal_2026-11-19', mapa);

      expect(restaurado.primerPlato.nombre, 'Lentejas');
      expect(restaurado.segundoPlato.nombre, 'Merluza');
      expect(restaurado.postre.nombre, 'Yogur');
      expect(restaurado.platos, ['Lentejas', 'Merluza']);

      final legado = Menu.fromMap('legacy_1', {
        'platos': ['Sopa de fideos', 'Pollo'],
        'postre': 'Manzana',
        'fecha': '2026-11-19T00:00:00.000',
      });
      expect(legado.primerPlato.nombre, 'Sopa de fideos');
      expect(legado.segundoPlato.nombre, 'Pollo');
      expect(legado.postre.nombre, 'Manzana');
    });

    test('MenuRepository genera docId y devuelve streams vacíos sin Firebase',
        () async {
      final repo = MenuRepository();
      expect(
        repo.buildDocId('comedor_principal', DateTime(2026, 11, 19)),
        'comedor_principal_2026-11-19',
      );
      expect(await repo.watchMenuDeHoy('comedor_principal').first, isNull);
      expect(
        await repo
            .watchMenusSemana('comedor_principal', DateTime(2026, 11, 16))
            .first,
        isEmpty,
      );
    });
  });

  group('HU 12 - MenuSection y GestionMenuDialog', () {
    testWidgets('MenuSection muestra estado vacío cuando no hay menú publicado',
        (tester) async {
      final repo = _FakeMenuRepository()..menuDeHoy = null;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(tema: TemaColor.azul),
          home: Scaffold(
            body: SizedBox(
              width: 420,
              height: 480,
              child: MenuSection(repository: repo),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('MENÚ'), findsOneWidget);
      expect(find.text('Hoy no hay menú publicado.'), findsOneWidget);
    });

    testWidgets(
      'MenuSection muestra los tres platos de hoy y abre el diálogo semanal',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final hoy = DateTime.now();
        final menu = Menu(
          id: 'comedor_principal_hoy',
          primerPlato: const PlatoMenu(nombre: 'Lentejas'),
          segundoPlato: const PlatoMenu(nombre: 'Merluza'),
          postre: const PlatoMenu(nombre: 'Yogur'),
          fecha: DateTime(hoy.year, hoy.month, hoy.day),
          comedorId: 'comedor_principal',
        );
        final repo = _FakeMenuRepository()
          ..menuDeHoy = menu
          ..menusSemana = [menu];

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: Scaffold(
              body: SizedBox(
                width: 480,
                height: 520,
                child: MenuSection(repository: repo),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('1º PLATO'), findsOneWidget);
        expect(find.text('Lentejas'), findsOneWidget);
        expect(find.text('2º PLATO'), findsOneWidget);
        expect(find.text('Merluza'), findsOneWidget);
        expect(find.text('POSTRE'), findsOneWidget);
        expect(find.text('Yogur'), findsOneWidget);

        await tester.tap(find.text('Semana'));
        await tester.pump();
        expect(find.text('Menú de la semana'), findsOneWidget);
      },
    );

    testWidgets('GestionMenuDialog carga el día y guarda cambios en repositorio',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final hoy = DateTime.now();
      final inicioHoy = DateTime(hoy.year, hoy.month, hoy.day);
      final lunes = inicioHoy.subtract(Duration(days: hoy.weekday - 1));
      final fechaInicial =
          hoy.weekday <= 5 ? inicioHoy : lunes;

      final repo = _FakeMenuRepository()
        ..menusSemana = [
          Menu(
            id: 'comedor_principal_init',
            primerPlato: const PlatoMenu(nombre: 'Sopa'),
            segundoPlato: const PlatoMenu(nombre: 'Pollo'),
            postre: const PlatoMenu(nombre: 'Pera'),
            fecha: fechaInicial,
            comedorId: 'comedor_principal',
          ),
        ];

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(tema: TemaColor.azul),
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => GestionMenuDialog(repository: repo),
                ),
                child: const Text('Editar menú'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Editar menú'));
      await tester.pump();
      await tester.pump();

      expect(find.text('Gestión del Menú Semanal'), findsOneWidget);
      expect(find.text('Sopa'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Primer plato'),
        'Macarrones',
      );
      await tester.tap(find.text('Guardar día'));
      await tester.pump();

      expect(repo.ultimoGuardado, isNotNull);
      expect(repo.ultimoGuardado!.primerPlato.nombre, 'Macarrones');
      expect(repo.ultimoGuardado!.segundoPlato.nombre, 'Pollo');
      expect(repo.ultimoGuardado!.postre.nombre, 'Pera');
    });
  });
}
