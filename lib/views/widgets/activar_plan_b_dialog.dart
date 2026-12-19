import 'package:material_ui/material_ui.dart';
import '../../core/tamanos.dart';

import '../../core/app_theme.dart';
import '../../models/plan_b.dart';
import 'pictograma_imagen.dart';

/// Motivo elegido al activar un Plan B: el texto que verá el alumno y la
/// palabra con la que se busca su pictograma.
typedef MotivoPlanB = ({String motivo, String pictograma});

/// HU 25: el profesor elige por qué activa el Plan B. Devuelve null si cancela.
Future<MotivoPlanB?> pedirMotivoPlanB(BuildContext context, PlanB plan) {
  return showDialog<MotivoPlanB>(
    context: context,
    builder: (_) => _ActivarPlanBDialog(plan: plan),
  );
}

class _ActivarPlanBDialog extends StatefulWidget {
  const _ActivarPlanBDialog({required this.plan});

  final PlanB plan;

  @override
  State<_ActivarPlanBDialog> createState() => _ActivarPlanBDialogState();
}

class _ActivarPlanBDialogState extends State<_ActivarPlanBDialog> {
  static const _rapidos = <MotivoPlanB>[
    (motivo: 'Está lloviendo', pictograma: 'lluvia'),
    (motivo: 'Falta el profesor o la profesora', pictograma: 'profesor'),
    (motivo: 'Cambiamos de aula', pictograma: 'aula'),
    (motivo: 'La actividad se ha cancelado', pictograma: 'cancelar'),
    (motivo: 'Falta material o algo se ha roto', pictograma: 'herramienta'),
  ];

  MotivoPlanB? _elegido;
  final _otroCtrl = TextEditingController();

  @override
  void dispose() {
    _otroCtrl.dispose();
    super.dispose();
  }

  MotivoPlanB? get _resultado {
    final otro = _otroCtrl.text.trim();
    if (otro.isNotEmpty) return (motivo: otro, pictograma: 'cambio');
    return _elegido;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AlertDialog(
      title: const Text('Activar Plan B'),
      content: SizedBox(
        width: 620,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: p.orangeSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    PictogramaImagen(
                      id: widget.plan.pictogramaId,
                      consulta:
                          widget.plan.pictogramaConsulta ??
                          widget.plan.tituloVisible,
                      size: 56,
                      iconoReserva: Icons.alt_route_rounded,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Los alumnos harán: ${widget.plan.tituloVisible}',
                        style: TextStyle(
                          fontSize: context.letra(Letra.detalle),
                          fontWeight: FontWeight.w800,
                          color: p.textDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                '¿Por qué se cambia? Se lo explicamos al alumno con un dibujo.',
                style: TextStyle(
                  fontSize: context.letra(Letra.detalle),
                  color: p.textSoft,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final m in _rapidos)
                    ChoiceChip(
                      avatar: PictogramaImagen(
                        consulta: m.pictograma,
                        size: 28,
                      ),
                      label: Text(m.motivo),
                      selected: _elegido == m && _otroCtrl.text.trim().isEmpty,
                      onSelected: (_) => setState(() {
                        _elegido = m;
                        _otroCtrl.clear();
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _otroCtrl,
                onChanged: (_) => setState(() {}),
                style: TextStyle(fontSize: context.letra(Letra.detalle)),
                decoration: InputDecoration(
                  labelText: 'Otro motivo',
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
          onPressed: _resultado == null
              ? null
              : () => Navigator.of(context).pop(_resultado),
          icon: const Icon(Icons.alt_route_rounded),
          label: Text(
            'Activar',
            style: TextStyle(fontSize: context.letra(Letra.detalle)),
          ),
        ),
      ],
    );
  }
}
