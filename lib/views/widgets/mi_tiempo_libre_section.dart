import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../models/tarea.dart';
import '../../models/usuario.dart';
import '../../viewmodels/agenda_view_model.dart';
import '../../viewmodels/auth_view_model.dart';
import 'invitar_amigos_dialog.dart';
import 'pictograma_imagen.dart';
import 'routine_section.dart';
import 'tarea_ocio_dialog.dart';

/// HU 37.1: espacio accesible del alumno para crear y gestionar actividades
/// autónomas fuera del horario escolar ("Mi tiempo libre").
class MiTiempoLibreSection extends StatefulWidget {
  const MiTiempoLibreSection({super.key});

  @override
  State<MiTiempoLibreSection> createState() => _MiTiempoLibreSectionState();
}

class _MiTiempoLibreSectionState extends State<MiTiempoLibreSection> {
  static const _separacion = 12.0;

  late DateTime _diaSeleccionado;
  int _pagina = 0;

  @override
  void initState() {
    super.initState();
    _diaSeleccionado = context.read<AgendaViewModel>().hoy;
  }

  bool _mismoDia(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Usuario? _usuarioActual(BuildContext context) {
    try {
      return context.watch<AuthViewModel>().usuario;
    } on ProviderNotFoundException {
      return null;
    }
  }

  void _cambiarDia(int delta, AgendaViewModel vm) {
    final nuevo = DateTime(
      _diaSeleccionado.year,
      _diaSeleccionado.month,
      _diaSeleccionado.day + delta,
    );
    if (nuevo.isBefore(vm.hoy)) return;
    setState(() {
      _diaSeleccionado = nuevo;
      _pagina = 0;
    });
  }

  void _irA(int pagina) => setState(() => _pagina = pagina);

  String _etiquetaDia(DateTime d, DateTime hoy) {
    const dias = [
      'Lunes',
      'Martes',
      'Miércoles',
      'Jueves',
      'Viernes',
      'Sábado',
      'Domingo',
    ];
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    final prefijo = _mismoDia(d, hoy) ? 'Hoy · ' : '';
    return '$prefijo${dias[d.weekday - 1]} $dd/$mm';
  }

  Future<void> _confirmarBorrado(AgendaViewModel vm, Tarea tarea) async {
    final p = context.palette;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          'Borrar actividad',
          style: TextStyle(
            fontSize: context.letra(Letra.destacado),
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          '¿Seguro que quieres borrar «${tarea.nombre}» de Mi tiempo libre?',
          style: TextStyle(fontSize: context.letra(Letra.normal)),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancelar',
              style: TextStyle(fontSize: context.letra(Letra.normal)),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Sí, borrar',
              style: TextStyle(
                fontSize: context.letra(Letra.normal),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmar != true || !mounted) return;
    final ok = await vm.eliminarTareaOcio(tarea.id);
    if (ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Actividad borrada.',
            style: TextStyle(fontSize: context.letra(Letra.detalle)),
          ),
          backgroundColor: p.primary,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AgendaViewModel>();
    final usuario = _usuarioActual(context);
    final p = context.palette;
    final actividades = vm.tareasOcioDe(_diaSeleccionado);
    final esHoy = _mismoDia(_diaSeleccionado, vm.hoy);

    final principal = Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Cabecera del módulo de tiempo libre y selector de día
            Row(
              children: [
                PictogramaImagen(
                  consulta: 'parque',
                  size: context.medida(62),
                  iconoReserva: Icons.park_outlined,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Mi tiempo libre',
                        style: TextStyle(
                          fontSize: context.letra(Letra.destacado),
                          fontWeight: FontWeight.w800,
                          color: p.textDark,
                        ),
                      ),
                      Text(
                        'Actividades fuera del horario escolar',
                        style: TextStyle(
                          fontSize: context.letra(Letra.detalle),
                          color: p.textSoft,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  decoration: BoxDecoration(
                    color: p.tabTrack,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Día anterior',
                        iconSize: context.medida(30),
                        onPressed: esHoy ? null : () => _cambiarDia(-1, vm),
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.calendar_today,
                              size: context.medida(22),
                              color: p.primary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _etiquetaDia(_diaSeleccionado, vm.hoy),
                              style: TextStyle(
                                fontSize: context.letra(Letra.detalle),
                                fontWeight: FontWeight.w800,
                                color: p.textDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Día siguiente',
                        iconSize: context.medida(30),
                        onPressed: () => _cambiarDia(1, vm),
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Expanded(
              child: actividades.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PictogramaImagen(
                            consulta: 'tiempo libre',
                            size: context.medida(110),
                            iconoReserva: Icons.sports_esports_outlined,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'No tienes actividades de tiempo libre para este día.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: context.letra(Letra.normal),
                              fontWeight: FontWeight.w700,
                              color: p.textSoft,
                            ),
                          ),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: () => mostrarTareaOcio(
                              context,
                              vm: vm,
                              diaInicial: _diaSeleccionado,
                            ),
                            icon: Icon(
                              Icons.add_rounded,
                              size: context.medida(28),
                            ),
                            label: Text(
                              'Crear mi primera actividad',
                              style: TextStyle(
                                fontSize: context.letra(Letra.normal),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: p.primary,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 22,
                                vertical: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : LayoutBuilder(
                      builder: (context, c) {
                        final anchoMinimo = context.medida(280);
                        final porPagina =
                            ((c.maxWidth + _separacion) /
                                    (anchoMinimo + _separacion))
                                .floor()
                                .clamp(1, 3);
                        final paginas = (actividades.length / porPagina).ceil();
                        final pagina = _pagina.clamp(0, paginas - 1);
                        final inicio = pagina * porPagina;
                        final visibles = actividades.sublist(
                          inicio,
                          math.min(inicio + porPagina, actividades.length),
                        );

                        return GestureDetector(
                          onHorizontalDragEnd: (d) {
                            final v = d.primaryVelocity ?? 0;
                            if (v < -200 && pagina < paginas - 1) {
                              _irA(pagina + 1);
                            }
                            if (v > 200 && pagina > 0) _irA(pagina - 1);
                          },
                          child: Column(
                            children: [
                              Expanded(
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    for (var i = 0; i < porPagina; i++) ...[
                                      if (i > 0)
                                        const SizedBox(width: _separacion),
                                      Expanded(
                                        child: i < visibles.length
                                            ? _buildTarjeta(
                                                visibles[i],
                                                vm,
                                                usuario,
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
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      FlechaPagina(
                                        icono: Icons.chevron_left,
                                        etiqueta: 'Actividades anteriores',
                                        onTap: pagina > 0
                                            ? () => _irA(pagina - 1)
                                            : null,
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
                                        etiqueta: 'Actividades siguientes',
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
                    ),
            ),
          ],
        ),
      ),
    );

    final columna = SizedBox(
      width: context.medida(190),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _BotonAccionOcio(
              icono: Icons.add_rounded,
              texto: 'Nueva actividad',
              fondo: p.badge,
              colorIcono: p.primary,
              onTap: () => mostrarTareaOcio(
                context,
                vm: vm,
                diaInicial: _diaSeleccionado,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _BotonAccionOcio(
              icono: Icons.calendar_today,
              texto: 'Ver en agenda',
              fondo: p.cardTint,
              colorIcono: p.greenDark,
              onTap: () => vm.abrirAgendaEnOcio(_diaSeleccionado),
            ),
          ),
        ],
      ),
    );

    final izquierda = AjustesMotricidadScope.of(context).botonesIzquierda;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: izquierda
          ? [columna, const SizedBox(width: 12), principal]
          : [principal, const SizedBox(width: 12), columna],
    );
  }
  Widget _buildTarjeta(
    Tarea t,
    AgendaViewModel vm,
    Usuario? usuario,
  ) {
    final propia = t.esPropiaDeOcio(vm.alumnoId);
    return _TarjetaOcio(
      tarea: t,
      propia: propia,
      onEscuchar: () => vm.readAloud(
        '${t.nombre}, de ${Tarea.hhmm(t.horaInicio)} a ${Tarea.hhmm(t.horaFinal)}.'
        '${t.descripcion.isEmpty ? '' : ' ${t.descripcion}'}',
      ),
      onInvitar: (propia && usuario != null)
          ? () => mostrarInvitarAmigos(
                context,
                vm: vm,
                emisor: usuario,
                tarea: t,
              )
          : null,
      onEditar: propia
          ? () => mostrarTareaOcio(context, vm: vm, tareaExistente: t)
          : null,
      onBorrar: propia ? () => _confirmarBorrado(vm, t) : null,
    );
  }
}

class _TarjetaOcio extends StatelessWidget {
  const _TarjetaOcio({
    required this.tarea,
    required this.propia,
    required this.onEscuchar,
    this.onInvitar,
    this.onEditar,
    this.onBorrar,
  });

  final Tarea tarea;
  final bool propia;
  final VoidCallback onEscuchar;
  final VoidCallback? onInvitar;
  final VoidCallback? onEditar;
  final VoidCallback? onBorrar;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final url = tarea.pictogramas.isNotEmpty
        ? tarea.pictogramas.first.urlResuelta
        : null;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.cardTint,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.divider, width: 1.5),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 4,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: p.primary,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${Tarea.hhmm(tarea.horaInicio)} - ${Tarea.hhmm(tarea.horaFinal)}',
                  style: TextStyle(
                    fontSize: context.letra(Letra.detalle),
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              if (!propia)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: p.badge,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.people_outline_rounded,
                        size: context.medida(18),
                        color: p.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Plan compartido',
                        style: TextStyle(
                          fontSize: context.letra(Letra.detalle),
                          fontWeight: FontWeight.w700,
                          color: p.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              if (tarea.invitadosIds.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: p.greenSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.group_outlined,
                        size: context.medida(18),
                        color: p.greenDark,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${tarea.invitadosIds.length} '
                        '${tarea.invitadosIds.length == 1 ? 'invitado' : 'invitados'}',
                        style: TextStyle(
                          fontSize: context.letra(Letra.detalle),
                          fontWeight: FontWeight.w700,
                          color: p.greenDark,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: PictogramaImagen(
                url: url,
                id: tarea.pictogramaId,
                consulta: tarea.nombre,
                size: context.medida(110),
                iconoReserva: Icons.park_outlined,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            tarea.nombre,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: context.letra(Letra.destacado),
              fontWeight: FontWeight.w800,
              color: p.textDark,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              Tooltip(
                message: 'Escuchar',
                child: FilledButton.icon(
                  onPressed: onEscuchar,
                  style: FilledButton.styleFrom(
                    backgroundColor: p.green,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                  icon: const Icon(Icons.volume_up_rounded),
                  label: Text(
                    'Escuchar',
                    style: TextStyle(fontSize: context.letra(Letra.detalle)),
                  ),
                ),
              ),
              if (propia && onInvitar != null)
                OutlinedButton.icon(
                  onPressed: onInvitar,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                  ),
                  icon: const Icon(Icons.group_add_outlined),
                  label: Text(
                    'Invitar amigos',
                    style: TextStyle(fontSize: context.letra(Letra.detalle)),
                  ),
                ),
              if (propia && onEditar != null)
                OutlinedButton.icon(
                  onPressed: onEditar,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                  ),
                  icon: const Icon(Icons.edit_outlined),
                  label: Text(
                    'Editar',
                    style: TextStyle(fontSize: context.letra(Letra.detalle)),
                  ),
                ),
              if (propia && onBorrar != null)
                OutlinedButton.icon(
                  onPressed: onBorrar,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red.shade700,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                  ),
                  icon: const Icon(Icons.delete_outline),
                  label: Text(
                    'Borrar',
                    style: TextStyle(fontSize: context.letra(Letra.detalle)),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BotonAccionOcio extends StatelessWidget {
  const _BotonAccionOcio({
    required this.icono,
    required this.texto,
    required this.fondo,
    required this.colorIcono,
    required this.onTap,
  });

  final IconData icono;
  final String texto;
  final Color fondo;
  final Color colorIcono;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      label: texto,
      excludeSemantics: true,
      child: Material(
        color: fondo,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Container(
                    width: context.medida(64),
                    height: context.medida(64),
                    decoration: BoxDecoration(
                      color: colorIcono,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      icono,
                      color: Colors.white,
                      size: context.medida(42),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  texto,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: TextStyle(
                    fontSize: context.letra(Letra.detalle),
                    fontWeight: FontWeight.w800,
                    color: p.textDark,
                    height: 1.1,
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
