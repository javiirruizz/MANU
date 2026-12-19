import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../models/plan_b.dart';
import '../../models/tarea.dart';
import '../../viewmodels/agenda_view_model.dart';
import 'pictograma_imagen.dart';

/// Diálogo accesible y tranquilizador de propuesta de Plan B para el alumno (HU 27).
Future<void> mostrarPropuestaPlanBDialog(
  BuildContext context, {
  required AgendaViewModel vm,
  required Tarea tarea,
  required PropuestaPlanB propuesta,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'Cambio de actividad',
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 350),
    pageBuilder: (ctx, _, _) =>
        _PropuestaPlanBDialog(vm: vm, tarea: tarea, propuesta: propuesta),
    transitionBuilder: (ctx, anim, _, child) {
      final curva = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curva,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1.0).animate(curva),
          child: child,
        ),
      );
    },
  );
}

class _PropuestaPlanBDialog extends StatefulWidget {
  const _PropuestaPlanBDialog({
    required this.vm,
    required this.tarea,
    required this.propuesta,
  });

  final AgendaViewModel vm;
  final Tarea tarea;
  final PropuestaPlanB propuesta;

  @override
  State<_PropuestaPlanBDialog> createState() => _PropuestaPlanBDialogState();
}

class _PropuestaPlanBDialogState extends State<_PropuestaPlanBDialog> {
  bool _aceptando = false;

  Future<void> _aceptar() async {
    if (_aceptando) return;
    setState(() => _aceptando = true);
    final ok = await widget.vm.aceptarPlanB(widget.tarea.id);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
    } else {
      setState(() => _aceptando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final alt = widget.propuesta.planB;

    return Center(
      child: Material(
        color: Colors.transparent,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: Container(
            margin: const EdgeInsets.all(20),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: p.primary, width: 3),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Cabecera tranquilizadora
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: p.cardTint,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      const PictogramaImagen(
                        consulta: 'calma',
                        size: 56,
                        iconoReserva: Icons.favorite_rounded,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '¡Todo está bien! Cambio de plan',
                              style: TextStyle(
                                fontSize: context.letra(Letra.titulo),
                                fontWeight: FontWeight.w800,
                                color: p.primary,
                              ),
                            ),
                            Text(
                              'Horario: ${widget.tarea.tramoHorario}',
                              style: TextStyle(
                                fontSize: context.letra(Letra.detalle),
                                fontWeight: FontWeight.w700,
                                color: p.textSoft,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Botón grande para volver a escuchar la explicación
                      Semantics(
                        container: true,
                        button: true,
                        label: 'Escuchar explicación del cambio',
                        child: Material(
                          color: p.green,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => widget.vm.escucharExplicacionPlanB(
                              widget.tarea,
                            ),
                            child: const SizedBox(
                              width: 64,
                              height: 64,
                              child: Icon(
                                Icons.volume_up_rounded,
                                color: Colors.white,
                                size: 36,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Comparativa visual: Motivo del cambio -> Nueva actividad
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Bloque 1: Qué ha pasado (motivo + pictograma)
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: p.background,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: p.divider, width: 1.5),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: p.badge,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '¿POR QUÉ CAMBIAMOS?',
                                  style: TextStyle(
                                    fontSize: context.letra(Letra.detalle),
                                    fontWeight: FontWeight.w800,
                                    color: p.primary,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              PictogramaImagen(
                                consulta: widget.propuesta.pictogramaMotivo,
                                size: 84,
                                iconoReserva: Icons.info_outline_rounded,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                widget.propuesta.motivo,
                                textAlign: TextAlign.center,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: context.letra(Letra.normal),
                                  fontWeight: FontWeight.w700,
                                  color: p.textDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Icon(
                          Icons.arrow_forward_rounded,
                          size: 42,
                          color: p.primary,
                        ),
                      ),

                      // Bloque 2: Qué vamos a hacer ahora (Plan B + pictograma)
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: p.greenSoft,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: p.green, width: 2.5),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: p.green,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  'NUEVA ACTIVIDAD (PLAN B)',
                                  style: TextStyle(
                                    fontSize: context.letra(Letra.detalle),
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              PictogramaImagen(
                                id: alt.pictogramaId,
                                consulta:
                                    alt.pictogramaConsulta ?? alt.tituloVisible,
                                size: 84,
                                iconoReserva: Icons.auto_awesome_rounded,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                alt.tituloVisible,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: context.letra(Letra.destacado),
                                  fontWeight: FontWeight.w800,
                                  color: p.textDark,
                                ),
                              ),
                              if (alt.descripcion.trim().isNotEmpty &&
                                  alt.descripcion.trim() !=
                                      alt.tituloVisible) ...[
                                const SizedBox(height: 4),
                                Text(
                                  alt.descripcion.trim(),
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: context.letra(Letra.detalle),
                                    color: p.textSoft,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Botón de aceptación
                FilledButton.icon(
                  onPressed: _aceptando ? null : _aceptar,
                  icon: const Icon(Icons.check_circle_rounded, size: 34),
                  label: Text(
                    _aceptando
                        ? 'CARGANDO NUEVA ACTIVIDAD...'
                        : '¡VALE! EMPEZAR NUEVA ACTIVIDAD',
                    style: TextStyle(
                      fontSize: context.letra(Letra.normal),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: p.primary,
                    minimumSize: const Size.fromHeight(68),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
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
