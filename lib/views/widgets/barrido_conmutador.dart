import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/tamanos.dart';
import '../../models/ajustes_motricidad.dart';

/// Barrido para alumnos que usan un pulsador (conmutador) en vez de tocar la
/// pantalla. Un pulsador funciona como una tecla: Espacio o Intro.
///
/// - Automático: el resaltado pasa solo de un botón a otro y el pulsador
///   pulsa el botón resaltado.
/// - Con 2 pulsadores: Espacio pasa al siguiente botón e Intro lo pulsa.
///
/// Va por encima de toda la app, así que también recorre las ventanas que
/// se abren (Mi espacio, Día completado...).
class BarridoConmutador extends StatefulWidget {
  const BarridoConmutador({
    super.key,
    required this.ajustes,
    required this.child,
  });

  final AjustesMotricidad ajustes;
  final Widget child;

  @override
  State<BarridoConmutador> createState() => _BarridoConmutadorState();
}

class _BarridoConmutadorState extends State<BarridoConmutador> {
  static final _teclasElegir = {
    LogicalKeyboardKey.space,
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter,
  };

  Timer? _avance;
  Timer? _repintado;

  AjustesMotricidad get _ajustes => widget.ajustes;

  @override
  void initState() {
    super.initState();
    _configurar();
  }

  @override
  void didUpdateWidget(BarridoConmutador oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ajustes != widget.ajustes) _configurar();
  }

  @override
  void dispose() {
    _avance?.cancel();
    _repintado?.cancel();
    super.dispose();
  }

  void _configurar() {
    _avance?.cancel();
    _repintado?.cancel();
    _avance = null;
    _repintado = null;
    if (!_ajustes.barridoActivo) return;
    _reiniciarAvance();
    // El botón resaltado puede moverse (cambio de página, ventana nueva...)
    _repintado = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted) setState(() {});
    });
  }

  void _reiniciarAvance() {
    _avance?.cancel();
    if (_ajustes.barrido != ModoBarrido.automatico) return;
    _avance = Timer.periodic(_ajustes.velocidad.intervalo, (_) => siguiente());
  }

  bool _tecla(KeyEvent e) {
    if (!_ajustes.barridoActivo || e is! KeyDownEvent) return false;
    // Mientras escribe en un campo de texto, las teclas son para escribir
    if (_escribiendo) return false;

    final esIntro = e.logicalKey != LogicalKeyboardKey.space;
    if (!_teclasElegir.contains(e.logicalKey)) return false;

    if (_ajustes.barrido == ModoBarrido.manual && !esIntro) {
      siguiente();
    } else {
      elegir();
      // Tras pulsar, el resaltado espera un intervalo entero antes de seguir
      _reiniciarAvance();
    }
    return true;
  }

  bool get _escribiendo {
    final ctx = FocusManager.instance.primaryFocus?.context;
    return ctx != null &&
        ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  /// Ámbito de la pantalla que está delante (la página o la ventana abierta).
  FocusScopeNode _ambito() {
    final f =
        FocusManager.instance.primaryFocus ?? FocusManager.instance.rootScope;
    var s = f is FocusScopeNode
        ? f
        : (f.enclosingScope ?? FocusManager.instance.rootScope);
    while (s.focusedChild is FocusScopeNode) {
      s = s.focusedChild! as FocusScopeNode;
    }
    return s;
  }

  /// Pasa el resaltado al siguiente botón, en orden de lectura, y vuelve al
  /// primero al llegar al final.
  void siguiente() {
    if (!mounted || _escribiendo) return;
    final ambito = _ambito();
    final botones = ambito.traversalDescendants
        .where(
          (n) =>
              n is! FocusScopeNode &&
              n.canRequestFocus &&
              !n.skipTraversal &&
              n.context != null &&
              !n.rect.isEmpty,
        )
        .toList();
    if (botones.isEmpty) return;

    final ordenados = ReadingOrderTraversalPolicy()
        .sortDescendants(botones, ambito)
        .toList();
    final focoActual = FocusManager.instance.primaryFocus;
    final actual = focoActual == null ? -1 : ordenados.indexOf(focoActual);
    final nuevo = ordenados[(actual + 1) % ordenados.length];
    nuevo.requestFocus();
    Scrollable.ensureVisible(nuevo.context!, alignment: 0.5);
    setState(() {});
  }

  /// Pulsa el botón resaltado.
  void elegir() {
    final f = FocusManager.instance.primaryFocus;
    final ctx = f?.context;
    if (f == null || f is FocusScopeNode || ctx == null) return;
    Actions.maybeInvoke(ctx, const ActivateIntent());
  }

  @override
  Widget build(BuildContext context) {
    // Las teclas pasan por aquí antes que por los atajos de la app, así que
    // si el barrido usa una, no se pulsa además el botón por otro lado
    final contenido = Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (_, e) =>
          _tecla(e) ? KeyEventResult.handled : KeyEventResult.ignored,
      child: AjustesMotricidadScope(ajustes: _ajustes, child: widget.child),
    );
    if (!_ajustes.barridoActivo) return contenido;

    final f = FocusManager.instance.primaryFocus;
    final zona = f == null || f is FocusScopeNode ? null : f.rect;
    return Stack(
      children: [
        contenido,
        if (zona != null && !zona.isEmpty)
          Positioned.fromRect(
            rect: zona.inflate(9),
            child: IgnorePointer(
              // Solo bordes, sin relleno, para que el botón se siga viendo.
              // Negro por fuera y amarillo por dentro: se ve sobre cualquier
              // color, claro u oscuro.
              child: Container(
                key: const ValueKey('resaltado-barrido'),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.black, width: 3),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(
                      color: const Color(0xFFFFC400),
                      width: 6,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
