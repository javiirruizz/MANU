import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Al llegar un aviso: la pantalla se oscurece y la campana se queda a la
/// vista, en un hueco transparente con su misma forma, para que el alumno se
/// fije en ella. Se quita al tocar en cualquier sitio o pulsar Escape; si toca
/// o activa la campana, además abre los avisos.
class FocoAviso extends StatelessWidget {
  const FocoAviso({
    super.key,
    required this.objetivo,
    required this.onCerrar,
    required this.onAbrir,
  });

  /// Dónde está la campana, en coordenadas de la pantalla.
  final Rect objetivo;
  final VoidCallback onCerrar;
  final VoidCallback onAbrir;

  /// Espacio transparente alrededor de la campana.
  static const margen = 6.0;

  /// Las mismas esquinas que el botón de la campana.
  static const radioEsquinas = 14.0 + margen;

  RRect get hueco => RRect.fromRectAndRadius(
    objetivo.inflate(margen),
    const Radius.circular(radioEsquinas),
  );

  @override
  Widget build(BuildContext context) {
    return FocusScope(
      autofocus: true,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): onCerrar,
        },
        child: Stack(
          children: [
            Semantics(
              label: 'Tienes un aviso nuevo. Toca la campana para verlo.',
              liveRegion: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (detalles) {
                  final enLaCampana = hueco.contains(detalles.globalPosition);
                  onCerrar();
                  if (enLaCampana) {
                    onAbrir();
                  }
                },
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _PintorFoco(hueco: hueco),
                ),
              ),
            ),
            Positioned.fromRect(
              rect: hueco.outerRect,
              child: Semantics(
                button: true,
                label: 'Abrir avisos nuevos',
                child: Material(
                  type: MaterialType.transparency,
                  borderRadius: BorderRadius.circular(radioEsquinas),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    autofocus: true,
                    borderRadius: BorderRadius.circular(radioEsquinas),
                    onTap: () {
                      onCerrar();
                      onAbrir();
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fondo oscuro translúcido con un hueco transparente donde está la campana.
class _PintorFoco extends CustomPainter {
  _PintorFoco({required this.hueco});

  final RRect hueco;

  @override
  void paint(Canvas canvas, Size size) {
    // Rectángulo de toda la pantalla con el hueco recortado (par-impar):
    // funciona igual en web, a diferencia de Path.combine
    final fondo = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(hueco);
    canvas.drawPath(
      fondo,
      Paint()..color = Colors.black.withValues(alpha: 0.55),
    );
  }

  @override
  bool shouldRepaint(_PintorFoco antes) => antes.hueco != hueco;
}
