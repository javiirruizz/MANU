import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../viewmodels/agenda_view_model.dart';
import 'routine_section.dart';

/// Los 7 días de la semana arriba y, debajo, las tareas del día pulsado.
class VistaSemanal extends StatelessWidget {
  const VistaSemanal({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AgendaViewModel>();
    final p = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  _Flecha(
                    icono: Icons.chevron_left,
                    texto: 'Semana anterior',
                    onTap: () => vm.cambiarSemana(-1),
                  ),
                  Expanded(
                    child: Text(
                      vm.textoSemana,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: context.letra(Letra.normal),
                        fontWeight: FontWeight.w800,
                        color: p.primary,
                      ),
                    ),
                  ),
                  _Flecha(
                    icono: Icons.chevron_right,
                    texto: 'Semana siguiente',
                    onTap: () => vm.cambiarSemana(1),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final dia in vm.diasSemana)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: _BotonDia(
                          dia: dia,
                          nombre: vm.nombreDia(dia),
                          numTareas: vm.tareasDe(dia).length,
                          hoy: vm.esHoy(dia),
                          seleccionado: dia == vm.diaSeleccionado,
                          onTap: () => vm.seleccionarDia(dia),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // La clave reinicia la página al cambiar de día
        Expanded(
          child: _ListaDia(key: ValueKey(vm.diaSeleccionado), vm: vm),
        ),
      ],
    );
  }
}

class _Flecha extends StatelessWidget {
  const _Flecha({
    required this.icono,
    required this.texto,
    required this.onTap,
  });

  final IconData icono;
  final String texto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.tabTrack,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Tooltip(
          message: texto,
          child: SizedBox(
            width: context.medida(64),
            height: context.medida(52),
            child: Icon(icono, size: context.medida(40), color: p.primary),
          ),
        ),
      ),
    );
  }
}

class _BotonDia extends StatelessWidget {
  const _BotonDia({
    required this.dia,
    required this.nombre,
    required this.numTareas,
    required this.hoy,
    required this.seleccionado,
    required this.onTap,
  });

  final DateTime dia;
  final String nombre;
  final int numTareas;
  final bool hoy;
  final bool seleccionado;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final texto = seleccionado ? Colors.white : p.textDark;

    return Semantics(
      container: true,
      onTap: onTap,
      button: true,
      selected: seleccionado,
      label: '$nombre ${dia.day}, $numTareas tareas',
      excludeSemantics: true,
      child: Material(
        color: seleccionado ? p.primary : p.background,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: hoy && !seleccionado ? p.primary : Colors.transparent,
                width: 3,
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                children: [
                  Text(
                    hoy ? 'Hoy' : nombre.substring(0, 3),
                    style: TextStyle(
                      fontSize: context.letra(Letra.detalle),
                      fontWeight: FontWeight.w700,
                      color: texto,
                    ),
                  ),
                  Text(
                    '${dia.day}',
                    style: TextStyle(
                      fontSize: context.letra(Letra.titulo),
                      fontWeight: FontWeight.w800,
                      color: texto,
                    ),
                  ),
                  Text(
                    numTareas == 1 ? '1 tarea' : '$numTareas tareas',
                    style: TextStyle(
                      fontSize: context.letra(Letra.detalle) * 0.8,
                      color: seleccionado ? Colors.white : p.textSoft,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tareas del día elegido, en fila y con las mismas tarjetas que en "Hoy".
/// Si no caben, se pasa de página con < >, con los puntos o deslizando.
/// Solo para consultar: se marcan en la vista diaria.
class _ListaDia extends StatefulWidget {
  const _ListaDia({super.key, required this.vm});

  final AgendaViewModel vm;

  @override
  State<_ListaDia> createState() => _ListaDiaState();
}

class _ListaDiaState extends State<_ListaDia> {
  static const _separacion = 12.0;

  int _pagina = 0;

  void _irA(int pagina) => setState(() => _pagina = pagina);

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    final p = context.palette;
    final dia = vm.diaSeleccionado;
    final tareas = vm.tareasDiaSeleccionado;

    Widget contenido;
    if (vm.cargandoSemana) {
      contenido = const Center(child: CircularProgressIndicator());
    } else if (tareas.isEmpty) {
      contenido = Center(
        child: Text(
          'No hay tareas este día',
          style: TextStyle(
            fontSize: context.letra(Letra.normal),
            color: p.textSoft,
          ),
        ),
      );
    } else {
      contenido = LayoutBuilder(
        builder: (context, c) {
          // Mismo cálculo que en "Hoy": 3 o 4 tarjetas por página
          final anchoMinimo = context.medida(260);
          final porPagina =
              ((c.maxWidth + _separacion) / (anchoMinimo + _separacion))
                  .floor()
                  .clamp(1, 4);
          final paginas = (tareas.length / porPagina).ceil();
          final pagina = _pagina.clamp(0, paginas - 1);
          final inicio = pagina * porPagina;
          final visibles = tareas.sublist(
            inicio,
            math.min(inicio + porPagina, tareas.length),
          );

          return GestureDetector(
            onHorizontalDragEnd: (d) {
              final v = d.primaryVelocity ?? 0;
              if (v < -200 && pagina < paginas - 1) _irA(pagina + 1);
              if (v > 200 && pagina > 0) _irA(pagina - 1);
            },
            child: Column(
              children: [
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < porPagina; i++) ...[
                        if (i > 0) const SizedBox(width: _separacion),
                        Expanded(
                          child: i < visibles.length
                              ? TareaCard(
                                  key: ValueKey(visibles[i].id),
                                  tarea: visibles[i],
                                  indice: inicio + i,
                                  actual: vm.esActual(visibles[i]),
                                  completada: vm.esCompletada(visibles[i]),
                                  onToggle: null,
                                  mostrarBotonHecha: false,
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ],
                  ),
                ),
                if (paginas > 1) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    height: context.medida(60),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FlechaPagina(
                          icono: Icons.chevron_left,
                          etiqueta: 'Tareas anteriores',
                          onTap: pagina > 0 ? () => _irA(pagina - 1) : null,
                        ),
                        Expanded(
                          child: PuntosPagina(
                            total: paginas,
                            actual: pagina,
                            onTap: _irA,
                          ),
                        ),
                        FlechaPagina(
                          icono: Icons.chevron_right,
                          etiqueta: 'Tareas siguientes',
                          onTap: pagina < paginas - 1
                              ? () => _irA(pagina + 1)
                              : null,
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${vm.nombreDia(dia)} ${dia.day}',
            style: TextStyle(
              fontSize: context.letra(Letra.destacado),
              fontWeight: FontWeight.w800,
              color: p.textDark,
            ),
          ),
          const SizedBox(height: 8),
          Expanded(child: contenido),
        ],
      ),
    );
  }
}
