import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../models/tipo_comida.dart';
import 'pictograma_imagen.dart';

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

  static ({String consulta, IconData icono}) _visual(
    TipoComida t,
  ) => switch (t) {
    TipoComida.normal => (consulta: 'comida', icono: Icons.restaurant),
    TipoComida.vegetariano => (consulta: 'verdura', icono: Icons.eco_rounded),
    TipoComida.sinCerdo => (
      consulta: 'sin cerdo',
      icono: Icons.no_meals_outlined,
    ),
    TipoComida.sinGluten => (
      consulta: 'sin gluten',
      icono: Icons.bakery_dining_outlined,
    ),
    TipoComida.sinLactosa => (
      consulta: 'sin leche',
      icono: Icons.local_drink_outlined,
    ),
    TipoComida.triturado => (consulta: 'puré', icono: Icons.blender_outlined),
  };

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final soloPicto = context.soloPictogramas;
    return Semantics(
      label: soloPicto ? 'Tipo de menú: ${valor.etiqueta}' : 'Tipo de menú',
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
                  child: soloPicto
                      ? Semantics(
                          label: t.etiqueta,
                          child: Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: PictogramaImagen(
                              consulta: _visual(t).consulta,
                              size: 36,
                              iconoReserva: _visual(t).icono,
                              decorativa: true,
                            ),
                          ),
                        )
                      : Padding(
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
