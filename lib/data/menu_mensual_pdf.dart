import 'package:flutter/foundation.dart';

import '../models/menu.dart';
import 'agenda_pdf_service.dart';
import 'arasaac_service.dart';
import 'menu_repository.dart';
import 'recursos_propios.dart';

/// Prepara el PDF con el menú del comedor de un mes entero. Lo usan el
/// profesor (para imprimirlo) y las familias (para verlo o guardarlo).
class MenuMensualPdf {
  MenuMensualPdf({MenuRepository? repository})
    : _repo = repository ?? MenuRepository();

  final MenuRepository _repo;

  /// Lunes de la semana de [f].
  static DateTime lunesDe(DateTime f) =>
      DateTime(f.year, f.month, f.day).subtract(Duration(days: f.weekday - 1));

  /// PDF del menú del comedor [comedorId] en el mes [mes].
  Future<Uint8List> generar({
    required DateTime mes,
    required String comedorId,
  }) async {
    final platos = <DateTime, List<PlatoPdf>>{};
    try {
      final menus = await _repo.getMenus(
        comedorId,
        desde: DateTime(mes.year, mes.month),
        hasta: DateTime(mes.year, mes.month + 1),
      );
      for (final m in menus) {
        platos[DateTime(m.fecha.year, m.fecha.month, m.fecha.day)] = platosPdf(
          m,
        );
      }
    } catch (e) {
      debugPrint('Menú de $mes no cargado: $e');
    }
    // Platos sin pictograma: se buscan por su nombre, como en la pantalla,
    // para que lo entiendan también los que aún no leen
    final encontrados = await pictosPorNombre([
      for (final lista in platos.values) ...lista,
    ]);
    platos.updateAll(
      (_, lista) => [for (final p in lista) conPicto(p, encontrados)],
    );
    return AgendaPdfService().generarMenuMensual(mes: mes, platos: platos);
  }

  static const _meses = [
    'enero',
    'febrero',
    'marzo',
    'abril',
    'mayo',
    'junio',
    'julio',
    'agosto',
    'septiembre',
    'octubre',
    'noviembre',
    'diciembre',
  ];

  /// El mes en palabras, como "enero de 2027".
  static String nombreMes(DateTime mes) =>
      '${_meses[mes.month - 1]} de ${mes.year}';

  /// Nombre del archivo del PDF del menú de [mes].
  static String nombreArchivo(DateTime mes) => 'menu_${mes.year}-${mes.month}';

  static String? urlPlato(PlatoMenu p) {
    final url = p.pictogramaUrl;
    if (url != null && url.startsWith('http')) return url;
    final id = p.pictogramaId;
    // Los pictogramas subidos por el centro ("custom_...") no están en ARASAAC
    if (id == null || id.isEmpty || id.startsWith('custom_')) return null;
    return 'https://static.arasaac.org/pictograms/$id/${id}_300.png';
  }

  static List<PlatoPdf> platosPdf(Menu? m) {
    if (m == null) return const [];
    return [
      PlatoPdf(
        etiqueta: '1º plato',
        nombre: m.primerPlato.nombre,
        pictogramaUrl: urlPlato(m.primerPlato),
      ),
      PlatoPdf(
        etiqueta: '2º plato',
        nombre: m.segundoPlato.nombre,
        pictogramaUrl: urlPlato(m.segundoPlato),
      ),
      PlatoPdf(
        etiqueta: 'Postre',
        nombre: m.postre.nombre,
        pictogramaUrl: urlPlato(m.postre),
      ),
    ];
  }

  /// Los menús se guardan solo con el nombre de cada plato y la pantalla busca
  /// el pictograma al mostrarlo (primero los propios del colegio y, si no hay,
  /// ARASAAC). Aquí se hace lo mismo para que también salgan en el PDF.
  static Future<Map<String, String>> pictosPorNombre(
    Iterable<PlatoPdf> platos,
  ) async {
    final nombres = {
      for (final p in platos)
        if ((p.pictogramaUrl ?? '').isEmpty && p.nombre.trim().isNotEmpty)
          p.nombre.trim(),
    };
    final encontrados = <String, String>{};
    await Future.wait(
      nombres.map((n) async {
        try {
          final recursos = RecursosPropios.instance;
          final propio = recursos.disponible
              ? await recursos.buscarUrl(n)
              : null;
          if (propio != null) {
            encontrados[n] = propio;
            return;
          }
          final id = await ArasaacService.instance.buscarId(n);
          if (id != null) encontrados[n] = ArasaacService.urlImagen(id);
        } catch (e) {
          debugPrint('Pictograma de "$n" no encontrado: $e');
        }
      }),
    );
    return encontrados;
  }

  static PlatoPdf conPicto(PlatoPdf p, Map<String, String> encontrados) {
    final url = encontrados[p.nombre.trim()];
    if ((p.pictogramaUrl ?? '').isNotEmpty || url == null) return p;
    return PlatoPdf(etiqueta: p.etiqueta, nombre: p.nombre, pictogramaUrl: url);
  }
}
