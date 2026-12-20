import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../models/ajustes_letra.dart';
import '../../models/ajustes_motricidad.dart';
import '../../models/tamano_letra.dart';
import '../../models/tipo_letra.dart';
import 'pictograma_imagen.dart';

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
  Future<AjustesMotricidad?> Function(AjustesMotricidad actuales)? onPulsador,
}) {
  final soloPicto = context.soloPictogramas;
  return showDialog<void>(
    context: context,
    builder: (_) => SoloPictogramasScope(
      activo: soloPicto,
      child: _PreferenciasDialog(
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
        onPulsador: onPulsador,
      ),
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
    this.onPulsador,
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

  /// Abre el pulsador y el barrido; devuelve los ajustes guardados.
  final Future<AjustesMotricidad?> Function(AjustesMotricidad)? onPulsador;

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
  bool? _modoPicto;

  bool get _esTutor => widget.onBarra != null || widget.onPermiso != null;

  bool get _soloPicto => !_esTutor && (_modoPicto ?? _letra.soloPictogramas);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _modoPicto ??= _letra.soloPictogramas || context.soloPictogramas;
  }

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

  void _cambiarLetra(AjustesLetra nueva) {
    final antes = _letra;
    final modoAntes = _modoPicto;
    _guardar(
      () {
        _letra = nueva;
        if (nueva.soloPictogramas != antes.soloPictogramas) {
          _modoPicto = nueva.soloPictogramas;
        }
      },
      () {
        _letra = antes;
        _modoPicto = modoAntes;
      },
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
    final esTutor = _esTutor;
    final soloPicto = _soloPicto;

    return AlertDialog(
      title: soloPicto
          ? Row(
              children: [
                Tooltip(
                  message: widget.titulo,
                  child: Semantics(
                    header: true,
                    label: widget.titulo,
                    excludeSemantics: true,
                    child: PictogramaImagen(
                      consulta: 'ajustes',
                      size: 48,
                      iconoReserva: Icons.tune_rounded,
                      decorativa: true,
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Cerrar',
                  iconSize: 32,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close, color: p.textSoft),
                ),
              ],
            )
          : Row(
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
              _Seccion(
                'Modo visual',
                pictograma: 'pictogramas',
                icono: Icons.grid_view_rounded,
                soloPicto: soloPicto,
              ),
              _Interruptor(
                titulo: 'Solo pictogramas',
                ayuda:
                    'Muestra pictogramas grandes sin texto en la agenda y añade la tira del día de la semana.',
                pictograma: 'pictograma',
                icono: Icons.grid_view_rounded,
                soloPicto: soloPicto,
                valor: _letra.soloPictogramas,
                onCambiar: (v) =>
                    _cambiarLetra(_letra.copyWith(soloPictogramas: v)),
              ),
              if (!soloPicto &&
                  _letra.soloPictogramas &&
                  widget.usaLoginPictogramas == false)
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
              _Seccion(
                'Letra',
                pictograma: 'letra mayuscula',
                icono: Icons.text_fields_rounded,
                soloPicto: soloPicto,
              ),
              _Grupo<TamanoLetra>(
                titulo: 'Tamaño de la letra',
                iconoCabecera: Icons.format_size_rounded,
                soloPicto: soloPicto,
                valores: TamanoLetra.values,
                actual: _letra.tamano,
                etiqueta: (v) => v.etiqueta,
                escala: (v) => v.factor,
                vistaPrevia: soloPicto
                    ? (v, elegida) => Text(
                        'A',
                        style: TextStyle(
                          fontSize: context.letra(Letra.normal) * v.factor,
                          fontWeight: FontWeight.w900,
                          color: elegida ? Colors.white : p.textDark,
                          height: 1,
                        ),
                      )
                    : null,
                onElegir: (v) => _cambiarLetra(_letra.copyWith(tamano: v)),
              ),
              _Grupo<TipoLetra>(
                titulo: 'Tipo de letra',
                iconoCabecera: Icons.font_download_outlined,
                soloPicto: soloPicto,
                valores: TipoLetra.values,
                actual: _letra.tipo,
                etiqueta: (v) => v.etiqueta,
                familia: (v) => v.familia,
                vistaPrevia: soloPicto
                    ? (v, elegida) => Text(
                        'Aa',
                        style: TextStyle(
                          fontSize: context.letra(Letra.normal),
                          fontFamily: v.familia ?? 'Roboto',
                          fontWeight: FontWeight.w800,
                          color: elegida ? Colors.white : p.textDark,
                          height: 1,
                        ),
                      )
                    : null,
                onElegir: (v) => _cambiarLetra(_letra.copyWith(tipo: v)),
              ),
              _Seccion(
                'Botones',
                pictograma: 'pulsador',
                icono: Icons.touch_app_rounded,
                soloPicto: soloPicto,
              ),
              _Grupo<TamanoBotones>(
                titulo: 'Tamaño de los botones',
                iconoCabecera: Icons.touch_app_rounded,
                soloPicto: soloPicto,
                valores: TamanoBotones.values,
                actual: _botones.tamano,
                etiqueta: (v) => v.etiqueta,
                vistaPrevia: soloPicto
                    ? (v, elegida) {
                        const todos = TamanoBotones.values;
                        final indice = todos.indexOf(v);
                        final paso = todos.length > 1
                            ? indice / (todos.length - 1)
                            : 0.5;
                        final lado = 20.0 + paso * 28.0;
                        return SizedBox(
                          width: 56,
                          height: 52,
                          child: Center(
                            child: Container(
                              width: lado,
                              height: lado,
                              decoration: BoxDecoration(
                                color: elegida ? Colors.white : p.primary,
                                borderRadius: BorderRadius.circular(
                                  lado * 0.28,
                                ),
                              ),
                              child: Icon(
                                Icons.touch_app_rounded,
                                size: lado * 0.62,
                                color: elegida ? p.primary : Colors.white,
                              ),
                            ),
                          ),
                        );
                      }
                    : null,
                onElegir: (v) => _cambiarBotones(_botones.copyWith(tamano: v)),
              ),
              _Grupo<bool>(
                titulo: 'Botones de la agenda',
                ayuda: 'Nueva tarea, Menú del comedor y Día completado.',
                iconoCabecera: Icons.view_sidebar_outlined,
                soloPicto: soloPicto,
                valores: const [false, true],
                actual: _botones.botonesIzquierda,
                etiqueta: (v) => v ? 'A la izquierda' : 'A la derecha',
                vistaPrevia: soloPicto
                    ? (v, elegida) =>
                          _EsquemaAgenda(izquierda: v, elegida: elegida)
                    : null,
                onElegir: (v) =>
                    _cambiarBotones(_botones.copyWith(botonesIzquierda: v)),
              ),
              _Seccion(
                'Colores',
                pictograma: 'colores',
                icono: Icons.palette_outlined,
                soloPicto: soloPicto,
              ),
              _Grupo<TemaColor>(
                titulo: 'Estilo de colores',
                soloPicto: soloPicto,
                mostrarCheck: !soloPicto,
                valores: TemaColor.values,
                actual: _altoContraste ? null : _tema,
                etiqueta: (v) => v.nombre,
                color: (v) => AppPalette.paraTema(v).primary,
                vistaPrevia: soloPicto
                    ? (v, elegida) => Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppPalette.paraTema(v).primary,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white,
                            width: elegida ? 3.5 : 2,
                          ),
                        ),
                        child: elegida
                            ? const Icon(
                                Icons.check_rounded,
                                color: Colors.white,
                                size: 26,
                              )
                            : null,
                      )
                    : null,
                onElegir: (v) => _cambiarColores(v, false),
              ),
              _Interruptor(
                titulo: 'Alto contraste',
                ayuda: 'Colores fuertes y bordes negros para ver mejor.',
                pictograma: 'contraste',
                icono: Icons.contrast_rounded,
                soloPicto: soloPicto,
                valor: _altoContraste,
                onCambiar: (v) => _cambiarColores(_tema, v),
              ),
              if (esTutor) ...[
                const _Seccion('Solo el profesor'),
                if (widget.usaLoginPictogramas != null)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.login_rounded, color: p.primary),
                    title: const Text('Inicio de sesión'),
                    subtitle: Text(
                      widget.usaLoginPictogramas!
                          ? 'Con 4 pictogramas'
                          : 'Con contraseña de texto',
                    ),
                  ),
                if (widget.onPulsador != null)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.accessibility_new_rounded,
                      color: p.primary,
                    ),
                    title: const Text('Pulsador y barrido'),
                    subtitle: Text(_botones.barrido.etiqueta),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      final nuevos = await widget.onPulsador!(_botones);
                      if (nuevos != null && mounted) {
                        setState(() => _botones = nuevos);
                      }
                    },
                  ),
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
                  minimumSize: const Size(96, 54),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Icon(Icons.close_rounded, size: 32),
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

class _Seccion extends StatelessWidget {
  const _Seccion(
    this.texto, {
    this.pictograma,
    this.icono,
    this.soloPicto = false,
  });

  final String texto;
  final String? pictograma;
  final IconData? icono;
  final bool soloPicto;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (soloPicto) {
      return Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 10),
        child: Row(
          children: [
            Tooltip(
              message: texto,
              child: Semantics(
                header: true,
                label: texto,
                excludeSemantics: true,
                child: pictograma != null
                    ? PictogramaImagen(
                        consulta: pictograma,
                        size: 40,
                        iconoReserva: icono ?? Icons.circle,
                        decorativa: true,
                      )
                    : Icon(icono ?? Icons.circle, color: p.primary, size: 34),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: Divider(color: p.divider, thickness: 2)),
          ],
        ),
      );
    }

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
    this.pictograma,
    this.icono,
    this.soloPicto = false,
  });

  final String titulo;
  final String ayuda;
  final bool valor;
  final ValueChanged<bool> onCambiar;
  final String? pictograma;
  final IconData? icono;
  final bool soloPicto;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (soloPicto) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Tooltip(
          message: titulo,
          child: Semantics(
            container: true,
            button: true,
            toggled: valor,
            label: titulo,
            excludeSemantics: true,
            onTap: () => onCambiar(!valor),
            child: Material(
              color: valor ? p.badge : p.background,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => onCambiar(!valor),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 72),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: valor ? p.primary : p.divider,
                      width: 2,
                    ),
                  ),
                  child: Row(
                    children: [
                      if (pictograma != null)
                        PictogramaImagen(
                          consulta: pictograma,
                          size: 52,
                          iconoReserva: icono ?? Icons.toggle_on_outlined,
                          decorativa: true,
                        )
                      else
                        Icon(
                          icono ?? Icons.toggle_on_outlined,
                          color: p.primary,
                          size: 38,
                        ),
                      const Spacer(),
                      Switch(
                        value: valor,
                        activeThumbColor: p.primary,
                        onChanged: onCambiar,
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
/// su tamaño de letra ([escala]), su tipo de letra ([familia]), su color
/// ([color]) o una [vistaPrevia] visual para no depender del texto.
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
    this.soloPicto = false,
    this.iconoCabecera,
    this.mostrarCheck = true,
    this.vistaPrevia,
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
  final bool soloPicto;
  final IconData? iconoCabecera;
  final bool mostrarCheck;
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
            if (iconoCabecera != null) ...[
              Tooltip(
                message: titulo,
                child: Semantics(
                  label: titulo,
                  excludeSemantics: true,
                  child: Icon(iconoCabecera, size: 28, color: p.primary),
                ),
              ),
              const SizedBox(height: 8),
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
            if (ayuda != null)
              Text(
                ayuda!,
                style: TextStyle(
                  fontSize: context.letra(Letra.detalle),
                  color: p.textSoft,
                ),
              ),
            const SizedBox(height: 8),
          ],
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
                  soloPicto: soloPicto,
                  mostrarCheck: mostrarCheck,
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

/// Botón grande de opción: se pulsa con el dedo o con el pulsador.
class _Opcion extends StatelessWidget {
  const _Opcion({
    required this.texto,
    required this.elegida,
    required this.tamano,
    required this.onTap,
    this.familia,
    this.color,
    this.soloPicto = false,
    this.mostrarCheck = true,
    this.vistaPrevia,
  });

  final String texto;
  final bool elegida;
  final double tamano;
  final String? familia;
  final Color? color;
  final bool soloPicto;
  final bool mostrarCheck;
  final Widget? vistaPrevia;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final boton = Semantics(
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
            constraints: BoxConstraints(
              minHeight: soloPicto ? 68 : 54,
              minWidth: soloPicto ? 72 : 0,
            ),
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
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (elegida && mostrarCheck) ...[
                  const Icon(Icons.check_rounded, color: Colors.white),
                  const SizedBox(width: 6),
                ],
                if (vistaPrevia != null)
                  vistaPrevia!
                else ...[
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
              ],
            ),
          ),
        ),
      ),
    );

    if (soloPicto) {
      return Tooltip(message: texto, child: boton);
    }
    return boton;
  }
}

/// Miniatura visual de la agenda con la columna de botones a izquierda o derecha.
class _EsquemaAgenda extends StatelessWidget {
  const _EsquemaAgenda({required this.izquierda, required this.elegida});

  final bool izquierda;
  final bool elegida;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final borde = elegida ? Colors.white : p.primary;
    final area = elegida
        ? Colors.white.withValues(alpha: 0.28)
        : p.divider.withValues(alpha: 0.55);
    final boton = elegida ? Colors.white : p.primary;

    final barra = SizedBox(
      width: 18,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (var i = 0; i < 3; i++)
            Expanded(
              child: Container(
                margin: EdgeInsets.only(bottom: i < 2 ? 3 : 0),
                decoration: BoxDecoration(
                  color: boton,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
        ],
      ),
    );

    final principal = Expanded(
      child: Container(
        decoration: BoxDecoration(
          color: area,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );

    return Container(
      width: 74,
      height: 46,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borde, width: 2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: izquierda
            ? [barra, const SizedBox(width: 4), principal]
            : [principal, const SizedBox(width: 4), barra],
      ),
    );
  }
}
