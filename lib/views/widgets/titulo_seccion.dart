import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';

/// Título pequeño en gris y mayúsculas encima de un grupo, como en los
/// ajustes del móvil. Es el mismo en los paneles y en los formularios.
class TituloSeccion extends StatelessWidget {
  const TituloSeccion(this.texto, {super.key, this.margen});

  final String texto;

  /// Por defecto, un poco de aire encima y debajo.
  final EdgeInsetsGeometry? margen;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margen ?? const EdgeInsets.fromLTRB(4, 16, 4, 8),
      child: Semantics(
        header: true,
        child: Text(
          texto.toUpperCase(),
          style: TextStyle(
            fontSize: context.letra(Letra.detalle) * 0.8,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
            color: context.palette.textSoft,
          ),
        ),
      ),
    );
  }
}
