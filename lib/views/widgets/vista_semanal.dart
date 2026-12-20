import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../viewmodels/agenda_view_model.dart';
import 'barra_fecha.dart';
import 'hora_pictograma.dart';
import 'pictograma_imagen.dart';
import 'seccion_rutina.dart';

/// Los 7 días de la semana arriba y, debajo, las tareas del día pulsado.
class VistaSemanal extends StatelessWidget {
  const VistaSemanal({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AgendaViewModel>();
    final p = context.palette;
    final soloPicto = context.soloPictogramas;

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
                    child: soloPicto
                        ? Center(
                            child: Semantics(
                              container: true,
                              button: true,
                              onTap: () => vm.readAloud(vm.textoSemana),
                              label: vm.textoSemana,
                              excludeSemantics: true,
                              child: Material(
                                color: p.tabTrack,
                                borderRadius: BorderRadius.circular(14),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: () => vm.readAloud(vm.textoSemana),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 4,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        PictogramaImagen(
                                          consulta: 'calendario',
                                          size: context.medida(44),
                                          iconoReserva: Icons.calendar_month,
                                          decorativa: true,
                                        ),
                                        const SizedBox(width: 8),
                                        Icon(
                                          Icons.volume_up_rounded,
                                          color: p.greenDark,
                                          size: 28,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          )
                        : Text(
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

  static const _iniciales = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final soloPicto = context.soloPictogramas;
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
              child: soloPicto
                  ? Column(
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CeldaDiaEbo(
                              diaSemana: dia.weekday,
                              letra: _iniciales[dia.weekday - 1],
                              esHoy: hoy,
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: p.primary,
                                  width: 1.5,
                                ),
                              ),
                              child: Text(
                                '${dia.day}',
                                style: TextStyle(
                                  fontSize: context.letra(Letra.normal),
                                  fontWeight: FontWeight.w900,
                                  color: p.textDark,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var i = 0; i < math.min(numTareas, 4); i++)
                              Container(
                                width: 10,
                                height: 10,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: seleccionado
                                      ? Colors.white
                                      : p.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            if (numTareas == 0) const SizedBox(height: 10),
                          ],
                        ),
                      ],
                    )
                  : Column(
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

  static const _iniciales = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    final p = context.palette;
    final soloPicto = context.soloPictogramas;
    final dia = vm.diaSeleccionado;
    final tareas = vm.tareasDiaSeleccionado;

    Widget contenido;
    if (vm.cargandoSemana) {
      contenido = const Center(child: CircularProgressIndicator());
    } else if (tareas.isEmpty) {
      contenido = soloPicto
          ? Center(
              child: Semantics(
                label: 'No hay tareas este día',
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PictogramaImagen(
                      consulta: 'descansar',
                      size: context.medida(96),
                      iconoReserva: Icons.wb_sunny_outlined,
                      decorativa: true,
                    ),
                    const SizedBox(height: 12),
                    Semantics(
                      container: true,
                      button: true,
                      onTap: () => vm.readAloud('No hay tareas este día'),
                      label: 'Escuchar',
                      excludeSemantics: true,
                      child: Material(
                        color: p.green,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => vm.readAloud('No hay tareas este día'),
                          child: const SizedBox(
                            width: 52,
                            height: 52,
                            child: Icon(
                              Icons.volume_up_rounded,
                              color: Colors.white,
                              size: 28,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : Center(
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
                              ? TarjetaTarea(
                                  key: ValueKey(visibles[i].id),
                                  tarea: visibles[i],
                                  indice: inicio + i,
                                  actual: vm.esActual(visibles[i]),
                                  completada: vm.esCompletada(visibles[i]),
                                  onEscuchar: () => vm.readAloud(
                                    '${visibles[i].nombre}, ${TramoHorarioPictograma.textoHablado(visibles[i].horaInicio, visibles[i].horaFinal)}',
                                  ),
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
          if (soloPicto)
            Row(
              children: [
                CeldaDiaEbo(
                  diaSemana: dia.weekday,
                  letra: _iniciales[dia.weekday - 1],
                  esHoy: vm.esHoy(dia),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: p.primary, width: 1.5),
                  ),
                  child: Text(
                    '${dia.day}',
                    style: TextStyle(
                      fontSize: context.letra(Letra.normal),
                      fontWeight: FontWeight.w900,
                      color: p.textDark,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Semantics(
                  container: true,
                  button: true,
                  onTap: () => vm.readAloud('${vm.nombreDia(dia)} ${dia.day}'),
                  label: '${vm.nombreDia(dia)} ${dia.day}',
                  excludeSemantics: true,
                  child: Material(
                    color: p.green,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () =>
                          vm.readAloud('${vm.nombreDia(dia)} ${dia.day}'),
                      child: const SizedBox(
                        width: 48,
                        height: 48,
                        child: Icon(
                          Icons.volume_up_rounded,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            )
          else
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
