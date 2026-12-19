import 'package:material_ui/material_ui.dart';
import '../../core/tamanos.dart';

import '../../core/app_theme.dart';
import '../../models/ajustes_letra.dart';
import '../../models/ajustes_motricidad.dart';
import '../../models/tamano_letra.dart';
import '../../models/tipo_letra.dart';

/// Ventana de Preferencias: letra, botones y colores.
///
/// La abre el alumno desde "Mi espacio" (si su profesor le deja) y el
/// profesor desde el panel de seguimiento. Cada cambio se guarda al momento
/// con su `on...`, que devuelve `false` si no se ha podido guardar.
///
/// Solo el profesor pasa [barraVisible]/[onBarra] (mostrar u ocultar la
/// barra de tiempo de las tareas) y [alumnoPuedeCambiar]/[onPermiso] (dejar
/// que el alumno cambie él mismo sus preferencias).
Future<void> mostrarPreferencias(
  BuildContext context, {
  required String titulo,
  required AjustesLetra letra,
  required AjustesMotricidad botones,
  required TemaColor tema,
  required bool altoContraste,
  required Future<bool> Function(AjustesLetra) onLetra,
  required Future<bool> Function(AjustesMotricidad) onBotones,
  required Future<bool> Function(TemaColor tema, bool altoContraste) onColores,
  bool? barraVisible,
  Future<bool> Function(bool visible)? onBarra,
  bool? alumnoPuedeCambiar,
  Future<bool> Function(bool puede)? onPermiso,
  bool? usaLoginPictogramas,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _PreferenciasDialog(
      titulo: titulo,
      letra: letra,
      botones: botones,
      tema: tema,
      altoContraste: altoContraste,
      onLetra: onLetra,
      onBotones: onBotones,
      onColores: onColores,
      barraVisible: barraVisible,
      onBarra: onBarra,
      alumnoPuedeCambiar: alumnoPuedeCambiar,
      onPermiso: onPermiso,
      usaLoginPictogramas: usaLoginPictogramas,
    ),
  );
}

class _PreferenciasDialog extends StatefulWidget {
  const _PreferenciasDialog({
    required this.titulo,
    required this.letra,
    required this.botones,
    required this.tema,
    required this.altoContraste,
    required this.onLetra,
    required this.onBotones,
    required this.onColores,
    this.barraVisible,
    this.onBarra,
    this.alumnoPuedeCambiar,
    this.onPermiso,
    this.usaLoginPictogramas,
  });

  final String titulo;
  final AjustesLetra letra;
  final AjustesMotricidad botones;
  final TemaColor tema;
  final bool altoContraste;
  final Future<bool> Function(AjustesLetra) onLetra;
  final Future<bool> Function(AjustesMotricidad) onBotones;
  final Future<bool> Function(TemaColor, bool) onColores;
  final bool? barraVisible;
  final Future<bool> Function(bool)? onBarra;
  final bool? alumnoPuedeCambiar;
  final Future<bool> Function(bool)? onPermiso;
  final bool? usaLoginPictogramas;

  @override
  State<_PreferenciasDialog> createState() => _PreferenciasDialogState();
}

class _PreferenciasDialogState extends State<_PreferenciasDialog> {
  late AjustesLetra _letra = widget.letra;
  late AjustesMotricidad _botones = widget.botones;
  late TemaColor _tema = widget.tema;
  late bool _altoContraste = widget.altoContraste;
  late bool? _barraVisible = widget.barraVisible;
  late bool? _puedeCambiar = widget.alumnoPuedeCambiar;

  /// Pone el valor nuevo enseguida y, si no se guarda, vuelve al de antes.
  Future<void> _guardar(
    VoidCallback poner,
    VoidCallback deshacer,
    Future<bool> Function() guardar,
  ) async {
    setState(poner);
    var ok = false;
    try {
      ok = await guardar();
    } catch (e) {
      debugPrint('No se ha podido guardar la preferencia: $e');
    }
    if (ok || !mounted) return;
    setState(deshacer);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No se ha podido guardar el cambio.')),
    );
  }

  void _cambiarLetra(AjustesLetra nueva) {
    final antes = _letra;
    _guardar(
      () => _letra = nueva,
      () => _letra = antes,
      () => widget.onLetra(nueva),
    );
  }

  void _cambiarBotones(AjustesMotricidad nuevos) {
    final antes = _botones;
    _guardar(
      () => _botones = nuevos,
      () => _botones = antes,
      () => widget.onBotones(nuevos),
    );
  }

  void _cambiarColores(TemaColor tema, bool contraste) {
    final temaAntes = _tema;
    final contrasteAntes = _altoContraste;
    _guardar(
      () {
        _tema = tema;
        _altoContraste = contraste;
      },
      () {
        _tema = temaAntes;
        _altoContraste = contrasteAntes;
      },
      () => widget.onColores(tema, contraste),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final esTutor = widget.onBarra != null || widget.onPermiso != null;

    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.tune_rounded, color: p.primary, size: 32),
          const SizedBox(width: 10),
          Expanded(child: Text(widget.titulo)),
        ],
      ),
      content: SizedBox(
        width: 660,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _Seccion('Modo visual'),
              _Interruptor(
                titulo: 'Solo pictogramas',
                ayuda:
                    'Muestra pictogramas grandes sin texto en la agenda y añade la tira del día de la semana.',
                valor: _letra.soloPictogramas,
                onCambiar: (v) =>
                    _cambiarLetra(_letra.copyWith(soloPictogramas: v)),
              ),
              if (_letra.soloPictogramas && widget.usaLoginPictogramas == false)
                Container(
                  margin: const EdgeInsets.only(top: 6, bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: p.badge,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.primary),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, color: p.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Esta cuenta sigue entrando con contraseña de texto. Para entrar con 4 pictogramas, créala con acceso por pictogramas.',
                          style: TextStyle(color: p.textDark),
                        ),
                      ),
                    ],
                  ),
                ),
              const _Seccion('Letra'),
              _Grupo<TamanoLetra>(
                titulo: 'Tamaño de la letra',
                valores: TamanoLetra.values,
                actual: _letra.tamano,
                etiqueta: (v) => v.etiqueta,
                escala: (v) => v.factor,
                onElegir: (v) => _cambiarLetra(_letra.copyWith(tamano: v)),
              ),
              _Grupo<TipoLetra>(
                titulo: 'Tipo de letra',
                valores: TipoLetra.values,
                actual: _letra.tipo,
                etiqueta: (v) => v.etiqueta,
                familia: (v) => v.familia,
                onElegir: (v) => _cambiarLetra(_letra.copyWith(tipo: v)),
              ),
              const _Seccion('Botones'),
              _Grupo<TamanoBotones>(
                titulo: 'Tamaño de los botones',
                valores: TamanoBotones.values,
                actual: _botones.tamano,
                etiqueta: (v) => v.etiqueta,
                onElegir: (v) => _cambiarBotones(_botones.copyWith(tamano: v)),
              ),
              _Grupo<bool>(
                titulo: 'Botones de la agenda',
                ayuda: 'Nueva tarea, Menú del comedor y Día completado.',
                valores: const [false, true],
                actual: _botones.botonesIzquierda,
                etiqueta: (v) => v ? 'A la izquierda' : 'A la derecha',
                onElegir: (v) =>
                    _cambiarBotones(_botones.copyWith(botonesIzquierda: v)),
              ),
              const _Seccion('Colores'),
              _Grupo<TemaColor>(
                titulo: 'Estilo de colores',
                valores: TemaColor.values,
                actual: _altoContraste ? null : _tema,
                etiqueta: (v) => v.nombre,
                color: (v) => AppPalette.paraTema(v).primary,
                onElegir: (v) => _cambiarColores(v, false),
              ),
              _Interruptor(
                titulo: 'Alto contraste',
                ayuda: 'Colores fuertes y bordes negros para ver mejor.',
                valor: _altoContraste,
                onCambiar: (v) => _cambiarColores(_tema, v),
              ),
              if (esTutor) ...[
                const _Seccion('Solo el profesor'),
                if (widget.onBarra != null && _barraVisible != null)
                  _Interruptor(
                    titulo: 'Barra de tiempo en las tareas',
                    ayuda: 'El "Quedan X min" de la tarea que toca ahora.',
                    valor: _barraVisible!,
                    onCambiar: (v) {
                      final antes = _barraVisible;
                      _guardar(
                        () => _barraVisible = v,
                        () => _barraVisible = antes,
                        () => widget.onBarra!(v),
                      );
                    },
                  ),
                if (widget.onPermiso != null && _puedeCambiar != null)
                  _Interruptor(
                    titulo: 'Puede cambiar sus preferencias',
                    ayuda:
                        'Si lo quitas, solo tú puedes cambiar su letra, '
                        'botones y colores.',
                    valor: _puedeCambiar!,
                    onCambiar: (v) {
                      final antes = _puedeCambiar;
                      _guardar(
                        () => _puedeCambiar = v,
                        () => _puedeCambiar = antes,
                        () => widget.onPermiso!(v),
                      );
                    },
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

class _Seccion extends StatelessWidget {
  const _Seccion(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 10),
      child: Row(
        children: [
          Text(
            texto,
            style: TextStyle(
              fontSize: context.letra(Letra.normal),
              fontWeight: FontWeight.w900,
              color: p.primary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Divider(color: p.divider, thickness: 2)),
        ],
      ),
    );
  }
}

class _Interruptor extends StatelessWidget {
  const _Interruptor({
    required this.titulo,
    required this.ayuda,
    required this.valor,
    required this.onCambiar,
  });

  final String titulo;
  final String ayuda;
  final bool valor;
  final ValueChanged<bool> onCambiar;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      type: MaterialType.transparency,
      child: SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: valor,
        activeThumbColor: p.primary,
        onChanged: onCambiar,
        title: Text(
          titulo,
          style: TextStyle(
            fontSize: context.letra(Letra.detalle),
            fontWeight: FontWeight.w800,
            color: p.textDark,
          ),
        ),
        subtitle: Text(ayuda, style: TextStyle(color: p.textSoft)),
      ),
    );
  }
}

/// Un grupo de opciones con botones grandes. Cada opción puede verse ya con
/// su tamaño de letra ([escala]), su tipo de letra ([familia]) o su color
/// ([color]), para que se entienda sin leer.
class _Grupo<T> extends StatelessWidget {
  const _Grupo({
    required this.titulo,
    this.ayuda,
    required this.valores,
    required this.actual,
    required this.etiqueta,
    required this.onElegir,
    this.escala,
    this.familia,
    this.color,
  });

  final String titulo;
  final String? ayuda;
  final List<T> valores;
  final T? actual;
  final String Function(T) etiqueta;
  final ValueChanged<T> onElegir;
  final double Function(T)? escala;
  final String? Function(T)? familia;
  final Color Function(T)? color;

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
          if (ayuda != null)
            Text(
              ayuda!,
              style: TextStyle(
                fontSize: context.letra(Letra.detalle),
                color: p.textSoft,
              ),
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final v in valores)
                _Opcion(
                  texto: etiqueta(v),
                  elegida: v == actual,
                  tamano: 17 * (escala?.call(v) ?? 1),
                  // "La de siempre" se enseña con la letra por defecto,
                  // no con la que haya elegida ahora
                  familia: familia == null ? null : (familia!(v) ?? 'Roboto'),
                  color: color?.call(v),
                  onTap: () => onElegir(v),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Botón grande de opción: se pulsa con el dedo o con el pulsador.
class _Opcion extends StatelessWidget {
  const _Opcion({
    required this.texto,
    required this.elegida,
    required this.tamano,
    required this.onTap,
    this.familia,
    this.color,
  });

  final String texto;
  final bool elegida;
  final double tamano;
  final String? familia;
  final Color? color;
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
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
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
                if (color != null) ...[
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Text(
                  texto,
                  style: TextStyle(
                    fontSize: tamano,
                    fontFamily: familia,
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
