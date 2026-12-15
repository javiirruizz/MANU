import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:manu/data/agenda_pdf_service.dart';

void main() {
  final servicio = AgendaPdfService();

  bool esPdfValido(List<int> bytes) =>
      bytes.length > 50 && utf8.decode(bytes.sublist(0, 5)) == '%PDF-';

  group('HU 11 - Exportación de agenda en PDF', () {
    test('genera PDF válido con fecha, reloj, tareas y menú diario', () async {
      final dia = DateTime(2026, 11, 16);
      final bytes = await servicio.generar(
        titulo: 'Agenda de Pablo',
        rellenarFecha: true,
        relojConHora: true,
        dias: [
          DiaPdf(
            fecha: dia,
            tareas: [
              TareaPdf(
                inicio: DateTime(2026, 11, 16, 9, 0),
                fin: DateTime(2026, 11, 16, 10, 0),
                nombre: 'Asamblea de buenos días',
              ),
              TareaPdf(
                inicio: DateTime(2026, 11, 16, 10, 0),
                fin: DateTime(2026, 11, 16, 11, 30),
                nombre: 'Taller de lectura',
              ),
            ],
            menu: const [
              PlatoPdf(etiqueta: '1º plato', nombre: 'Lentejas con arroz'),
              PlatoPdf(etiqueta: '2º plato', nombre: 'Tortilla de patatas'),
              PlatoPdf(etiqueta: 'Postre', nombre: 'Manzana'),
            ],
          ),
        ],
      );

      expect(esPdfValido(bytes), isTrue);
    });

    test(
      'genera plantilla en blanco para rellenar a mano y soporta varias páginas (>4 tareas)',
      () async {
        final dia = DateTime(2026, 11, 17);
        final tareas = List.generate(
          6,
          (i) => TareaPdf(
            inicio: DateTime(2026, 11, 17, 9 + i, 0),
            fin: DateTime(2026, 11, 17, 9 + i, 45),
            nombre: 'Actividad ${i + 1}',
          ),
        );

        final bytes = await servicio.generar(
          titulo: 'Plantilla semanal',
          rellenarFecha: false,
          relojConHora: false,
          dias: [DiaPdf(fecha: dia, tareas: tareas)],
        );

        expect(esPdfValido(bytes), isTrue);
      },
    );

    test('genera el PDF del menú mensual de comedor', () async {
      final bytes = await servicio.generarMenuMensual(
        mes: DateTime(2026, 11, 1),
        platos: {
          DateTime(2026, 11, 2): const [
            PlatoPdf(etiqueta: '1º plato', nombre: 'Sopa de fideos'),
            PlatoPdf(etiqueta: '2º plato', nombre: 'Pollo asado'),
          ],
          DateTime(2026, 11, 3): const [
            PlatoPdf(etiqueta: '1º plato', nombre: 'Crema de calabaza'),
          ],
        },
      );

      expect(esPdfValido(bytes), isTrue);
    });
  });
}
