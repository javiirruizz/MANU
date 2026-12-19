import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/tamanos.dart';

import '../../core/app_theme.dart';
import '../../data/menu_repository.dart';
import '../../models/usuario.dart';
import '../../viewmodels/auth_view_model.dart';
import '../../viewmodels/gestor_tareas_view_model.dart';
import 'gestor_tareas_page.dart';

/// Entrada a "Planificar tareas": comprueba que el usuario puede gestionar
/// tareas, carga los datos y muestra [GestorTareasPage].
class PlanificarTareasPage extends StatefulWidget {
  const PlanificarTareasPage({
    super.key,
    required this.viewModel,
    required this.profesorId,
  });

  final GestorTareasViewModel viewModel;
  final String profesorId;

  @override
  State<PlanificarTareasPage> createState() => _PlanificarTareasPageState();
}

class _PlanificarTareasPageState extends State<PlanificarTareasPage> {
  bool _tieneAcceso(Usuario? user) {
    if (user == null) return false;
    if (user.tieneAgenda || user.rol == RolUsuario.familiar) {
      return false;
    }
    return user.tienePermiso(PermisoUsuario.gestionarTareas);
  }

  final _menuRepo = MenuRepository();

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthViewModel>().usuario;
    if (_tieneAcceso(user)) {
      // Cargar alumnos y tareas al iniciar la pantalla
      widget.viewModel.cargarDatos();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final user = context.watch<AuthViewModel>().usuario;

    if (!_tieneAcceso(user)) {
      return Scaffold(
        backgroundColor: p.background,
        appBar: AppBar(title: Text('Planificar tareas', style: null)),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Container(
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.lock_outline, size: 64, color: p.orange),
                      const SizedBox(height: 16),
                      Text(
                        'Acceso denegado',
                        style: TextStyle(
                          fontSize: context.letra(Letra.destacado),
                          fontWeight: FontWeight.w800,
                          color: p.textDark,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'La planificación de tareas es exclusiva para el profesorado.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: context.letra(Letra.detalle),
                          color: p.textSoft,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    // ListenableBuilder redibuja la pantalla cada vez que el ViewModel ejecuta notifyListeners()
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        if (widget.viewModel.cargando &&
            widget.viewModel.tareas.isEmpty &&
            !widget.viewModel.subiendoMultimedia) {
          return Scaffold(
            backgroundColor: p.background,
            body: Center(child: CircularProgressIndicator(color: p.primary)),
          );
        }

        return GestorTareasPage(
          profesorId: widget.profesorId,
          alumnos: widget.viewModel.alumnos,
          tareas: widget.viewModel.tareas,
          fechaSeleccionada: widget.viewModel.fechaSeleccionada,
          subiendoMultimedia: widget.viewModel.subiendoMultimedia,
          onSubirVideo: () => widget.viewModel.subirVideo(),
          onSubirAudio: () => widget.viewModel.subirAudio(),
          onGuardarTarea: (nuevaTarea, tipo, recurrencia) =>
              widget.viewModel.crearTarea(
                nuevaTarea: nuevaTarea,
                tipo: tipo,
                frecuencia: recurrencia?.frecuencia,
                diasSemana: recurrencia?.dias ?? const {},
              ),
          onActualizarTarea: widget.viewModel.actualizarTarea,
          onEliminarTarea: widget.viewModel.eliminarTarea,
          onCerrarTarea: widget.viewModel.cerrarTarea,
          onReabrirTarea: widget.viewModel.reabrirTarea,
          onActivarPlanB: widget.viewModel.activarPlanB,
          onDesactivarPlanB: widget.viewModel.desactivarPlanB,
          onFechaCambiada: (nuevaFecha) async {
            await widget.viewModel.cambiarFecha(nuevaFecha);
          },
          onObtenerTareasSemana: widget.viewModel.obtenerTareasSemana,
          onAvisarMenuFamilias: (mes) =>
              widget.viewModel.avisarMenuFamilias(mes, widget.profesorId),
          onObtenerMenusSemana: (comedorId, lunes) => _menuRepo.getMenus(
            comedorId,
            desde: lunes,
            hasta: DateTime(lunes.year, lunes.month, lunes.day + 7),
          ),
        );
      },
    );
  }
}
