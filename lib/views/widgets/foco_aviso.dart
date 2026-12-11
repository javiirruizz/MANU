import 'package:material_ui/material_ui.dart';

/// Al llegar un aviso: la pantalla se oscurece un poco y un círculo señala la
/// campana para que el alumno se fije en ella. Se quita al tocar en cualquier
/// sitio; si toca dentro del círculo, además abre los avisos.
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

  /// Margen del círculo alrededor de la campana.
  static const margen = 18.0;

  double get radio => objetivo.longestSide / 2 + margen;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Tienes un aviso nuevo. Toca la campana para verlo.',
      liveRegion: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (detalles) {
          final dentro =
              (detalles.globalPosition - objetivo.center).distance <= radio;
          onCerrar();
          if (dentro) {
            onAbrir();
          }
        },
        child: CustomPaint(
          size: Size.infinite,
          painter: _PintorFoco(centro: objetivo.center, radio: radio),
        ),
      ),
    );
  }
}

/// Fondo translúcido con un agujero redondo donde se ve la campana.
class _PintorFoco extends CustomPainter {
  _PintorFoco({required this.centro, required this.radio});

  final Offset centro;
  final double radio;

  @override
  void paint(Canvas canvas, Size size) {
    final circulo = Rect.fromCircle(center: centro, radius: radio);
    final fondo = Path.combine(
      PathOperation.difference,
      Path()..addRect(Offset.zero & size),
      Path()..addOval(circulo),
    );
    canvas.drawPath(
      fondo,
      Paint()..color = Colors.black.withValues(alpha: 0.55),
    );
  }

  @override
  bool shouldRepaint(_PintorFoco antes) =>
      antes.centro != centro || antes.radio != radio;
}
