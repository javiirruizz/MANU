import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../models/resultado_favorita.dart';
import '../../models/tarea.dart';
import '../../viewmodels/agenda_view_model.dart';

/// HU 21.1: corazón al lado de la hora de la tarea abierta. Vacío si no es
/// favorita y lleno si lo es; al pulsarlo se pone o se quita.
class BotonFavorita extends StatelessWidget {
  const BotonFavorita({super.key, required this.tarea, required this.vm});

  final Tarea tarea;
  final AgendaViewModel vm;

  Future<void> _pulsar(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final p = context.palette;
    final letra = context.letra(Letra.detalle);
    final resultado = await vm.alternarFavorita(tarea);

    if (resultado == ResultadoFavorita.limiteAlcanzado) {
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: p.orange,
          duration: const Duration(seconds: 5),
          content: Row(
            children: [
              Icon(Icons.favorite, color: Colors.white, size: letra * 1.6),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  AgendaViewModel.textoLimiteFavoritas,
                  style: TextStyle(
                    fontSize: letra,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final favorita = vm.esFavorita(tarea);
    final etiqueta = favorita ? 'Quitar de favoritas' : 'Añadir a favoritas';

    // El tooltip ya le da nombre al botón para el lector de pantalla
    return IconButton(
      tooltip: etiqueta,
      onPressed: () => _pulsar(context),
      iconSize: context.medida(40),
      color: context.palette.primary,
      icon: Icon(favorita ? Icons.favorite : Icons.favorite_border),
    );
  }
}
