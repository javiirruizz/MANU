import 'dart:math' as math;
import 'widgets/accion_tarea_centro.dart';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/tamanos.dart';
import '../models/paso.dart';
import '../models/tarea.dart';
import '../viewmodels/agenda_view_model.dart';
import 'valoracion_tarea_page.dart';
import 'widgets/boton_favorita.dart';
import 'widgets/hora_pictograma.dart';
import 'widgets/pictograma_imagen.dart';
import 'widgets/seccion_rutina.dart';

/// Abre la tarea a pantalla completa. La pantalla nueva no ve los providers
/// de la agenda, así que se le pasa el ViewModel.
Future<void> abrirTarea(BuildContext context, Tarea tarea) {
  final vm = context.read<AgendaViewModel>();
  return Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider.value(
        value: vm,
        child: TareaDetallePage(tareaId: tarea.id),
      ),
    ),
  );
}

/// La tarea a pantalla completa (envuelve a [TareaDetalle]).
class TareaDetallePage extends StatelessWidget {
  const TareaDetallePage({super.key, required this.tareaId});

  final String tareaId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.palette.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: TareaDetalle(
            tareaId: tareaId,
            onCerrar: () => Navigator.of(context).pop(),
          ),
        ),
      ),
    );
  }
}

/// Dentro de una tarea: sus pasos en fila, con el mismo aspecto que "Hoy".
class TareaDetalle extends StatefulWidget {
  const TareaDetalle({
    super.key,
    required this.tareaId,
    required this.onCerrar,
  });

  final String tareaId;
  final VoidCallback onCerrar;

  @override
  State<TareaDetalle> createState() => _TareaDetalleState();
}

class _TareaDetalleState extends State<TareaDetalle> {
  static const _separacion = 12.0;

  int _pagina = 0;
  int? _hechosAntes;

  void _irA(int pagina) => setState(() => _pagina = pagina);

  Future<void> _terminar(AgendaViewModel vm, Tarea tarea) async {
    // HU 40: en una actividad de ocio, antes se pregunta cómo se ha sentido
    final ok = vm.debePedirValoracion(tarea)
        ? await abrirValoracionTarea(context, vm: vm, tarea: tarea)
        : await vm.completarTarea(tarea.id);
    if (!ok || !mounted) return;
    widget.onCerrar();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AgendaViewModel>();
    final tarea = vm.tareaPorId(widget.tareaId);

    if (tarea == null) {
      return Center(
        child: Text(
          'Esta tarea ya no está en tu agenda.',
          style: TextStyle(fontSize: context.letra(Letra.normal)),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Cabecera(tarea: tarea, vm: vm, onVolver: widget.onCerrar),
        const SizedBox(height: 12),
        if (AccionTareaCentro.tieneAccion(tarea)) ...[
          AccionTareaCentro(tarea: tarea),
          const SizedBox(height: 12),
        ],
        Expanded(
          child: tarea.tienePasos
              ? _pasos(context, vm, tarea)
              : _sinPasos(context, vm, tarea),
        ),
      ],
    );
  }

  /// Sin pasos: la propia tarea es el único paso. Primero se marca con su
  /// botón y después "¡Terminé!" la cierra.
  Widget _sinPasos(BuildContext context, AgendaViewModel vm, Tarea tarea) {
    final p = context.palette;
    final terminada = vm.esCompletada(tarea);
    final hecha = terminada || tarea.pasoHecho(vm.alumnoId, Tarea.idPasoUnico);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: context.medida(820)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: TarjetaTarea(
                  tarea: tarea,
                  indice: 0,
                  actual: vm.esActual(tarea),
                  completada: hecha,
                  onEscuchar: () => vm.readAloud(
                    '${tarea.nombre}, ${TramoHorarioPictograma.textoHablado(tarea.horaInicio, tarea.horaFinal)}',
                  ),
                  onToggle: terminada
                      ? null
                      : () => hecha
                            ? vm.desmarcarPaso(tarea.id, Tarea.idPasoUnico)
                            : vm.marcarPaso(tarea.id, Tarea.idPasoUnico),
                ),
              ),
              const SizedBox(width: _separacion),
              Expanded(
                child: _FinalCard(
                  hecha: terminada,
                  toca: hecha && !terminada,
                  onTerminar: () => _terminar(vm, tarea),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pasos(BuildContext context, AgendaViewModel vm, Tarea tarea) {
    final p = context.palette;
    final alumno = vm.alumnoId;
    final pasos = tarea.pasosSecuencia;
    final hechos = tarea.numPasosHechos(alumno);
    final siguiente = tarea.siguientePaso(alumno);
    final ultimo = tarea.ultimoPasoHecho(alumno);
    final terminada = vm.esCompletada(tarea);

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final anchoMinimo = context.medida(260);
          final porPagina =
              ((c.maxWidth + _separacion) / (anchoMinimo + _separacion))
                  .floor()
                  .clamp(1, 4);
          final total = pasos.length + 1;
          final paginas = (total / porPagina).ceil();

          if (_hechosAntes != hechos) {
            _hechosAntes = hechos;
            final i = siguiente == null
                ? pasos.length
                : pasos.indexOf(siguiente);
            _pagina = i ~/ porPagina;
          }
          final pagina = _pagina.clamp(0, paginas - 1);
          final inicio = pagina * porPagina;
          final fin = math.min(inicio + porPagina, total);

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
                          child: inicio + i >= fin
                              ? const SizedBox.shrink()
                              : inicio + i == pasos.length
                              ? _FinalCard(
                                  hecha: terminada,
                                  toca: siguiente == null && !terminada,
                                  onTerminar: () => _terminar(vm, tarea),
                                )
                              : _paso(
                                  vm,
                                  tarea,
                                  pasos[inicio + i],
                                  inicio + i,
                                  siguiente: siguiente,
                                  ultimo: ultimo,
                                ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: context.medida(60),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FlechaPagina(
                        icono: Icons.chevron_left,
                        etiqueta: 'Pasos anteriores',
                        onTap: pagina > 0 ? () => _irA(pagina - 1) : null,
                      ),
                      Expanded(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: PuntosPagina(
                                total: paginas,
                                actual: pagina,
                                onTap: _irA,
                              ),
                            ),
                            if (!context.soloPictogramas) ...[
                              const SizedBox(width: 16),
                              Text(
                                '$hechos de ${pasos.length} pasos',
                                style: TextStyle(
                                  fontSize: context.letra(Letra.detalle),
                                  fontWeight: FontWeight.w700,
                                  color: p.textSoft,
                                ),
                              ),
                            ],
                            const SizedBox(width: 16),
                            _BotonEscuchar(
                              onTap: () => vm.readAloud(
                                siguiente == null
                                    ? '¡Has hecho todos los pasos! Pulsa '
                                          'terminar.'
                                    : 'Paso ${pasos.indexOf(siguiente) + 1}. '
                                          '${siguiente.descripcion}',
                              ),
                            ),
                          ],
                        ),
                      ),
                      FlechaPagina(
                        icono: Icons.chevron_right,
                        etiqueta: 'Pasos siguientes',
                        onTap: pagina < paginas - 1
                            ? () => _irA(pagina + 1)
                            : null,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _paso(
    AgendaViewModel vm,
    Tarea tarea,
    Paso paso,
    int indice, {
    required Paso? siguiente,
    required Paso? ultimo,
  }) {
    return _PasoCard(
      key: ValueKey(paso.id),
      paso: paso,
      numero: indice + 1,
      hecho: tarea.pasoHecho(vm.alumnoId, paso.id),
      toca: paso.id == siguiente?.id,
      onEscuchar: () => vm.readAloud('Paso ${indice + 1}. ${paso.descripcion}'),
      onMarcar: () => vm.marcarPaso(tarea.id, paso.id),
      onDesmarcar: paso.id == ultimo?.id
          ? () => vm.desmarcarPaso(tarea.id, paso.id)
          : null,
    );
  }
}

/// Arriba: volver, el dibujo y el nombre de la tarea, y su hora.
class _Cabecera extends StatelessWidget {
  const _Cabecera({
    required this.tarea,
    required this.vm,
    required this.onVolver,
  });

  final Tarea tarea;
  final AgendaViewModel vm;
  final VoidCallback onVolver;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final soloPicto = context.soloPictogramas;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          // En pantallas estrechas o con letra muy grande, Volver y la hora
          // se encogen lo justo para que la cabecera no se salga
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Semantics(
                container: true,
                button: true,
                onTap: onVolver,
                label: 'Volver',
                excludeSemantics: true,
                child: Material(
                  color: p.tabTrack,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: onVolver,
                    // Alto de sobra: aunque se encoja, no baja de 48 px
                    child: Container(
                      constraints: const BoxConstraints(
                        minWidth: 72,
                        minHeight: 72,
                      ),
                      padding: EdgeInsets.symmetric(
                        horizontal: soloPicto ? 18 : 16,
                        vertical: 10,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.arrow_back_rounded,
                            size: context.medida(34),
                            color: AppTheme.colorLegible(p.primary, [
                              p.tabTrack,
                            ]),
                          ),
                          if (!soloPicto) ...[
                            const SizedBox(width: 8),
                            Text(
                              'Volver',
                              style: TextStyle(
                                fontSize: context.letra(Letra.normal),
                                fontWeight: FontWeight.w800,
                                color: AppTheme.colorLegible(p.primary, [
                                  p.tabTrack,
                                ]),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          PictogramaImagen(
            url: tarea.pictogramas.isNotEmpty
                ? tarea.pictogramas.first.urlResuelta
                : null,
            id: tarea.pictogramaId,
            consulta: tarea.nombre,
            size: context.medida(soloPicto ? 72 : 64),
            iconoReserva: Icons.event_note_outlined,
          ),
          if (soloPicto) ...[
            const SizedBox(width: 12),
            _BotonEscuchar(
              onTap: () => vm.readAloud(
                '${tarea.nombre}, ${TramoHorarioPictograma.textoHablado(tarea.horaInicio, tarea.horaFinal)}',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: TramoHorarioPictograma(
                  horaInicio: tarea.horaInicio,
                  horaFinal: tarea.horaFinal,
                  tamano: context.medida(48),
                  onTap: () => vm.readAloud(
                    TramoHorarioPictograma.textoHablado(
                      tarea.horaInicio,
                      tarea.horaFinal,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
          ] else ...[
            const SizedBox(width: 14),
            Expanded(
              flex: 3,
              child: Text(
                tarea.nombre,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: context.letra(Letra.titulo),
                  fontWeight: FontWeight.w800,
                  color: p.textDark,
                ),
              ),
            ),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${Tarea.hhmm(tarea.horaInicio)} - ${Tarea.hhmm(tarea.horaFinal)}',
                  style: TextStyle(
                    fontSize: context.letra(Letra.normal),
                    fontWeight: FontWeight.w800,
                    color: p.primary,
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(width: 4),
          BotonFavorita(tarea: tarea, vm: vm),
          if (vm.esCompletada(tarea)) ...[
            const SizedBox(width: 12),
            Icon(Icons.check_circle, color: p.green, size: context.medida(40)),
          ],
        ],
      ),
    );
  }
}

/// Un paso: número y dibujo arriba, el texto en medio y el botón abajo.
class _PasoCard extends StatelessWidget {
  const _PasoCard({
    super.key,
    required this.paso,
    required this.numero,
    required this.hecho,
    required this.toca,
    required this.onMarcar,
    required this.onDesmarcar,
    this.onEscuchar,
  });

  final Paso paso;
  final int numero;
  final bool hecho;
  final bool toca;
  final VoidCallback onMarcar;
  final VoidCallback? onDesmarcar;
  final VoidCallback? onEscuchar;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final soloPicto = context.soloPictogramas;
    final bloqueado = !hecho && !toca;

    return Semantics(
      label:
          'Paso $numero: ${paso.descripcion}. '
          '${hecho ? 'Hecho' : (toca ? 'Es el que toca' : 'Todavía no')}',
      child: Opacity(
        opacity: bloqueado ? 0.45 : 1,
        child: Container(
          padding: EdgeInsets.all(toca ? 12 - 2.5 : 12),
          decoration: BoxDecoration(
            color: hecho ? p.greenSoft : (toca ? p.cardTint : p.background),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: hecho ? p.green : (toca ? p.primary : p.divider),
              width: toca ? 4 : 1.5,
            ),
          ),
          child: LayoutBuilder(
            builder: (context, c) {
              final picto = soloPicto
                  ? math.min(c.maxWidth * 0.78, c.maxHeight * 0.52)
                  : math.min(c.maxWidth * 0.62, c.maxHeight * 0.38);
              final altoBoton = context.medida(84);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: context.medida(20),
                        backgroundColor: hecho ? p.green : p.primary,
                        child: Text(
                          '$numero',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: context.letra(Letra.detalle),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (soloPicto && onEscuchar != null)
                        Semantics(
                          container: true,
                          button: true,
                          onTap: onEscuchar,
                          label: 'Escuchar paso $numero',
                          excludeSemantics: true,
                          child: Material(
                            color: p.green,
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: onEscuchar,
                              child: const SizedBox(
                                width: 48,
                                height: 48,
                                child: Icon(
                                  Icons.volume_up_rounded,
                                  color: Colors.white,
                                  size: 28,
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (bloqueado) ...[
                        if (soloPicto && onEscuchar != null)
                          const SizedBox(width: 6),
                        Icon(
                          Icons.lock_outline,
                          size: context.medida(30),
                          color: p.textSoft,
                        ),
                      ],
                    ],
                  ),
                  if (soloPicto)
                    Expanded(
                      child: Center(
                        child: PictogramaImagen(
                          id: paso.pictogramaId,
                          consulta: paso.descripcion,
                          size: picto,
                          iconoReserva: Icons.checklist,
                          opacidad: hecho ? 0.6 : 1,
                        ),
                      ),
                    )
                  else ...[
                    Center(
                      child: PictogramaImagen(
                        id: paso.pictogramaId,
                        consulta: paso.descripcion,
                        size: picto,
                        iconoReserva: Icons.checklist,
                        opacidad: hecho ? 0.6 : 1,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.topCenter,
                        child: SizedBox(
                          width: c.maxWidth,
                          child: Text(
                            paso.descripcion,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: context.letra(Letra.destacado),
                              fontWeight: FontWeight.w800,
                              height: 1.1,
                              color: hecho ? p.textSoft : p.textDark,
                              decoration: hecho
                                  ? TextDecoration.lineThrough
                                  : TextDecoration.none,
                              decorationThickness: 3,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  _boton(context, altoBoton),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _boton(BuildContext context, double alto) {
    final p = context.palette;
    final onTap = hecho ? onDesmarcar : (toca ? onMarcar : null);
    return Semantics(
      onTap: onTap,
      container: true,
      button: true,
      enabled: onTap != null,
      label: hecho
          ? (onDesmarcar != null ? 'Desmarcar paso' : 'Paso hecho')
          : (toca ? 'Marcar paso como hecho' : 'Todavía no'),
      excludeSemantics: true,
      child: Material(
        color: hecho ? p.green : (toca ? p.checkEmpty : p.divider),
        borderRadius: BorderRadius.circular(alto),
        child: InkWell(
          borderRadius: BorderRadius.circular(alto),
          onTap: onTap,
          child: SizedBox(
            height: alto,
            child: Icon(
              hecho || toca ? Icons.check_rounded : Icons.lock_outline,
              size: alto * 0.7,
              color: hecho ? Colors.white : p.surface,
            ),
          ),
        ),
      ),
    );
  }
}

/// El último "paso": terminar la tarea.
class _FinalCard extends StatelessWidget {
  const _FinalCard({
    required this.hecha,
    required this.toca,
    required this.onTerminar,
  });

  final bool hecha;
  final bool toca;
  final VoidCallback onTerminar;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final soloPicto = context.soloPictogramas;
    final bloqueada = !hecha && !toca;
    final altoBoton = context.medida(84);

    return Opacity(
      opacity: bloqueada ? 0.45 : 1,
      child: Container(
        padding: EdgeInsets.all(toca ? 12 - 2.5 : 12),
        decoration: BoxDecoration(
          color: hecha ? p.greenSoft : (toca ? p.cardTint : p.background),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: hecha ? p.green : (toca ? p.primary : p.divider),
            width: toca ? 4 : 1.5,
          ),
        ),
        child: LayoutBuilder(
          builder: (context, c) {
            final icono = soloPicto
                ? math.min(c.maxWidth * 0.68, c.maxHeight * 0.50)
                : math.min(
                    c.maxWidth * 0.50,
                    c.maxHeight * (hecha ? 0.28 : 0.38),
                  );
            // El botón cede si la tarjeta es baja, para no salirse
            final alto = math.min(altoBoton, c.maxHeight * 0.3);
            final candado = math.min(context.medida(30), c.maxHeight * 0.1);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Spacer(),
                    if (bloqueada)
                      Icon(
                        Icons.lock_outline,
                        size: candado,
                        color: p.textSoft,
                      ),
                  ],
                ),
                if (soloPicto)
                  Expanded(
                    child: Center(
                      child: Icon(
                        Icons.emoji_events_rounded,
                        size: icono,
                        color: bloqueada ? p.textSoft : p.amber,
                      ),
                    ),
                  )
                else ...[
                  Icon(
                    Icons.emoji_events_rounded,
                    size: icono,
                    color: bloqueada ? p.textSoft : p.amber,
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.topCenter,
                      child: SizedBox(
                        width: c.maxWidth,
                        child: Text(
                          hecha ? '¡Tarea hecha!' : '¡Terminé!',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: context.letra(Letra.destacado),
                            fontWeight: FontWeight.w800,
                            color: p.textDark,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Semantics(
                  onTap: toca ? onTerminar : null,
                  container: true,
                  button: true,
                  enabled: toca,
                  label: hecha
                      ? 'Tarea hecha'
                      : (toca ? 'Terminar la tarea' : 'Todavía no'),
                  excludeSemantics: true,
                  child: Material(
                    color: hecha ? p.green : (toca ? p.checkEmpty : p.divider),
                    borderRadius: BorderRadius.circular(alto),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(alto),
                      onTap: toca ? onTerminar : null,
                      child: SizedBox(
                        height: alto,
                        child: Icon(
                          hecha || toca
                              ? Icons.check_rounded
                              : Icons.lock_outline,
                          size: alto * 0.7,
                          color: hecha ? Colors.white : p.surface,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _BotonEscuchar extends StatelessWidget {
  const _BotonEscuchar({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      container: true,
      onTap: onTap,
      button: true,
      label: 'Escuchar el paso que toca',
      excludeSemantics: true,
      child: Material(
        color: p.green,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: context.medida(58),
            height: context.medida(58),
            child: Icon(
              Icons.volume_up_rounded,
              color: Colors.white,
              size: context.medida(34),
            ),
          ),
        ),
      ),
    );
  }
}
