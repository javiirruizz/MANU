import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../models/opcion_animo.dart';
import '../../models/tarea.dart';
import '../../models/valoracion.dart';
import '../../viewmodels/agenda_view_model.dart';
import 'pictograma_imagen.dart';

/// Ventana de satisfacción al pulsar "¡Día completado!" (caritas y estrellas).
Future<void> mostrarValoracionDia(
  BuildContext context, {
  required AgendaViewModel vm,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ValoracionDialog(
      titulo: '¡Día completado!',
      subtitulo: '${vm.weekdayName} ${vm.dayNumber} de ${vm.monthName}',
      preguntaEmocion: '¿Cómo te has sentido hoy?',
      preguntaEstrellas: '¿Te ha gustado el día?',
      animos: vm.animos,
      onGuardar: vm.guardarValoracionDia,
      onLeer: vm.readAloud,
    ),
  );
}

/// HU 22 / HU 43: Ventana de valoración emocional al completar o consultar
/// una actividad individual (mañana, tarde u ocio).
Future<void> mostrarValoracionTarea(
  BuildContext context, {
  required AgendaViewModel vm,
  required Tarea tarea,
  ValoracionTarea? valoracionActual,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ValoracionDialog(
      titulo: tarea.nombre,
      subtitulo: tarea.tramoHorario,
      preguntaEmocion: '¿Cómo te has sentido en esta actividad?',
      preguntaEstrellas: '¿Te ha gustado esta actividad?',
      animos: vm.animos,
      emocionInicial: valoracionActual?.emocionId,
      estrellasIniciales: valoracionActual?.estrellas ?? 0,
      onGuardar: (emocionId, estrellas) =>
          vm.guardarValoracion(tarea.id, emocionId, estrellas),
      onLeer: vm.readAloud,
    ),
  );
}

class _ValoracionDialog extends StatefulWidget {
  const _ValoracionDialog({
    required this.titulo,
    required this.subtitulo,
    required this.preguntaEmocion,
    required this.preguntaEstrellas,
    required this.animos,
    required this.onGuardar,
    this.emocionInicial,
    this.estrellasIniciales = 0,
    this.onLeer,
  });

  final String titulo;
  final String subtitulo;
  final String preguntaEmocion;
  final String preguntaEstrellas;
  final List<OpcionAnimo> animos;
  final Future<bool> Function(String emocionId, int estrellas) onGuardar;
  final String? emocionInicial;
  final int estrellasIniciales;
  final ValueChanged<String>? onLeer;

  @override
  State<_ValoracionDialog> createState() => _ValoracionDialogState();
}

class _ValoracionDialogState extends State<_ValoracionDialog> {
  String? _emocion;
  int _estrellas = 0;

  @override
  void initState() {
    super.initState();
    _emocion = widget.emocionInicial;
    _estrellas = widget.estrellasIniciales;
  }

  Future<void> _guardar() async {
    final e = _emocion;
    if (e == null) return;
    Navigator.of(context).pop();
    await widget.onGuardar(e, _estrellas);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final soloPicto = context.soloPictogramas;
    final alto = MediaQuery.sizeOf(context).height;
    final pictoBase = alto < 900 ? 72.0 : 96.0;
    final picto = soloPicto ? pictoBase * 1.25 : pictoBase;
    final animos = widget.animos;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (soloPicto)
                Center(
                  child: Semantics(
                    container: true,
                    button: true,
                    onTap: () => widget.onLeer?.call(widget.preguntaEmocion),
                    label: widget.preguntaEmocion,
                    excludeSemantics: true,
                    child: Material(
                      color: p.green,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () =>
                            widget.onLeer?.call(widget.preguntaEmocion),
                        child: const SizedBox(
                          width: 60,
                          height: 60,
                          child: Icon(
                            Icons.volume_up_rounded,
                            color: Colors.white,
                            size: 34,
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              else ...[
                Text(
                  widget.titulo,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: context.letra(Letra.titulo),
                    fontWeight: FontWeight.w800,
                    color: p.greenDark,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.subtitulo,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: context.letra(Letra.normal),
                    color: p.textSoft,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  widget.preguntaEmocion,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: context.letra(Letra.destacado),
                    fontWeight: FontWeight.w800,
                    color: p.textDark,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final m in animos)
                    _Emocion(
                      animo: m,
                      picto: picto,
                      seleccionada: _emocion == m.id,
                      onTap: () {
                        setState(() => _emocion = m.id);
                        if (soloPicto) widget.onLeer?.call(m.etiqueta);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 20),
              if (!soloPicto) ...[
                Text(
                  widget.preguntaEstrellas,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: context.letra(Letra.destacado),
                    fontWeight: FontWeight.w800,
                    color: p.textDark,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 1; i <= 5; i++)
                    // El nombre va en el propio botón: si no, el lector
                    // anuncia un botón sin nombre dentro de otro
                    IconButton(
                      tooltip: i == 1 ? '1 estrella' : '$i estrellas',
                      iconSize: 54,
                      onPressed: () =>
                          setState(() => _estrellas = _estrellas == i ? 0 : i),
                      icon: Icon(
                        i <= _estrellas ? Icons.star : Icons.star_border,
                        color: p.amber,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: soloPicto
                        ? Semantics(
                            container: true,
                            button: true,
                            onTap: () => Navigator.of(context).pop(),
                            label: 'Ahora no',
                            excludeSemantics: true,
                            child: OutlinedButton(
                              onPressed: () => Navigator.of(context).pop(),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(64),
                              ),
                              child: const Icon(Icons.close, size: 32),
                            ),
                          )
                        : OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(64),
                            ),
                            child: Text(
                              'Ahora no',
                              style: TextStyle(
                                fontSize: context.letra(Letra.normal),
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: soloPicto
                        ? Semantics(
                            container: true,
                            button: true,
                            enabled: _emocion != null,
                            onTap: _emocion == null ? null : _guardar,
                            label: 'Guardar',
                            excludeSemantics: true,
                            child: FilledButton(
                              onPressed: _emocion == null ? null : _guardar,
                              style: FilledButton.styleFrom(
                                backgroundColor: p.greenDark,
                                foregroundColor: Colors.white,
                                minimumSize: const Size.fromHeight(64),
                              ),
                              child: const Icon(Icons.check, size: 34),
                            ),
                          )
                        : FilledButton.icon(
                            onPressed: _emocion == null ? null : _guardar,
                            icon: const Icon(Icons.check, size: 28),
                            label: Text(
                              'GUARDAR',
                              style: TextStyle(
                                fontSize: context.letra(Letra.normal),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: p.greenDark,
                              foregroundColor: Colors.white,
                              minimumSize: const Size.fromHeight(64),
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

class _Emocion extends StatelessWidget {
  const _Emocion({
    required this.animo,
    required this.picto,
    required this.seleccionada,
    required this.onTap,
  });

  final OpcionAnimo animo;
  final double picto;
  final bool seleccionada;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final forma = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(
        color: seleccionada ? p.green : Colors.transparent,
        width: 4,
      ),
    );
    return Semantics(
      container: true,
      onTap: onTap,
      button: true,
      selected: seleccionada,
      label: animo.etiqueta,
      excludeSemantics: true,
      child: Material(
        color: seleccionada ? p.selectedBg : p.cardTint,
        shape: forma,
        child: InkWell(
          customBorder: forma,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PictogramaImagen(
                  consulta: animo.etiqueta.toLowerCase(),
                  size: picto,
                  iconoReserva: animo.icono,
                ),
                if (!context.soloPictogramas) ...[
                  const SizedBox(height: 6),
                  Text(
                    animo.etiqueta,
                    style: TextStyle(
                      fontSize: context.letra(Letra.detalle),
                      fontWeight: FontWeight.w800,
                      color: p.textDark,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
