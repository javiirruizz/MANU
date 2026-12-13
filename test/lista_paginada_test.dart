import 'package:flutter_test/flutter_test.dart';
import 'package:manu/views/widgets/lista_paginada.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  ElementoPagina fila(String t, {double alto = 100}) => ElementoPagina(
    alto: alto,
    child: SizedBox(height: alto, child: Text(t)),
  );

  group('Reparto en páginas', () {
    test('los elementos que caben van juntos', () {
      final paginas = repartirEnPaginas([fila('a'), fila('b'), fila('c')], 350);
      expect(paginas, hasLength(1));
    });

    test('lo que no cabe pasa a la página siguiente', () {
      final paginas = repartirEnPaginas([
        for (var i = 0; i < 5; i++) fila('$i'),
      ], 250);
      expect(paginas.map((p) => p.length), [2, 2, 1]);
    });

    test('un elemento de página entera va solo', () {
      final paginas = repartirEnPaginas([
        fila('a'),
        const ElementoPagina.pagina(child: Text('plan')),
        fila('b'),
      ], 500);
      expect(paginas.map((p) => p.length), [1, 1, 1]);
    });
  });

  group('Lista paginada', () {
    Future<void> montar(WidgetTester tester, int n) async {
      tester.view.physicalSize = const Size(900, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListaPaginada(
              elementos: [for (var i = 0; i < n; i++) fila('Amigo $i')],
            ),
          ),
        ),
      );
    }

    testWidgets('si los amigos no caben, se pasa de página con las flechas', (
      tester,
    ) async {
      await montar(tester, 12);

      expect(find.text('Amigo 0'), findsOneWidget);
      expect(find.text('Amigo 11'), findsNothing);
      expect(find.byType(Scrollable), findsNothing);

      // Hasta la última página
      for (var i = 0; i < 10; i++) {
        final siguiente = find.bySemanticsLabel('Siguientes');
        if (siguiente.evaluate().isEmpty) break;
        await tester.tap(siguiente);
        await tester.pump();
      }
      expect(find.text('Amigo 11'), findsOneWidget);
      expect(find.text('Amigo 0'), findsNothing);

      await tester.tap(find.bySemanticsLabel('Anteriores'));
      await tester.pump();
      expect(find.text('Amigo 11'), findsNothing);
    });

    testWidgets('si caben todos, no salen flechas', (tester) async {
      await montar(tester, 2);

      expect(find.text('Amigo 1'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right), findsNothing);
    });
  });
}
