import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../data/audio_service.dart';
import '../../models/invitacion_plan.dart';
import 'pictograma_imagen.dart';
import 'tarea_ocio_dialog.dart';

/// Lo que propone el invitado. Lo que no cambia va como `null`.
class AlternativaPlan {
  const AlternativaPlan({this.actividad, this.lugar});

  final String? actividad;
  final String? lugar;
}

/// HU 39: pantalla para contestar a una invitación con otra actividad u otro
/// lugar. Es una pantalla entera (no una ventana emergente) y no hace scroll:
/// el dibujo de la actividad se encoge si hace falta sitio, por ejemplo cuando
/// sale el teclado. Los dos campos salen rellenos con lo que había en el plan y
/// solo se puede enviar si se cambia alguno. Devuelve la alternativa, o null
/// si se vuelve atrás.
Future<AlternativaPlan?> mostrarProponerAlternativa(
  BuildContext context, {
  required InvitacionPlan invitacion,
  AudioService? audio,
}) {
  final soloPicto = context.soloPictogramas;
  return Navigator.of(context).push<AlternativaPlan>(
    MaterialPageRoute(
      builder: (_) => SoloPictogramasScope(
        activo: soloPicto,
        child: ProponerAlternativaPage(invitacion: invitacion, audio: audio),
      ),
    ),
  );
}

class ProponerAlternativaPage extends StatefulWidget {
  const ProponerAlternativaPage({
    super.key,
    required this.invitacion,
    this.audio,
  });

  final InvitacionPlan invitacion;
  final AudioService? audio;

  @override
  State<ProponerAlternativaPage> createState() =>
      _ProponerAlternativaPageState();
}

class _ProponerAlternativaPageState extends State<ProponerAlternativaPage> {
  late final TextEditingController _actividad = TextEditingController(
    text: widget.invitacion.tareaNombre,
  );
  late final TextEditingController _lugar = TextEditingController(
    text: widget.invitacion.lugar,
  );
  late String _consulta = widget.invitacion.tareaNombre;
  Timer? _espera;
  AudioService? _audioOwned;
  AudioService get _audio => widget.audio ?? (_audioOwned ??= AudioService());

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
    _audioOwned?.detenerTodo();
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
    final soloPicto = context.soloPictogramas;
    if (soloPicto) {
      return _buildSoloPictogramas(context, p, inv);
    }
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

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        title: Text(
          '¿Qué prefieres?',
          style: TextStyle(
            color: p.primary,
            fontWeight: FontWeight.w800,
            fontSize: context.letra(Letra.destacado),
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'El plan de ${inv.anfitrionNombre}: $planOriginal',
                style: TextStyle(
                  fontSize: context.letra(Letra.detalle),
                  color: p.textSoft,
                ),
              ),
              // El dibujo de lo que propones: coge el hueco que sobre
              Expanded(
                child: Center(
                  child: LayoutBuilder(
                    builder: (context, c) {
                      final lado = math.min(
                        math.min(c.maxWidth, c.maxHeight),
                        context.medida(180),
                      );
                      if (lado < 48 || _consulta.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return Container(
                        width: lado,
                        height: lado,
                        decoration: BoxDecoration(
                          color: p.cardTint,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        alignment: Alignment.center,
                        child: PictogramaImagen(
                          key: ValueKey(_consulta),
                          consulta: _consulta,
                          size: lado * 0.86,
                        ),
                      );
                    },
                  ),
                ),
              ),
              Text('¿Qué quieres hacer?', style: estiloEtiqueta),
              const SizedBox(height: 6),
              TextField(
                controller: _actividad,
                maxLength: InvitacionPlan.maxTexto,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                style: TextStyle(fontSize: context.letra(Letra.normal)),
                decoration: decoracion('Por ejemplo: Ir al cine'),
              ),
              const SizedBox(height: 10),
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
              const SizedBox(height: 14),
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

  Widget _buildSoloPictogramas(
    BuildContext context,
    AppPalette p,
    InvitacionPlan inv,
  ) {
    final seleccionada = _actividad.text.trim();
    Widget tile(String nombre, IconData icono) {
      final elegida = seleccionada.toLowerCase() == nombre.toLowerCase();
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Semantics(
            container: true,
            button: true,
            selected: elegida,
            label: nombre,
            excludeSemantics: true,
            child: Material(
              color: elegida ? p.selectedBg : p.surface,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  setState(() {
                    _actividad.text = nombre;
                    _lugar.text = '';
                    _consulta = nombre;
                  });
                  _espera?.cancel();
                  _audio.leerTexto(nombre);
                },
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: elegida ? p.primary : p.divider,
                      width: elegida ? 3 : 1.5,
                    ),
                  ),
                  padding: const EdgeInsets.all(6),
                  alignment: Alignment.center,
                  child: LayoutBuilder(
                    builder: (_, c) {
                      final lado = math.min(c.maxWidth, c.maxHeight);
                      return PictogramaImagen(
                        decorativa: true,
                        consulta: nombre,
                        size: math.max(36.0, lado * 0.85),
                        iconoReserva: icono,
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        title: Semantics(
          label: '¿Qué prefieres?',
          child: Icon(Icons.swap_horiz_rounded, color: p.primary, size: 34),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: p.divider, width: 1.5),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    PictogramaImagen(
                      decorativa: true,
                      consulta: inv.tareaNombre,
                      size: 64,
                      iconoReserva: Icons.event_outlined,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Icon(
                        Icons.arrow_forward_rounded,
                        color: p.primary,
                        size: 36,
                      ),
                    ),
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: p.cardTint,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      alignment: Alignment.center,
                      child: PictogramaImagen(
                        key: ValueKey(_consulta),
                        decorativa: true,
                        consulta: _consulta,
                        size: 64,
                        iconoReserva: Icons.help_outline_rounded,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Semantics(
                      container: true,
                      button: true,
                      label: 'Escuchar propuesta',
                      excludeSemantics: true,
                      onTap: () => _audio.leerTexto(seleccionada),
                      child: Material(
                        color: p.green,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => _audio.leerTexto(seleccionada),
                          child: const SizedBox(
                            width: 56,
                            height: 56,
                            child: Icon(
                              Icons.volume_up_rounded,
                              color: Colors.white,
                              size: 32,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: LayoutBuilder(
                  builder: (_, _) => Column(
                    children: [
                      for (var fila = 0; fila < 3; fila++)
                        Expanded(
                          child: Row(
                            children: [
                              for (var col = 0; col < 4; col++)
                                tile(
                                  planesOcioVisuales[fila * 4 + col].$1,
                                  planesOcioVisuales[fila * 4 + col].$2,
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      container: true,
                      button: true,
                      label: 'Cancelar',
                      excludeSemantics: true,
                      onTap: () => Navigator.of(context).pop(),
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          minimumSize: Size.fromHeight(context.medida(64)),
                        ),
                        child: const Icon(Icons.close_rounded, size: 34),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: Semantics(
                      container: true,
                      button: true,
                      enabled: _hayCambio,
                      label: 'Enviar propuesta',
                      excludeSemantics: true,
                      onTap: _hayCambio ? _enviar : null,
                      child: FilledButton(
                        onPressed: _hayCambio ? _enviar : null,
                        style: FilledButton.styleFrom(
                          backgroundColor: p.greenDark,
                          minimumSize: Size.fromHeight(context.medida(64)),
                        ),
                        child: const Icon(Icons.send_rounded, size: 34),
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
