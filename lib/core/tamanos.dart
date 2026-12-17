import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/ajustes_motricidad.dart';

/// Tamaños de letra uniformes de la agenda del alumno.
///
/// Solo hay cuatro niveles, pensados para una tablet de 1280x800. En pantallas
/// más pequeñas se encoge para caber; en las grandes se queda en su tamaño
/// normal: solo crece si el alumno elige letra o botones grandes.
class Letra {
  Letra._();

  static const double detalle = 22; // textos secundarios (hora, descripción)
  static const double normal = 26; // botones, etiquetas, platos del menú
  static const double destacado = 32; // nombres de tareas, títulos de sección
  static const double titulo = 38; // títulos principales

  /// Factor de escala según el tamaño de pantalla (1.0 en 1280x800).
  static double escala(BuildContext context) {
    final s = MediaQuery.sizeOf(context);
    return math.min(s.width / 1280, s.height / 800).clamp(0.8, 1.0);
  }
}

extension LetraContext on BuildContext {
  /// Tamaño [base] (uno de los de [Letra]) ajustado a la pantalla.
  double letra(double base) => base * Letra.escala(this);

  /// Medida de diseño (iconos, pictogramas, botones) ajustada a la pantalla
  /// y al tamaño de botones que necesita el alumno.
  double medida(double base) =>
      base * Letra.escala(this) * AjustesMotricidadScope.of(this).tamano.factor;

  /// Si está activo el modo visual «Solo pictogramas» para ocultar textos en
  /// la agenda del alumno.
  bool get soloPictogramas => SoloPictogramasScope.of(this);
}

/// Hace llegar los ajustes de movimiento del alumno a toda la app.
class AjustesMotricidadScope extends InheritedWidget {
  const AjustesMotricidadScope({
    super.key,
    required this.ajustes,
    required super.child,
  });

  final AjustesMotricidad ajustes;

  static AjustesMotricidad of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<AjustesMotricidadScope>()
          ?.ajustes ??
      const AjustesMotricidad();

  @override
  bool updateShouldNotify(AjustesMotricidadScope oldWidget) =>
      ajustes != oldWidget.ajustes;
}

/// Hace llegar el modo visual «Solo pictogramas» a toda la app.
class SoloPictogramasScope extends InheritedWidget {
  const SoloPictogramasScope({
    super.key,
    required this.activo,
    required super.child,
  });

  final bool activo;

  static bool of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<SoloPictogramasScope>()
          ?.activo ??
      false;

  @override
  bool updateShouldNotify(SoloPictogramasScope oldWidget) =>
      activo != oldWidget.activo;
}
