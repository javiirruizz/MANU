import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../models/franja_dia.dart';
import '../../viewmodels/agenda_view_model.dart';
import 'pictograma_imagen.dart';

/// HU 45: botones Mañana / Tarde de la agenda. La tarde es el espacio de
/// "Mi tiempo libre"; solo sale a quien el profesorado le ha dado acceso.
class SelectorFranja extends StatelessWidget {
  const SelectorFranja({super.key, required this.vm});

  final AgendaViewModel vm;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: context.palette.tabTrack,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final franja in FranjaDia.values) _boton(context, franja),
        ],
      ),
    );
  }

  Widget _boton(BuildContext context, FranjaDia franja) {
    final p = context.palette;
    final soloPicto = context.soloPictogramas;
    final elegida = vm.franja == franja;
    final colorTexto = elegida ? Colors.white : p.textDark;

    return Semantics(
      container: true,
      onTap: () => vm.setFranja(franja),
      button: true,
      selected: elegida,
      label: franja == FranjaDia.tarde
          ? 'Tarde, mi tiempo libre'
          : franja.nombre,
      excludeSemantics: true,
      child: Material(
        color: elegida ? p.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => vm.setFranja(franja),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: soloPicto ? 12 : 18,
              vertical: 6,
            ),
            child: Row(
              children: [
                PictogramaImagen(
                  consulta: franja.pictograma,
                  size: context.medida(soloPicto ? 48 : 44),
                  iconoReserva: franja == FranjaDia.manana
                      ? Icons.wb_sunny_outlined
                      : Icons.nights_stay_outlined,
                ),
                if (!soloPicto) ...[
                  const SizedBox(width: 10),
                  Text(
                    franja.nombre,
                    style: TextStyle(
                      fontSize: context.letra(Letra.destacado),
                      fontWeight: FontWeight.w800,
                      color: colorTexto,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
