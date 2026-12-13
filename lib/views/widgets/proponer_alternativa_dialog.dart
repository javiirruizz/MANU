import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../models/invitacion_plan.dart';
import 'pictograma_imagen.dart';

/// Lo que propone el invitado. Lo que no cambia va como `null`.
class AlternativaPlan {
  const AlternativaPlan({this.actividad, this.lugar});

  final String? actividad;
  final String? lugar;
}

/// HU 39: ventana para contestar a una invitación con otra actividad u otro
/// lugar. Los dos campos salen rellenos con lo que había en el plan; solo se
/// puede enviar si se cambia alguno. Devuelve la alternativa, o null si el
/// alumno cancela.
Future<AlternativaPlan?> mostrarProponerAlternativa(
  BuildContext context, {
  required InvitacionPlan invitacion,
}) {
  return showDialog<AlternativaPlan>(
    context: context,
    builder: (_) => _ProponerAlternativaDialog(invitacion: invitacion),
  );
}

class _ProponerAlternativaDialog extends StatefulWidget {
  const _ProponerAlternativaDialog({required this.invitacion});

  final InvitacionPlan invitacion;

  @override
  State<_ProponerAlternativaDialog> createState() =>
      _ProponerAlternativaDialogState();
}

class _ProponerAlternativaDialogState
    extends State<_ProponerAlternativaDialog> {
  late final TextEditingController _actividad = TextEditingController(
    text: widget.invitacion.tareaNombre,
  );
  late final TextEditingController _lugar = TextEditingController(
    text: widget.invitacion.lugar,
  );
  late String _consulta = widget.invitacion.tareaNombre;
  Timer? _espera;

  @override
  void initState() {
    super.initState();
    _actividad.addListener(() {
      if (mounted) setState(() {}); // el botón Enviar se activa al momento
      // Esperamos a que deje de escribir para buscar el dibujo
      _espera?.cancel();
      _espera = Timer(const Duration(milliseconds: 600), () {
        if (mounted) setState(() => _consulta = _actividad.text.trim());
      });
    });
    _lugar.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _espera?.cancel();
    _actividad.dispose();
    _lugar.dispose();
    super.dispose();
  }

  AlternativaPlan get _alternativa => AlternativaPlan(
    actividad: InvitacionPlan.alternativaDe(
      _actividad.text,
      widget.invitacion.tareaNombre,
    ),
    lugar: InvitacionPlan.alternativaDe(_lugar.text, widget.invitacion.lugar),
  );

  bool get _hayCambio =>
      _alternativa.actividad != null || _alternativa.lugar != null;

  void _enviar() {
    if (!_hayCambio) return;
    Navigator.of(context).pop(_alternativa);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final inv = widget.invitacion;
    final estiloEtiqueta = TextStyle(
      fontSize: context.letra(Letra.normal),
      fontWeight: FontWeight.w800,
      color: p.textDark,
    );
    InputDecoration decoracion(String pista) => InputDecoration(
      hintText: pista,
      counterText: '',
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    );
    final planOriginal = inv.lugar.isEmpty
        ? inv.tareaNombre
        : '${inv.tareaNombre} · ${inv.lugar}';

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: context.medida(620)),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.swap_horiz_rounded,
                    color: p.primary,
                    size: context.medida(38),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '¿Qué prefieres?',
                      style: TextStyle(
                        fontSize: context.letra(Letra.destacado),
                        fontWeight: FontWeight.w800,
                        color: p.textDark,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'El plan de ${inv.anfitrionNombre}: $planOriginal',
                style: TextStyle(
                  fontSize: context.letra(Letra.detalle),
                  color: p.textSoft,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  // El dibujo de lo que propones
                  Container(
                    width: context.medida(110),
                    height: context.medida(110),
                    decoration: BoxDecoration(
                      color: p.cardTint,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    alignment: Alignment.center,
                    child: _consulta.isEmpty
                        ? Icon(
                            Icons.image_outlined,
                            size: context.medida(48),
                            color: p.textSoft,
                          )
                        : PictogramaImagen(
                            key: ValueKey(_consulta),
                            consulta: _consulta,
                            size: context.medida(96),
                          ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('¿Qué quieres hacer?', style: estiloEtiqueta),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _actividad,
                          maxLength: InvitacionPlan.maxTexto,
                          textCapitalization: TextCapitalization.sentences,
                          style: TextStyle(
                            fontSize: context.letra(Letra.normal),
                          ),
                          decoration: decoracion('Por ejemplo: Ir al cine'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text('¿Dónde?', style: estiloEtiqueta),
              const SizedBox(height: 6),
              TextField(
                controller: _lugar,
                maxLength: InvitacionPlan.maxTexto,
                textCapitalization: TextCapitalization.sentences,
                style: TextStyle(fontSize: context.letra(Letra.normal)),
                decoration: decoracion('Por ejemplo: En el parque'),
                onSubmitted: (_) => _enviar(),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        minimumSize: Size.fromHeight(context.medida(64)),
                      ),
                      child: Text(
                        'Cancelar',
                        style: TextStyle(fontSize: context.letra(Letra.normal)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed: _hayCambio ? _enviar : null,
                      icon: Icon(Icons.send_rounded, size: context.medida(30)),
                      label: Text(
                        'ENVIAR',
                        style: TextStyle(
                          fontSize: context.letra(Letra.normal),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: p.greenDark,
                        minimumSize: Size.fromHeight(context.medida(64)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
