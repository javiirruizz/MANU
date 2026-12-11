import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../models/tipo_comida.dart';

/// Desplegable con el menú que come el alumno en el comedor.
///
/// Está siempre en el mismo sitio, al lado de Presente/Ausente, para que la
/// fila no cambie de forma; si el alumno está ausente se queda apagado.
class SelectorTipoComida extends StatelessWidget {
  const SelectorTipoComida({
    super.key,
    required this.valor,
    required this.activo,
    required this.onCambiar,
    this.tamanoLetra = 18,
  });

  final TipoComida valor;
  final bool activo;
  final ValueChanged<TipoComida> onCambiar;
  final double tamanoLetra;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      label: 'Tipo de menú',
      child: Container(
        height: 60,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: activo ? p.surface : p.background,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: activo ? p.primary : p.divider, width: 2),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<TipoComida>(
            value: valor,
            borderRadius: BorderRadius.circular(16),
            icon: Icon(
              Icons.restaurant,
              color: activo ? p.primary : p.textSoft,
            ),
            style: TextStyle(
              fontSize: tamanoLetra,
              fontWeight: FontWeight.w800,
              color: p.textDark,
            ),
            items: [
              for (final t in TipoComida.values)
                DropdownMenuItem(
                  value: t,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text(t.etiqueta),
                  ),
                ),
            ],
            onChanged: activo
                ? (t) {
                    if (t != null) onCambiar(t);
                  }
                : null,
          ),
        ),
      ),
    );
  }
}
