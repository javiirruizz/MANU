import 'dart:math' as math;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import 'routine_section.dart' show FlechaPagina, PuntosPagina;

/// Un elemento de una [ListaPaginada] con la altura que se calcula que ocupa.
/// Si en realidad ocupa más, se encoge lo justo para caber (nunca se sale).
class ElementoPagina {
  const ElementoPagina({required this.alto, required this.child})
    : ocupaPagina = false;

  /// Un elemento que ocupa él solo una página entera.
  const ElementoPagina.pagina({required this.child})
    : alto = 0,
      ocupaPagina = true;

  final double alto;
  final bool ocupaPagina;
  final Widget child;
}

/// Reparte los elementos en páginas de [disponible] de alto. Un elemento que
/// ocupa página entera va siempre solo; uno más alto que la página va en la
/// suya.
@visibleForTesting
List<List<ElementoPagina>> repartirEnPaginas(
  List<ElementoPagina> elementos,
  double disponible,
) {
  final paginas = <List<ElementoPagina>>[];
  var actual = <ElementoPagina>[];
  var usado = 0.0;
  for (final e in elementos) {
    if (e.ocupaPagina) {
      if (actual.isNotEmpty) paginas.add(actual);
      paginas.add([e]);
      actual = [];
      usado = 0;
      continue;
    }
    if (actual.isNotEmpty && usado + e.alto > disponible) {
      paginas.add(actual);
      actual = [];
      usado = 0;
    }
    actual.add(e);
    usado += e.alto;
  }
  if (actual.isNotEmpty) paginas.add(actual);
  return paginas;
}

/// Lista sin scroll: reparte los elementos en páginas y se pasa de una a otra
/// con las flechas de abajo (o deslizando), como en la agenda.
class ListaPaginada extends StatefulWidget {
  const ListaPaginada({
    super.key,
    required this.elementos,
    this.padding = const EdgeInsets.all(16),
    this.etiquetaAnterior = 'Anteriores',
    this.etiquetaSiguiente = 'Siguientes',
  });

  final List<ElementoPagina> elementos;
  final EdgeInsets padding;
  final String etiquetaAnterior;
  final String etiquetaSiguiente;

  @override
  State<ListaPaginada> createState() => _ListaPaginadaState();
}

class _ListaPaginadaState extends State<ListaPaginada> {
  int _pagina = 0;

  void _irA(int pagina) => setState(() => _pagina = pagina);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return LayoutBuilder(
      builder: (context, c) {
        final altoNavegacion = context.medida(60);
        final disponible = math.max(
          0.0,
          c.maxHeight - widget.padding.vertical - altoNavegacion - 10,
        );
        final ancho = math.max(0.0, c.maxWidth - widget.padding.horizontal);
        final paginas = repartirEnPaginas(widget.elementos, disponible);
        final total = math.max(1, paginas.length);
        final pagina = _pagina.clamp(0, total - 1);
        final visibles = paginas.isEmpty
            ? const <ElementoPagina>[]
            : paginas[pagina];

        Widget ajustado(ElementoPagina e) {
          final contenido = FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.topLeft,
            child: SizedBox(width: ancho, child: e.child),
          );
          return e.ocupaPagina
              ? SizedBox(height: disponible, child: contenido)
              : SizedBox(height: e.alto, child: contenido);
        }

        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragEnd: (d) {
            final v = d.primaryVelocity ?? 0;
            if (v < -200 && pagina < total - 1) _irA(pagina + 1);
            if (v > 200 && pagina > 0) _irA(pagina - 1);
          },
          child: Column(
            children: [
              Expanded(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    widget.padding.left,
                    widget.padding.top,
                    widget.padding.right,
                    0,
                  ),
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [for (final e in visibles) ajustado(e)],
                    ),
                  ),
                ),
              ),
              if (total > 1)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    widget.padding.left,
                    10,
                    widget.padding.right,
                    widget.padding.bottom,
                  ),
                  child: SizedBox(
                    height: altoNavegacion,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FlechaPagina(
                          icono: Icons.chevron_left,
                          etiqueta: widget.etiquetaAnterior,
                          onTap: pagina > 0 ? () => _irA(pagina - 1) : null,
                        ),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                PuntosPagina(
                                  total: total,
                                  actual: pagina,
                                  onTap: _irA,
                                ),
                                const SizedBox(width: 16),
                                Text(
                                  '${pagina + 1} de $total',
                                  style: TextStyle(
                                    fontSize: context.letra(Letra.detalle),
                                    fontWeight: FontWeight.w700,
                                    color: p.textSoft,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        FlechaPagina(
                          icono: Icons.chevron_right,
                          etiqueta: widget.etiquetaSiguiente,
                          onTap: pagina < total - 1
                              ? () => _irA(pagina + 1)
                              : null,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
