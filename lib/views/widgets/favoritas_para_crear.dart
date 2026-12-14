import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../models/tarea_favorita.dart';
import 'pictograma_imagen.dart';

/// HU 21.1: las favoritas del alumno en "Nueva tarea". Al tocar una, la
/// tarea se rellena sola y solo hay que elegir la hora.
class FavoritasParaCrear extends StatelessWidget {
  const FavoritasParaCrear({
    super.key,
    required this.favoritas,
    required this.elegida,
    required this.onElegir,
  });

  final List<TareaFavorita> favoritas;
  final TareaFavorita? elegida;
  final ValueChanged<TareaFavorita>? onElegir;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.favorite, color: p.primary, size: context.medida(28)),
            const SizedBox(width: 8),
            Text(
              'Mis favoritas',
              style: TextStyle(
                fontSize: context.letra(Letra.normal),
                fontWeight: FontWeight.w800,
                color: p.textDark,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (var i = 0; i < favoritas.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(child: _boton(context, favoritas[i])),
            ],
          ],
        ),
      ],
    );
  }

  Widget _boton(BuildContext context, TareaFavorita favorita) {
    final p = context.palette;
    final seleccionada = elegida?.clave == favorita.clave;
    final alPulsar = onElegir;

    return Semantics(
      container: true,
      onTap: alPulsar == null ? null : () => alPulsar(favorita),
      button: true,
      selected: seleccionada,
      label: 'Favorita: ${favorita.nombre}',
      child: Material(
        color: seleccionada ? p.selectedBg : p.cardTint,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: seleccionada ? p.primary : Colors.transparent,
            width: 3,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: alPulsar == null ? null : () => alPulsar(favorita),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              children: [
                PictogramaImagen(
                  id: favorita.pictogramaId,
                  consulta: favorita.nombre,
                  size: context.medida(56),
                  iconoReserva: Icons.event_note_outlined,
                ),
                const SizedBox(height: 6),
                Text(
                  favorita.nombre,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: context.letra(Letra.detalle),
                    fontWeight: FontWeight.w700,
                    color: p.textDark,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
