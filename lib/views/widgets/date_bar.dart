import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/app_theme.dart'; // Importante
import '../../core/tamanos.dart';
import '../../viewmodels/agenda_view_model.dart';
import 'pictograma_imagen.dart';
import 'selector_franja.dart';

/// La fecha de hoy en un solo recuadro con su pictograma.
class DateBar extends StatelessWidget {
  const DateBar({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AgendaViewModel>();
    final picto = context.medida(60);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: context.palette.surface, // Cambio dinámico
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Un único recuadro con la fecha de hoy
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: _Bloque(
                picto: PictogramaImagen(
                  consulta: 'calendario',
                  size: picto,
                  iconoReserva: Icons.calendar_month,
                ),
                titulo:
                    '${vm.weekdayName} ${vm.dayNumber} de ${vm.monthName.toLowerCase()}',
              ),
            ),
          ),
          if (vm.tiempoLibreHabilitado) ...[
            const SizedBox(width: 16),
            SelectorFranja(vm: vm),
          ],
        ],
      ),
    );
  }
}

class _Bloque extends StatelessWidget {
  const _Bloque({required this.picto, required this.titulo});

  final Widget picto;
  final String titulo;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 20, 8),
      decoration: BoxDecoration(
        // En los temas de varios colores lleva el primer color pastel
        color: p.acentos.isEmpty ? p.chip : p.acento(0),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          picto,
          const SizedBox(width: 14),
          Text(
            titulo,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: context.letra(Letra.destacado),
              color: p.textDark,
            ),
          ),
        ],
      ),
    );
  }
}
