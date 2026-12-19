import 'package:material_ui/material_ui.dart';
import '../../core/tamanos.dart';

import '../../core/app_theme.dart';
import '../../models/tarea.dart';
import '../../models/usuario.dart';
import '../../models/valoracion_plan_b.dart';
import 'pictograma_imagen.dart';

/// HU 28: ficha para valorar cómo funcionó el Plan B que se aplicó a un
/// alumno. La rellenan su tutor o su familia; cada uno ve también lo que
/// han puesto los demás.
Future<void> mostrarValoracionPlanB(
  BuildContext context, {
  required Tarea tarea,
  required String alumnoId,
  required String alumnoNombre,
  required Usuario yo,
  required Future<bool> Function(ValoracionPlanB) onGuardar,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _ValoracionPlanBDialog(
      tarea: tarea,
      alumnoId: alumnoId,
      alumnoNombre: alumnoNombre,
      yo: yo,
      onGuardar: onGuardar,
    ),
  );
}

class _ValoracionPlanBDialog extends StatefulWidget {
  const _ValoracionPlanBDialog({
    required this.tarea,
    required this.alumnoId,
    required this.alumnoNombre,
    required this.yo,
    required this.onGuardar,
  });

  final Tarea tarea;
  final String alumnoId;
  final String alumnoNombre;
  final Usuario yo;
  final Future<bool> Function(ValoracionPlanB) onGuardar;

  @override
  State<_ValoracionPlanBDialog> createState() => _ValoracionPlanBDialogState();
}

class _ValoracionPlanBDialogState extends State<_ValoracionPlanBDialog> {
  late final ValoracionPlanB? _mia = widget.tarea.valoracionPlanBDe(
    widget.yo.id,
    widget.alumnoId,
  );
  late int _puntuacion = _mia?.puntuacion ?? 0;
  late final _observacionesCtrl = TextEditingController(
    text: _mia?.observaciones ?? '',
  );
  bool _guardando = false;

  @override
  void dispose() {
    _observacionesCtrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final propuesta = widget.tarea.propuestaPlanBPara(widget.alumnoId);
    setState(() => _guardando = true);
    final ok = await widget.onGuardar(
      ValoracionPlanB(
        puntuacion: _puntuacion,
        observaciones: _observacionesCtrl.text.trim(),
        autorId: widget.yo.id,
        autorNombre: widget.yo.nombre,
        autorRol: widget.yo.rol.name,
        planBNombre: propuesta?.planB.tituloVisible ?? '',
        fecha: DateTime.now(),
      ),
    );
    if (!mounted) return;
    setState(() => _guardando = false);
    final messenger = ScaffoldMessenger.of(context);
    if (ok) Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Valoración guardada.'
              : 'No se ha podido guardar la valoración.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final propuesta = widget.tarea.propuestaPlanBPara(widget.alumnoId);
    final otras = widget.tarea
        .valoracionesPlanBDe(widget.alumnoId)
        .where((v) => v.autorId != widget.yo.id)
        .toList();

    return AlertDialog(
      title: Text('Plan B de ${widget.alumnoNombre}'),
      content: SizedBox(
        width: 640,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Qué se cambió y por qué
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: p.orangeSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    PictogramaImagen(
                      id: propuesta?.planB.pictogramaId,
                      consulta:
                          propuesta?.planB.pictogramaConsulta ??
                          propuesta?.planB.tituloVisible,
                      size: 64,
                      iconoReserva: Icons.alt_route_rounded,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'En lugar de «${widget.tarea.nombre}» hizo '
                            '«${propuesta?.planB.tituloVisible ?? ''}»',
                            style: TextStyle(
                              fontSize: context.letra(Letra.detalle),
                              fontWeight: FontWeight.w800,
                              color: p.textDark,
                            ),
                          ),
                          if (propuesta != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Motivo: ${propuesta.motivo}',
                              style: TextStyle(
                                fontSize: context.letra(Letra.detalle),
                                color: p.textSoft,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (otras.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  'Lo que han valorado otros',
                  style: TextStyle(
                    fontSize: context.letra(Letra.detalle),
                    fontWeight: FontWeight.w800,
                    color: p.textDark,
                  ),
                ),
                for (final v in otras) _FichaLeida(v: v),
              ],
              const SizedBox(height: 18),
              Text(
                '¿Ha funcionado el Plan B?',
                style: TextStyle(
                  fontSize: context.letra(Letra.detalle),
                  fontWeight: FontWeight.w800,
                  color: p.textDark,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  for (var i = 1; i <= 5; i++)
                    IconButton(
                      tooltip: ValoracionPlanB.etiquetas[i],
                      iconSize: 42,
                      onPressed: () => setState(() => _puntuacion = i),
                      icon: Icon(
                        i <= _puntuacion
                            ? Icons.star_rounded
                            : Icons.star_border_rounded,
                        color: p.amber,
                      ),
                    ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      ValoracionPlanB.etiquetas[_puntuacion] ?? '',
                      style: TextStyle(
                        fontSize: context.letra(Letra.detalle),
                        fontWeight: FontWeight.w700,
                        color: p.textSoft,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _observacionesCtrl,
                maxLines: 3,
                style: TextStyle(fontSize: context.letra(Letra.detalle)),
                decoration: InputDecoration(
                  labelText: '¿Cómo se adaptó al cambio? (opcional)',
                  hintText:
                      'Ej. Al principio le costó, pero con el pictograma lo entendió',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            'Cancelar',
            style: TextStyle(fontSize: context.letra(Letra.detalle)),
          ),
        ),
        FilledButton.icon(
          onPressed: _puntuacion == 0 || _guardando ? null : _guardar,
          icon: const Icon(Icons.save_outlined),
          label: Text(
            _mia == null ? 'Guardar valoración' : 'Actualizar valoración',
            style: TextStyle(fontSize: context.letra(Letra.detalle)),
          ),
        ),
      ],
    );
  }
}

/// Valoración de otra persona, solo para leer.
class _FichaLeida extends StatelessWidget {
  const _FichaLeida({required this.v});

  final ValoracionPlanB v;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                v.esDeFamilia ? Icons.family_restroom : Icons.school_outlined,
                size: 20,
                color: p.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${v.autorNombre} · ${v.esDeFamilia ? 'Familia' : 'Colegio'}',
                  style: TextStyle(
                    fontSize: context.letra(Letra.detalle),
                    fontWeight: FontWeight.w800,
                    color: p.textDark,
                  ),
                ),
              ),
              for (var i = 1; i <= 5; i++)
                Icon(
                  i <= v.puntuacion
                      ? Icons.star_rounded
                      : Icons.star_border_rounded,
                  size: 18,
                  color: p.amber,
                ),
            ],
          ),
          if (v.observaciones.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(v.observaciones, style: TextStyle(color: p.textSoft)),
          ],
        ],
      ),
    );
  }
}
