import 'package:flutter_test/flutter_test.dart';
import 'package:manu/core/app_theme.dart';
import 'package:manu/models/ajustes_letra.dart';
import 'package:manu/models/ajustes_motricidad.dart';
import 'package:manu/views/widgets/preferencias_dialog.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('HU 24.1 - Paletas de tema, alto contraste y contraste WCAG', () {
    test('hay 7 temas pastel y todos generan ThemeData con AppPalette', () {
      expect(TemaColor.values.length, 7);

      for (final tema in TemaColor.values) {
        final palette = AppPalette.paraTema(tema);
        final built = AppTheme.build(tema: tema);
        expect(built.extension<AppPalette>(), equals(palette));
        expect(
          AppTheme.contraste(palette.textDark, palette.surface),
          greaterThanOrEqualTo(4.5),
          reason: 'El texto principal debe cumplir AA en tema $tema',
        );
      }

      // Arcoíris y paletas multicolores rotan sus acentos
      final arcoiris = AppPalette.paraTema(TemaColor.arcoiris);
      expect(arcoiris.acentos.length, greaterThan(1));
      expect(arcoiris.acento(0), arcoiris.acentos[0]);
      expect(
        arcoiris.acento(arcoiris.acentos.length),
        arcoiris.acentos[0],
      );
    });

    test('altoContraste aplica bordes negros y supera WCAG AAA en texto', () {
      final theme = AppTheme.build(
        tema: TemaColor.verde,
        altoContraste: true,
      );
      final palette = theme.extension<AppPalette>()!;

      expect(palette, equals(AppPalette.altoContraste));
      expect(palette.borderColor, Colors.black);
      expect(palette.borderWidth, greaterThanOrEqualTo(2.0));
      expect(
        AppTheme.contraste(palette.textDark, palette.surface),
        greaterThanOrEqualTo(7.0),
      );
    });

    test('colorLegible oscurece colores claros hasta cumplir contraste 4.5:1',
        () {
      const claro = Color(0xFF90CAF9);
      final legible = AppTheme.colorLegible(claro, [Colors.white]);
      expect(AppTheme.contraste(legible, Colors.white), greaterThanOrEqualTo(4.5));
    });
  });

  group('HU 24.1 - PreferenciasDialog de colores y alto contraste', () {
    testWidgets(
      'cambia tema y alto contraste, y muestra aviso si falla al guardar',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        TemaColor? ultimoTema;
        bool? ultimoContraste;
        var responderOk = true;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => mostrarPreferencias(
                    context,
                    titulo: 'Mis preferencias',
                    letra: const AjustesLetra(),
                    botones: const AjustesMotricidad(),
                    tema: TemaColor.azul,
                    altoContraste: false,
                    onLetra: (_) async => true,
                    onBotones: (_) async => true,
                    onColores: (tema, contraste) async {
                      ultimoTema = tema;
                      ultimoContraste = contraste;
                      return responderOk;
                    },
                  ),
                  child: const Text('Preferencias'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Preferencias'));
        await tester.pumpAndSettle();

        expect(find.text('Alto contraste'), findsOneWidget);
        expect(find.text(TemaColor.verde.nombre), findsOneWidget);

        await tester.ensureVisible(find.text(TemaColor.verde.nombre));
        await tester.tap(find.text(TemaColor.verde.nombre));
        await tester.pumpAndSettle();
        expect(ultimoTema, TemaColor.verde);
        expect(ultimoContraste, isFalse);

        // Activar alto contraste
        await tester.ensureVisible(find.text('Alto contraste'));
        await tester.tap(find.text('Alto contraste'));
        await tester.pumpAndSettle();
        expect(ultimoContraste, isTrue);

        // Error al guardar muestra SnackBar y revierte estado
        responderOk = false;
        await tester.ensureVisible(find.text(TemaColor.morado.nombre));
        await tester.tap(find.text(TemaColor.morado.nombre));
        await tester.pumpAndSettle();
        expect(
          find.text('No se ha podido guardar el cambio.'),
          findsOneWidget,
        );
      },
    );
  });
}
