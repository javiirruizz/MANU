import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../models/ajustes_motricidad.dart';
import 'pictograma_imagen.dart';

/// Ventana de ajustes de movimiento: barrido con pulsador, tamaño y posición
/// de los botones. La usan el alumno (Mi espacio) y el profesor
/// (panel de seguimiento). Cada cambio se guarda al momento.
Future<void> mostrarAjustesMotricidad(
  BuildContext context, {
  required String titulo,
  required AjustesMotricidad inicial,
  required Future<bool> Function(AjustesMotricidad) onGuardar,
  // Desde Mi espacio solo el pulsador: los botones están en Preferencias
  bool soloBarrido = false,
  bool? soloPictogramas,
}) {
  final soloPicto = soloBarrido && (soloPictogramas ?? context.soloPictogramas);
  return showDialog<void>(
    context: context,
    builder: (_) => SoloPictogramasScope(
      activo: soloPicto,
      child: _AjustesMotricidadDialog(
        titulo: titulo,
        inicial: inicial,
        onGuardar: onGuardar,
        soloBarrido: soloBarrido,
      ),
    ),
  );
}

class _AjustesMotricidadDialog extends StatefulWidget {
  const _AjustesMotricidadDialog({
    required this.titulo,
    required this.inicial,
    required this.onGuardar,
    this.soloBarrido = false,
  });

  final String titulo;
  final AjustesMotricidad inicial;
  final Future<bool> Function(AjustesMotricidad) onGuardar;
  final bool soloBarrido;

  @override
  State<_AjustesMotricidadDialog> createState() =>
      _AjustesMotricidadDialogState();
}

class _AjustesMotricidadDialogState extends State<_AjustesMotricidadDialog> {
  late AjustesMotricidad _ajustes = widget.inicial;

  bool get _soloPicto => widget.soloBarrido && context.soloPictogramas;

  Future<void> _cambiar(AjustesMotricidad nuevos) async {
    final anteriores = _ajustes;
    setState(() => _ajustes = nuevos);
    final ok = await widget.onGuardar(nuevos);
    if (ok || !mounted) return;
    setState(() => _ajustes = anteriores);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: _soloPicto
            ? Semantics(
                label: 'No se ha podido guardar el cambio.',
                excludeSemantics: true,
                child: const Tooltip(
                  message: 'No se ha podido guardar el cambio.',
                  child: Center(
                    child: Icon(
                      Icons.error_outline_rounded,
                      color: Colors.white,
                      size: 32,
                    ),
                  ),
                ),
              )
            : const Text('No se ha podido guardar el cambio.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final soloPicto = _soloPicto;

    final velocidadesOrdenadas = [...VelocidadBarrido.values]
      // Más milisegundos = más lento (1 barra)
      ..sort((a, b) => b.intervalo.compareTo(a.intervalo));

    return AlertDialog(
      shape: soloPicto
          ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))
          : null,
      title: soloPicto
          ? Row(
              children: [
                Tooltip(
                  message: widget.titulo,
                  child: Semantics(
                    header: true,
                    label: widget.titulo,
                    excludeSemantics: true,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: p.divider, width: 1.5),
                      ),
                      child: PictogramaImagen(
                        consulta: 'pulsador',
                        size: context.medida(48),
                        iconoReserva: Icons.accessibility_new_rounded,
                        decorativa: true,
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Cerrar',
                  iconSize: context.medida(32),
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close, color: p.textSoft),
                ),
              ],
            )
          : Row(
              children: [
                Icon(
                  Icons.accessibility_new_rounded,
                  color: p.primary,
                  size: 32,
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(widget.titulo)),
              ],
            ),
      content: SizedBox(
        width: 620,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Grupo<ModoBarrido>(
                titulo: 'Barrido con pulsador',
                ayuda:
                    'El pulsador funciona como la barra espaciadora o Intro.',
                soloPicto: soloPicto,
                iconoCabecera: Icons.touch_app_rounded,
                valores: ModoBarrido.values,
                actual: _ajustes.barrido,
                etiqueta: (v) => v.etiqueta,
                vistaPrevia: soloPicto
                    ? (v, _) => _VistaModoBarrido(modo: v)
                    : null,
                onElegir: (v) => _cambiar(_ajustes.copyWith(barrido: v)),
              ),
              if (_ajustes.barrido == ModoBarrido.automatico)
                _Grupo<VelocidadBarrido>(
                  titulo: 'Velocidad del barrido',
                  soloPicto: soloPicto,
                  pictogramaCabecera: 'velocidad',
                  iconoCabecera: Icons.speed_rounded,
                  valores: VelocidadBarrido.values,
                  actual: _ajustes.velocidad,
                  etiqueta: (v) => v.etiqueta,
                  vistaPrevia: soloPicto
                      ? (v, elegida) {
                          final pos = velocidadesOrdenadas.indexOf(v);
                          return _VistaVelocidad(
                            velocidad: v,
                            barrasActivas: pos < 0 ? 1 : pos + 1,
                            totalBarras: velocidadesOrdenadas.length,
                            elegida: elegida,
                          );
                        }
                      : null,
                  onElegir: (v) => _cambiar(_ajustes.copyWith(velocidad: v)),
                ),
              if (_ajustes.barrido == ModoBarrido.manual)
                soloPicto
                    ? const _AyudaManualPicto()
                    : const _Ayuda(
                        'Espacio pasa al siguiente botón e Intro lo pulsa.',
                      ),
              if (!widget.soloBarrido) ...[
                _Grupo<TamanoBotones>(
                  titulo: 'Tamaño de los botones',
                  valores: TamanoBotones.values,
                  actual: _ajustes.tamano,
                  etiqueta: (v) => v.etiqueta,
                  onElegir: (v) => _cambiar(_ajustes.copyWith(tamano: v)),
                ),
                _Grupo<bool>(
                  titulo: 'Botones de la agenda',
                  ayuda: 'Nueva tarea, Menú del comedor y Día completado.',
                  valores: const [false, true],
                  actual: _ajustes.botonesIzquierda,
                  etiqueta: (v) => v ? 'A la izquierda' : 'A la derecha',
                  onElegir: (v) =>
                      _cambiar(_ajustes.copyWith(botonesIzquierda: v)),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        if (soloPicto)
          Tooltip(
            message: 'Cerrar',
            child: Semantics(
              container: true,
              button: true,
              label: 'Cerrar',
              excludeSemantics: true,
              onTap: () => Navigator.of(context).pop(),
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                style: FilledButton.styleFrom(
                  minimumSize: Size(context.medida(96), context.medida(54)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Icon(Icons.close_rounded, size: context.medida(32)),
              ),
            ),
          )
        else
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Cerrar',
              style: TextStyle(fontSize: context.letra(Letra.detalle)),
            ),
          ),
      ],
    );
  }
}

class _Grupo<T> extends StatelessWidget {
  const _Grupo({
    required this.titulo,
    this.ayuda,
    required this.valores,
    required this.actual,
    required this.etiqueta,
    required this.onElegir,
    this.soloPicto = false,
    this.pictogramaCabecera,
    this.iconoCabecera,
    this.vistaPrevia,
  });

  final String titulo;
  final String? ayuda;
  final List<T> valores;
  final T actual;
  final String Function(T) etiqueta;
  final ValueChanged<T> onElegir;
  final bool soloPicto;
  final String? pictogramaCabecera;
  final IconData? iconoCabecera;
  final Widget Function(T valor, bool elegida)? vistaPrevia;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (soloPicto) ...[
            if (pictogramaCabecera != null || iconoCabecera != null) ...[
              Tooltip(
                message: titulo,
                child: Semantics(
                  header: true,
                  label: titulo,
                  excludeSemantics: true,
                  child: pictogramaCabecera != null
                      ? PictogramaImagen(
                          consulta: pictogramaCabecera,
                          size: context.medida(38),
                          iconoReserva: iconoCabecera ?? Icons.circle,
                          decorativa: true,
                        )
                      : Icon(
                          iconoCabecera ?? Icons.circle,
                          size: context.medida(30),
                          color: p.primary,
                        ),
                ),
              ),
              const SizedBox(height: 10),
            ],
          ] else ...[
            Text(
              titulo,
              style: TextStyle(
                fontSize: context.letra(Letra.detalle),
                fontWeight: FontWeight.w800,
                color: p.textDark,
              ),
            ),
            if (ayuda != null) _Ayuda(ayuda!),
            const SizedBox(height: 8),
          ],
          Wrap(
            spacing: soloPicto ? 14 : 10,
            runSpacing: soloPicto ? 14 : 10,
            children: [
              for (final v in valores)
                _OpcionAjuste(
                  texto: etiqueta(v),
                  elegida: v == actual,
                  soloPicto: soloPicto,
                  vistaPrevia: vistaPrevia?.call(v, v == actual),
                  onTap: () => onElegir(v),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Ayuda extends StatelessWidget {
  const _Ayuda(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: context.letra(Letra.detalle),
          color: context.palette.textSoft,
        ),
      ),
    );
  }
}

/// Esquema visual de uso con 2 pulsadores (barra espaciadora e Intro).
class _AyudaManualPicto extends StatelessWidget {
  const _AyudaManualPicto();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    Widget tecla(IconData icono) => Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.divider, width: 1.5),
      ),
      child: Icon(icono, size: context.medida(26), color: p.textDark),
    );

    return Tooltip(
      message: 'Espacio pasa al siguiente botón e Intro lo pulsa.',
      child: Semantics(
        label: 'Espacio pasa al siguiente botón e Intro lo pulsa.',
        excludeSemantics: true,
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: p.badge,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: p.divider, width: 1.5),
          ),
          child: Wrap(
            spacing: 20,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  tecla(Icons.space_bar_rounded),
                  const SizedBox(width: 6),
                  Icon(Icons.arrow_forward_rounded, color: p.primary),
                  const SizedBox(width: 6),
                  Icon(
                    Icons.skip_next_rounded,
                    size: context.medida(30),
                    color: p.primary,
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  tecla(Icons.keyboard_return_rounded),
                  const SizedBox(width: 6),
                  Icon(Icons.arrow_forward_rounded, color: p.primary),
                  const SizedBox(width: 6),
                  Icon(
                    Icons.touch_app_rounded,
                    size: context.medida(30),
                    color: p.green,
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

/// Representación visual de cada modo de barrido con el pictograma de pulsador.
class _VistaModoBarrido extends StatelessWidget {
  const _VistaModoBarrido({required this.modo});

  final ModoBarrido modo;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final icono = context.medida(58);
    final insignia = context.medida(26);

    Widget botonPulsador({double opacidad = 1}) {
      return Container(
        width: icono + 12,
        height: icono + 12,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.divider, width: 1.5),
        ),
        child: PictogramaImagen(
          consulta: 'pulsador',
          size: icono,
          iconoReserva: Icons.touch_app_rounded,
          decorativa: true,
          opacidad: opacidad,
        ),
      );
    }

    if (modo == ModoBarrido.automatico) {
      return Stack(
        clipBehavior: Clip.none,
        children: [
          botonPulsador(),
          Positioned(
            bottom: -6,
            right: -6,
            child: Container(
              width: insignia,
              height: insignia,
              decoration: BoxDecoration(
                color: p.primary,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: Icon(
                Icons.autorenew_rounded,
                size: insignia * 0.65,
                color: Colors.white,
              ),
            ),
          ),
        ],
      );
    }

    if (modo == ModoBarrido.manual) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [botonPulsador(), const SizedBox(width: 6), botonPulsador()],
      );
    }

    // Apagado
    return Stack(
      clipBehavior: Clip.none,
      children: [
        botonPulsador(opacidad: 0.45),
        Positioned(
          bottom: -6,
          right: -6,
          child: Container(
            width: insignia,
            height: insignia,
            decoration: BoxDecoration(
              color: Colors.red.shade700,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
            child: Icon(
              Icons.close_rounded,
              size: insignia * 0.68,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }
}

/// Representación visual de la velocidad: barras ascendentes y segundos.
class _VistaVelocidad extends StatelessWidget {
  const _VistaVelocidad({
    required this.velocidad,
    required this.barrasActivas,
    required this.totalBarras,
    required this.elegida,
  });

  final VelocidadBarrido velocidad;
  final int barrasActivas;
  final int totalBarras;
  final bool elegida;

  String _textoIntervalo(Duration d) {
    final ms = d.inMilliseconds;
    if (ms % 1000 == 0) return '${ms ~/ 1000} s';
    final seg = (ms / 1000).toStringAsFixed(1).replaceAll('.', ',');
    return '$seg s';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final colorActiva = elegida ? p.primary : p.textDark;
    final colorInactiva = p.divider;
    final anchoBarra = context.medida(10);
    final altoMax = context.medida(36);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < totalBarras; i++)
              Container(
                width: anchoBarra,
                height: altoMax * (0.38 + 0.62 * (i + 1) / totalBarras),
                margin: EdgeInsets.only(right: i < totalBarras - 1 ? 5 : 0),
                decoration: BoxDecoration(
                  color: i < barrasActivas ? colorActiva : colorInactiva,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.timer_outlined,
              size: context.medida(18),
              color: p.textSoft,
            ),
            const SizedBox(width: 4),
            Text(
              _textoIntervalo(velocidad.intervalo),
              style: TextStyle(
                fontSize: context.medida(16),
                fontWeight: FontWeight.w800,
                color: p.textDark,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Botón grande de opción: se pulsa con el dedo o con el pulsador.
class _OpcionAjuste extends StatelessWidget {
  const _OpcionAjuste({
    required this.texto,
    required this.elegida,
    required this.onTap,
    this.soloPicto = false,
    this.vistaPrevia,
  });

  final String texto;
  final bool elegida;
  final VoidCallback onTap;
  final bool soloPicto;
  final Widget? vistaPrevia;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    if (soloPicto && vistaPrevia != null) {
      final insignia = context.medida(26);
      final boton = Semantics(
        onTap: onTap,
        container: true,
        button: true,
        selected: elegida,
        label: texto,
        excludeSemantics: true,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Material(
              color: elegida ? p.badge : p.background,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(
                  color: elegida ? p.primary : p.divider,
                  width: elegida ? 3.5 : 2,
                ),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: onTap,
                child: Container(
                  constraints: BoxConstraints(
                    minWidth: context.medida(108),
                    minHeight: context.medida(96),
                  ),
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                  alignment: Alignment.center,
                  child: FittedBox(fit: BoxFit.scaleDown, child: vistaPrevia!),
                ),
              ),
            ),
            if (elegida)
              Positioned(
                top: -6,
                right: -6,
                child: IgnorePointer(
                  child: Container(
                    width: insignia,
                    height: insignia,
                    decoration: BoxDecoration(
                      color: p.green,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: Icon(
                      Icons.check_rounded,
                      size: insignia * 0.68,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
      return Tooltip(message: texto, child: boton);
    }

    return Semantics(
      onTap: onTap,
      container: true,
      button: true,
      selected: elegida,
      label: texto,
      excludeSemantics: true,
      child: Material(
        color: elegida ? p.primary : p.background,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 54),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: elegida ? p.primary : p.divider,
                width: 2,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (elegida) ...[
                  const Icon(Icons.check_rounded, color: Colors.white),
                  const SizedBox(width: 6),
                ],
                Text(
                  texto,
                  style: TextStyle(
                    fontSize: context.letra(Letra.detalle),
                    fontWeight: FontWeight.w700,
                    color: elegida ? Colors.white : p.textDark,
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
