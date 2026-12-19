import 'package:material_ui/material_ui.dart';
import '../../core/tamanos.dart';

import '../../core/app_theme.dart';
import '../../models/ajustes_motricidad.dart';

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
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _AjustesMotricidadDialog(
      titulo: titulo,
      inicial: inicial,
      onGuardar: onGuardar,
      soloBarrido: soloBarrido,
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

  Future<void> _cambiar(AjustesMotricidad nuevos) async {
    final anteriores = _ajustes;
    setState(() => _ajustes = nuevos);
    final ok = await widget.onGuardar(nuevos);
    if (ok || !mounted) return;
    setState(() => _ajustes = anteriores);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No se ha podido guardar el cambio.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.accessibility_new_rounded, color: p.primary, size: 32),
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
                valores: ModoBarrido.values,
                actual: _ajustes.barrido,
                etiqueta: (v) => v.etiqueta,
                onElegir: (v) => _cambiar(_ajustes.copyWith(barrido: v)),
              ),
              if (_ajustes.barrido == ModoBarrido.automatico)
                _Grupo<VelocidadBarrido>(
                  titulo: 'Velocidad del barrido',
                  valores: VelocidadBarrido.values,
                  actual: _ajustes.velocidad,
                  etiqueta: (v) => v.etiqueta,
                  onElegir: (v) => _cambiar(_ajustes.copyWith(velocidad: v)),
                ),
              if (_ajustes.barrido == ModoBarrido.manual)
                const _Ayuda(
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
  });

  final String titulo;
  final String? ayuda;
  final List<T> valores;
  final T actual;
  final String Function(T) etiqueta;
  final ValueChanged<T> onElegir;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final v in valores)
                _OpcionAjuste(
                  texto: etiqueta(v),
                  elegida: v == actual,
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

/// Botón grande de opción: se pulsa con el dedo o con el pulsador.
class _OpcionAjuste extends StatelessWidget {
  const _OpcionAjuste({
    required this.texto,
    required this.elegida,
    required this.onTap,
  });

  final String texto;
  final bool elegida;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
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
