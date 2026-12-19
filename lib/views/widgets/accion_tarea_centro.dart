import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/tamanos.dart';
import '../../models/tarea.dart';
import '../../models/tarea_predefinida.dart';
import '../../viewmodels/auth_view_model.dart';
import '../alumno/escanear_qr_page.dart';
import '../alumno/pasar_lista_page.dart';

/// Botón grande que sale al entrar en algunas tareas del centro:
/// "Pasar lista" en la tarea de pasar lista y "Escanear QR" en la guía de
/// la visita. En el resto de tareas no sale nada.
class AccionTareaCentro extends StatelessWidget {
  const AccionTareaCentro({super.key, required this.tarea});

  final Tarea tarea;

  /// Si [tarea] tiene un botón propio.
  static bool tieneAccion(Tarea tarea) =>
      TareaPredefinida.es(TareaPredefinida.pasarLista, tarea.nombre) ||
      TareaPredefinida.es(TareaPredefinida.guiaVisita, tarea.nombre);

  @override
  Widget build(BuildContext context) {
    final yo = context.watch<AuthViewModel>().usuario;
    if (yo == null) return const SizedBox.shrink();

    final esLista = TareaPredefinida.es(
      TareaPredefinida.pasarLista,
      tarea.nombre,
    );
    final esVisita = TareaPredefinida.es(
      TareaPredefinida.guiaVisita,
      tarea.nombre,
    );
    if (!esLista && !esVisita) return const SizedBox.shrink();

    return FilledButton.icon(
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              esLista ? PasarListaPage(yo: yo) : const EscanearQrPage(),
        ),
      ),
      icon: Icon(
        esLista ? Icons.fact_check_outlined : Icons.qr_code_scanner,
        size: context.medida(32),
      ),
      label: Text(
        esLista ? 'Pasar lista' : 'Escanear QR',
        style: TextStyle(
          fontSize: context.letra(Letra.destacado),
          fontWeight: FontWeight.w800,
        ),
      ),
      style: FilledButton.styleFrom(
        minimumSize: Size.fromHeight(context.medida(72)),
      ),
    );
  }
}
