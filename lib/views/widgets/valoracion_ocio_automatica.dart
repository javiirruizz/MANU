import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../viewmodels/agenda_view_model.dart';
import 'valoracion_dialog.dart';

/// HU 40: cuando termina el tiempo de una actividad de ocio, salta sola la
/// pantalla para decir cómo se ha sentido el alumno (los mismos pictogramas
/// de emociones y la misma ventana de la HU 22). Lo que elige se guarda en la
/// propia actividad.
///
/// Va por encima de toda la agenda (vista diaria y semanal) y necesita un
/// [AgendaViewModel] por encima en el árbol. Si hay varias actividades por
/// valorar, las va preguntando de una en una.
class ValoracionOcioAutomatica extends StatefulWidget {
  const ValoracionOcioAutomatica({super.key, required this.child});

  final Widget child;

  @override
  State<ValoracionOcioAutomatica> createState() =>
      _ValoracionOcioAutomaticaState();
}

class _ValoracionOcioAutomaticaState extends State<ValoracionOcioAutomatica> {
  bool _preguntando = false;

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AgendaViewModel>();
    final enPrimerPlano = ModalRoute.of(context)?.isCurrent ?? true;
    final tarea = enPrimerPlano ? vm.tareaOcioPorValorar : null;
    if (tarea != null && !_preguntando) {
      _preguntando = true;
      vm.marcarValoracionOcioMostrada(tarea);
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await mostrarValoracionTarea(context, vm: vm, tarea: tarea);
        if (!mounted) return;
        // Por si queda otra actividad por valorar
        setState(() => _preguntando = false);
      });
    }
    return widget.child;
  }
}
