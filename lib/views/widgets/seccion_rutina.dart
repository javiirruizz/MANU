import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../models/franja_dia.dart';
import '../../models/tarea.dart';
import '../../models/usuario.dart';
import '../../viewmodels/agenda_view_model.dart';
import '../../viewmodels/auth_view_model.dart';
import 'barra_progreso_tarea.dart';
import '../alumno/mi_tiempo_libre_page.dart';
import '../tarea_detalle_page.dart';
import '../valoracion_tarea_page.dart';
import 'crear_tarea_dialog.dart';
import 'hora_pictograma.dart';
import 'seccion_menu.dart';
import 'pictograma_imagen.dart';
import 'propuesta_plan_b_dialog.dart';
import 'reproductor_audio.dart';
import 'reproductor_video.dart';
import 'tarea_ocio_dialog.dart';
import 'valoracion_dialog.dart';

/// Horario del día: es la parte principal de la pantalla.
class SeccionRutina extends StatefulWidget {
  const SeccionRutina({super.key});

  @override
  State<SeccionRutina> createState() => _SeccionRutinaState();
}

class _SeccionRutinaState extends State<SeccionRutina> {
  static const _separacion = 12.0;

  static const _vacios = {
    FiltroTareas.todas: 'Hoy no tienes tareas.',
    FiltroTareas.actuales: 'Ahora no tienes ninguna tarea.',
    FiltroTareas.pendientes: '¡No te queda nada pendiente!',
    FiltroTareas.completadas: 'Todavía no has completado ninguna tarea.',
  };

  int _pagina = 0;

  /// Tarea abierta (con sus pasos) dentro del recuadro, o null.
  String? _abierta;

  /// Por la tarde: se están viendo los amigos en vez de las actividades.
  bool _verAmigos = false;

  /// Por la tarde: plan de tiempo libre abierto en la caja (con sus opciones).
  String? _planAbierto;

  /// Filtro y franja (mañana o tarde) para los que ya se ha saltado a la
  /// página de la tarea actual.
  String? _filtroColocado;

  void _colocar(List<Tarea> tareas, AgendaViewModel vm, int porPagina) {
    final clave = '${vm.filtro.name}-${vm.franja.name}';
    if (_filtroColocado == clave || tareas.isEmpty) return;
    _filtroColocado = clave;
    var i = tareas.indexWhere(vm.esActual);
    if (i == -1) i = tareas.indexWhere(vm.esProxima);
    _pagina = i == -1 ? 0 : i ~/ porPagina;
  }

  void _irA(int pagina) => setState(() => _pagina = pagina);

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AgendaViewModel>();
    final usuario = context.watch<AuthViewModel>().usuario;
    final p = context.palette;

    // 1. Si llega una propuesta de Plan B para este alumno (HU 27), mostrar aviso
    final tareaPropuesta = vm.tareaConPropuestaPlanB;
    if (tareaPropuesta != null && vm.debeMostrarModalPlanB(tareaPropuesta)) {
      final propuesta = tareaPropuesta.propuestaPlanBPara(vm.alumnoId)!;
      vm.marcarModalPlanBMostrado(tareaPropuesta);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        mostrarPropuestaPlanBDialog(
          context,
          vm: vm,
          tarea: tareaPropuesta,
          propuesta: propuesta,
        );
      });
    }

    // 2. Tras aceptar un Plan B, abrir/colocar la nueva actividad en pantalla
    final aceptadaId = vm.consumirTareaPlanBAceptada();
    if (aceptadaId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final tAceptada = vm.tareaPorId(aceptadaId);
        setState(() {
          _filtroColocado = null;
          if (tAceptada != null && tAceptada.tienePasos) {
            _abierta = aceptadaId;
          } else {
            _abierta = null;
          }
        });
      });
    }

    // 3. Avisos de guardado
    final aviso = vm.consumirAviso();
    if (aviso != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              aviso,
              style: TextStyle(fontSize: context.letra(Letra.detalle)),
            ),
            backgroundColor: Colors.red.shade700,
            duration: const Duration(seconds: 5),
          ),
        );
      });
    }

    // La tarde del alumno con acceso es su tiempo libre: sus actividades
    // salen como tarjetas y a la derecha están sus botones (y sus amigos)
    final tardeLibre =
        usuario != null &&
        vm.tiempoLibreHabilitado &&
        vm.franja == FranjaDia.tarde;
    final verAmigos = tardeLibre && _verAmigos && _abierta == null;
    final planAbierto = tardeLibre && _planAbierto != null
        ? vm.tareaPorId(_planAbierto!)
        : null;

    final puedeCrear =
        usuario != null &&
        usuario.tieneAgenda &&
        usuario.tienePermiso(PermisoUsuario.crearTareasPropias);

    final principal = Expanded(
      child: planAbierto != null && !verAmigos
          ? PlanAbierto(
              key: ValueKey('plan-${planAbierto.id}'),
              yo: usuario!,
              plan: planAbierto,
              tareas: vm.tareaRepository,
              tareasDelDia: vm.tasks,
              hecha: vm.esCompletada(planAbierto),
              onCambiarHecha: () => vm.toggleTask(planAbierto.id),
              onCerrar: () => setState(() => _planAbierto = null),
            )
          : verAmigos
          ? MiTiempoLibrePage(
              key: ValueKey('amigos-${usuario.id}'),
              yo: usuario,
              tareas: vm.tareaRepository,
              incrustada: true,
              soloAmigos: true,
            )
          : _abierta != null
          ? TareaDetalle(
              key: ValueKey(_abierta),
              tareaId: _abierta!,
              onCerrar: () => setState(() => _abierta = null),
            )
          : Container(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(20),
              ),
              child: _contenido(vm, context),
            ),
    );

    final columna = SizedBox(
      width: context.medida(190),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (puedeCrear || tardeLibre) ...[
            Expanded(
              child: _BotonLateral(
                icono: Icons.add_rounded,
                pictograma: 'actividad',
                texto: tardeLibre ? 'Nueva actividad' : 'Nueva tarea',
                fondo: p.badge,
                onTap: () => tardeLibre
                    ? mostrarTareaOcio(context, vm: vm, diaInicial: vm.hoy)
                    : mostrarCrearTarea(
                        context,
                        alumno: usuario,
                        favoritas: vm.favoritas,
                      ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Expanded(
            child: tardeLibre
                ? _BotonLateral(
                    icono: Icons.groups_rounded,
                    pictograma: 'amigos',
                    texto: 'Mis amigos',
                    fondo: _verAmigos ? p.orangeSoft : const Color(0xFFFFE9C7),
                    colorIcono: p.orange,
                    seleccionado: _verAmigos,
                    onTap: () => setState(() {
                      _verAmigos = !_verAmigos;
                      _planAbierto = null;
                      _abierta = null;
                    }),
                  )
                : _BotonLateral(
                    icono: Icons.restaurant,
                    pictograma: 'comedor',
                    texto: 'Menú del comedor',
                    fondo: const Color(0xFFFFE9C7),
                    onTap: () => mostrarMenuComedor(context),
                  ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _BotonLateral(
              icono: Icons.check_rounded,
              // 5584: el tick verde de ARASAAC
              pictograma: '5584',
              texto: 'Día completado',
              fondo: vm.dayCompleted ? p.greenSoft : p.cardTint,
              colorIcono: p.green,
              onTap: () => mostrarValoracionDia(context, vm: vm),
            ),
          ),
        ],
      ),
    );

    // El alumno puede querer los botones del lado que mejor alcanza
    final izquierda = AjustesMotricidadScope.of(context).botonesIzquierda;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: izquierda
          ? [columna, const SizedBox(width: 12), principal]
          : [principal, const SizedBox(width: 12), columna],
    );
  }

  Widget _contenido(AgendaViewModel vm, BuildContext context) {
    final p = context.palette;
    if (vm.error != null && vm.totalCount == 0) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              vm.error!,
              style: TextStyle(
                fontSize: context.letra(Letra.normal),
                color: p.textSoft,
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: vm.clearError,
              child: Text(
                'Reintentar',
                style: TextStyle(fontSize: context.letra(Letra.normal)),
              ),
            ),
          ],
        ),
      );
    }

    final tareas = vm.tasks;
    final soloPicto = context.soloPictogramas;
    if (tareas.isEmpty) {
      final esTiempoLibre =
          vm.tiempoLibreHabilitado && vm.franja == FranjaDia.tarde;
      final mensajeVacio = esTiempoLibre
          ? 'Esta tarde es tu tiempo libre.\nPulsa «Nueva actividad» para apuntar un plan.'
          : _vacios[vm.filtro]!;
      if (soloPicto) {
        return Center(
          child: Semantics(
            label: mensajeVacio,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PictogramaImagen(
                  consulta: esTiempoLibre ? 'jugar' : 'descansar',
                  size: context.medida(130),
                  iconoReserva: Icons.wb_sunny_outlined,
                  decorativa: true,
                ),
                const SizedBox(height: 16),
                _BotonEscuchar(onTap: () => vm.readAloud(mensajeVacio)),
              ],
            ),
          ),
        );
      }
      return Center(
        child: Text(
          mensajeVacio,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: context.letra(Letra.normal),
            color: p.textSoft,
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, c) {
        final anchoMinimo = context.medida(260);
        final porPagina =
            ((c.maxWidth + _separacion) / (anchoMinimo + _separacion))
                .floor()
                .clamp(1, 4);
        final paginas = (tareas.length / porPagina).ceil();
        final altoNavegacion = context.medida(60);

        _colocar(tareas, vm, porPagina);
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
                            ? _tarjeta(vm, visibles[i], inicio + i)
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: altoNavegacion,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FlechaPagina(
                      icono: Icons.chevron_left,
                      etiqueta: 'Tareas anteriores',
                      onTap: pagina > 0 ? () => _irA(pagina - 1) : null,
                    ),
                    // Con letra o botones muy grandes se encoge lo justo
                    // para caber, en vez de salirse
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PuntosPagina(
                              total: paginas,
                              actual: pagina,
                              onTap: _irA,
                            ),
                            if (!soloPicto) ...[
                              const SizedBox(width: 16),
                              Text(
                                '${vm.completedCount} de ${vm.totalCount} hechas',
                                style: TextStyle(
                                  fontSize: context.letra(Letra.detalle),
                                  fontWeight: FontWeight.w700,
                                  color: p.textSoft,
                                ),
                              ),
                            ],
                            const SizedBox(width: 16),
                            _BotonEscuchar(
                              onTap: () =>
                                  vm.readAloud(_textoParaLeer(vm, visibles)),
                            ),
                          ],
                        ),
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
          ),
        );
      },
    );
  }

  static String _textoParaLeer(AgendaViewModel vm, List<Tarea> visibles) {
    String hora(DateTime d) =>
        '${d.hour}${d.minute == 0 ? '' : ' y ${d.minute}'}';
    final partes = [
      for (final t in visibles)
        '${t.nombre}, de ${hora(t.horaInicio)} a ${hora(t.horaFinal)}'
            '${vm.esCompletada(t) ? ', ya está hecha' : ''}'
            '${vm.esActual(t) ? ', es la tarea de ahora' : ''}.',
    ];
    final quedan = vm.totalCount - vm.completedCount;
    return '${partes.join(' ')} Te quedan $quedan tareas por hacer hoy.';
  }

  /// HU 40: en una actividad de ocio, "hecha" abre la pantalla para decir cómo
  /// se ha sentido (que además la deja hecha). En el resto, solo la marca.
  void _alPulsarHecha(AgendaViewModel vm, Tarea t) {
    if (vm.debePedirValoracion(t)) {
      abrirValoracionTarea(context, vm: vm, tarea: t);
    } else {
      vm.toggleTask(t.id);
    }
  }

  Widget _tarjeta(AgendaViewModel vm, Tarea t, int indice) {
    // Plan de la tarde de tiempo libre: sin pasos ni valoración; al pulsarlo
    // salen sus opciones (hecho, invitar, cambiar, borrar)
    final yo = context.read<AuthViewModel>().usuario;
    final esPlan =
        yo != null &&
        vm.tiempoLibreHabilitado &&
        vm.franja == FranjaDia.tarde &&
        t.esDeTiempoLibre;
    final esPlanBAceptado = t.tienePlanBAceptadoPara(vm.alumnoId);
    final tienePropuestaPendiente = t.tienePlanBPropuestoPara(vm.alumnoId);

    return TarjetaTarea(
      key: ValueKey('${t.id}_${esPlanBAceptado ? 'planb' : 'orig'}'),
      tarea: t,
      indice: indice,
      actual: vm.esActual(t),
      completada: vm.esCompletada(t),
      esPlanBActivo: esPlanBAceptado,
      // El lugar solo se enseña en las actividades de ocio (HU 39)
      lugar: t.esDeOcioPara(vm.alumnoId) && t.lugar != Tarea.aulaTiempoLibre
          ? t.lugar
          : null,
      onEscuchar: () => vm.readAloud(
        '${t.nombre}, ${TramoHorarioPictograma.textoHablado(t.horaInicio, t.horaFinal)}',
      ),
      onToggle: vm.esCerradaAutomaticamente(t)
          ? null
          : esPlan
          ? () => vm.toggleTask(t.id)
          : () => _alPulsarHecha(vm, t),
      pasosHechos: esPlan ? 0 : t.numPasosHechos(vm.alumnoId),
      onAbrir: esPlan
          ? () => setState(() {
              _planAbierto = t.id;
              _verAmigos = false;
            })
          : tienePropuestaPendiente
          ? () => mostrarPropuestaPlanBDialog(
              context,
              vm: vm,
              tarea: t,
              propuesta: t.propuestaPlanBPara(vm.alumnoId)!,
            )
          : () => setState(() => _abierta = t.id),
    );
  }
}

class _BotonLateral extends StatelessWidget {
  const _BotonLateral({
    required this.icono,
    this.pictograma,
    required this.texto,
    required this.fondo,
    required this.onTap,
    this.colorIcono,
    this.seleccionado = false,
  });

  final IconData icono;
  final String? pictograma;
  final String texto;
  final Color fondo;
  final Color? colorIcono;
  final VoidCallback onTap;

  /// Marcado (más sombreado y con borde) mientras se está en esa parte.
  final bool seleccionado;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final soloPicto = context.soloPictogramas;
    final ladoVisual = context.medida(soloPicto ? 84 : 64);
    final radioIcono = context.medida(soloPicto ? 56 : 46);

    return Semantics(
      container: true,
      onTap: onTap,
      button: true,
      selected: seleccionado,
      label: texto,
      excludeSemantics: true,
      child: Material(
        color: fondo,
        elevation: seleccionado ? 6 : 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: seleccionado
              ? BorderSide(color: p.orange, width: 4)
              : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: SizedBox(
            height: double.infinity,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // El dibujo es lo que cede si no cabe: así el botón nunca
                  // se sale, aunque se elijan los botones muy grandes
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: pictograma != null
                          ? PictogramaImagen(
                              // Un número es el id de ARASAAC; si no, se busca por palabra
                              id: int.tryParse(pictograma!) != null
                                  ? pictograma
                                  : null,
                              consulta: int.tryParse(pictograma!) == null
                                  ? pictograma
                                  : null,
                              size: ladoVisual,
                              iconoReserva: icono,
                            )
                          : Container(
                              width: ladoVisual,
                              height: ladoVisual,
                              decoration: BoxDecoration(
                                color: colorIcono ?? p.primary,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                icono,
                                color: Colors.white,
                                size: radioIcono,
                              ),
                            ),
                    ),
                  ),
                  if (!soloPicto) ...[
                    const SizedBox(height: 6),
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
                ],
              ),
            ),
          ),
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
      label: 'Escuchar mis tareas',
      excludeSemantics: true,
      child: Tooltip(
        message: 'Escuchar',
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
      ),
    );
  }
}

class FlechaPagina extends StatelessWidget {
  const FlechaPagina({
    super.key,
    required this.icono,
    required this.etiqueta,
    this.onTap,
  });

  final IconData icono;
  final String etiqueta;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final activa = onTap != null;
    return Semantics(
      container: true,
      onTap: onTap,
      button: true,
      enabled: activa,
      label: etiqueta,
      excludeSemantics: true,
      child: Material(
        color: p.tabTrack,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: SizedBox(
            width: context.medida(110),
            child: Icon(
              icono,
              size: context.medida(48),
              color: activa ? p.primary : p.textSoft.withValues(alpha: 0.35),
            ),
          ),
        ),
      ),
    );
  }
}

class PuntosPagina extends StatelessWidget {
  const PuntosPagina({
    super.key,
    required this.total,
    required this.actual,
    required this.onTap,
  });

  final int total;
  final int actual;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final lado = context.medida(16);
    // Los puntos sin elegir también se distinguen del fondo (3:1)
    final inactivo = AppTheme.colorLegible(p.divider, [p.surface], minimo: 3);
    // Si hay muchas páginas, la fila se encoge en vez de salirse
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < total; i++)
            Semantics(
              onTap: () => onTap(i),
              container: true,
              button: true,
              selected: i == actual,
              label: 'Página ${i + 1} de $total',
              excludeSemantics: true,
              child: GestureDetector(
                onTap: () => onTap(i),
                behavior: HitTestBehavior.opaque,
                // Zona pulsable de 48 px aunque el punto se vea pequeño
                child: SizedBox(
                  width: (i == actual ? lado * 2.2 : lado) < 38
                      ? 48
                      : (i == actual ? lado * 2.2 : lado) + 10,
                  height: 48,
                  child: Center(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: i == actual ? lado * 2.2 : lado,
                      height: lado,
                      decoration: BoxDecoration(
                        color: i == actual ? p.primary : inactivo,
                        borderRadius: BorderRadius.circular(lado),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Una tarea en vertical: dibujo arriba, hora y nombre en el centro y el
/// botón de "hecha" abajo.
class TarjetaTarea extends StatelessWidget {
  const TarjetaTarea({
    super.key,
    required this.tarea,
    required this.indice,
    required this.actual,
    required this.completada,
    required this.onToggle,
    this.mostrarBotonHecha = true,
    this.pasosHechos = 0,
    this.onAbrir,
    this.esPlanBActivo = false,
    this.lugar,
    this.onEscuchar,
  });

  final Tarea tarea;
  final int indice;
  final bool actual;
  final bool completada;
  final VoidCallback? onToggle;
  final int pasosHechos;
  final VoidCallback? onAbrir;
  final bool mostrarBotonHecha;
  final bool esPlanBActivo;

  /// Dónde es (HU 39). Solo se enseña si lo hay.
  final String? lugar;

  /// Lectura en voz alta de la tarea (usado en modo «Solo pictogramas»).
  final VoidCallback? onEscuchar;

  static String _hora(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  void _mostrarVideo(BuildContext context, String videoUrl) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.videocam, color: context.palette.primary, size: 30),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                tarea.nombre,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 650,
          child: SingleChildScrollView(
            child: ReproductorVideoWidget(url: videoUrl),
          ),
        ),
        actions: [
          FilledButton.icon(
            onPressed: () => Navigator.of(ctx).pop(),
            icon: const Icon(Icons.close),
            label: Text(
              'Cerrar',
              style: TextStyle(fontSize: context.letra(Letra.detalle)),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _abrirEnlace(BuildContext context, String rawUrl) async {
    final urlFormateada =
        rawUrl.startsWith('http://') || rawUrl.startsWith('https://')
        ? rawUrl
        : 'https://$rawUrl';
    final uri = Uri.tryParse(urlFormateada);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final soloPicto = context.soloPictogramas;
    final p = context.palette;
    final url = tarea.pictogramas.isNotEmpty
        ? tarea.pictogramas.first.urlResuelta
        : null;

    final tieneAudio = tarea.audioUrl != null && tarea.audioUrl!.isNotEmpty;
    final tieneVideo = tarea.videoUrl != null && tarea.videoUrl!.isNotEmpty;
    final tieneEnlace = tarea.enlaceWeb != null && tarea.enlaceWeb!.isNotEmpty;
    final hayExtras = tieneAudio || tieneVideo || tieneEnlace;

    final fondo = completada
        ? p.background
        : (p.acentos.isNotEmpty ? p.acento(indice) : p.surface);

    final tarjeta = Opacity(
      opacity: completada ? 0.75 : 1,
      child: Container(
        padding: EdgeInsets.all(actual ? 12 - 2.5 : 12),
        decoration: BoxDecoration(
          color: actual && p.acentos.isEmpty ? p.cardTint : fondo,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: actual ? p.primary : p.divider,
            width: actual ? 4 : 1.5,
          ),
        ),
        child: LayoutBuilder(
          builder: (context, c) {
            final altoBoton = context.medida(76);
            if (soloPicto) {
              final picto = math.min(c.maxWidth * 0.80, c.maxHeight * 0.44);
              final mostrarAltavoz = !tieneAudio && onEscuchar != null;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (esPlanBActivo)
                    Center(
                      child: Semantics(
                        label: 'Plan B activo',
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 4),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: p.greenSoft,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: p.green),
                          ),
                          child: Icon(
                            Icons.alt_route_rounded,
                            size: 18,
                            color: p.greenDark,
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: PictogramaImagen(
                          url: url,
                          id: tarea.pictogramaId,
                          consulta: tarea.nombre,
                          size: picto,
                          iconoReserva: Icons.event_note_outlined,
                          opacidad: completada ? 0.5 : 1,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  _horaSoloPicto(context),
                  if (mostrarAltavoz || hayExtras) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 10,
                      runSpacing: 6,
                      children: [
                        if (tieneAudio)
                          ReproductorAudioWidget(url: tarea.audioUrl!),
                        if (mostrarAltavoz)
                          Semantics(
                            container: true,
                            button: true,
                            onTap: onEscuchar,
                            label: 'Escuchar ${tarea.nombre}',
                            excludeSemantics: true,
                            child: Material(
                              color: p.green,
                              shape: const CircleBorder(),
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: onEscuchar,
                                child: SizedBox(
                                  width: math.max(48.0, context.medida(48)),
                                  height: math.max(48.0, context.medida(48)),
                                  child: Icon(
                                    Icons.volume_up_rounded,
                                    color: Colors.white,
                                    size: context.medida(28),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (tieneVideo)
                          IconButton.filled(
                            tooltip: 'Ver vídeo',
                            style: IconButton.styleFrom(
                              backgroundColor: p.primary,
                              minimumSize: const Size(48, 48),
                            ),
                            iconSize: context.medida(28),
                            onPressed: () =>
                                _mostrarVideo(context, tarea.videoUrl!),
                            icon: const Icon(Icons.play_circle_fill),
                          ),
                        if (tieneEnlace)
                          IconButton.outlined(
                            tooltip: 'Abrir enlace',
                            style: IconButton.styleFrom(
                              minimumSize: const Size(48, 48),
                            ),
                            iconSize: context.medida(26),
                            color: p.primary,
                            onPressed: () =>
                                _abrirEnlace(context, tarea.enlaceWeb!),
                            icon: const Icon(Icons.open_in_new),
                          ),
                      ],
                    ),
                  ],
                  if (mostrarBotonHecha) ...[
                    const SizedBox(height: 8),
                    _botonHecha(context, altoBoton),
                  ],
                ],
              );
            }

            final picto = math.min(c.maxWidth * 0.62, c.maxHeight * 0.23);

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (esPlanBActivo)
                  Center(
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 4),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: p.greenSoft,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: p.green),
                      ),
                      child: Text(
                        'PLAN B ACTIVO',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: p.greenDark,
                        ),
                      ),
                    ),
                  ),
                Center(
                  child: PictogramaImagen(
                    url: url,
                    id: tarea.pictogramaId,
                    consulta: tarea.nombre,
                    size: picto,
                    iconoReserva: Icons.event_note_outlined,
                    opacidad: completada ? 0.5 : 1,
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: hayExtras
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Flexible(child: _textosAjustados(context, c)),
                            const SizedBox(height: 8),
                            Expanded(
                              child: SingleChildScrollView(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (tieneAudio) ...[
                                      const SizedBox(height: 8),
                                      ReproductorAudioWidget(
                                        url: tarea.audioUrl!,
                                      ),
                                    ],
                                    if (tieneVideo || tieneEnlace) ...[
                                      const SizedBox(height: 8),
                                      _botonesMultimedia(
                                        context,
                                        tieneVideo,
                                        tieneEnlace,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ],
                        )
                      : Align(
                          alignment: Alignment.topCenter,
                          child: _textosAjustados(context, c),
                        ),
                ),
                if (mostrarBotonHecha) ...[
                  const SizedBox(height: 8),
                  _botonHecha(context, altoBoton),
                ],
              ],
            );
          },
        ),
      ),
    );

    if (onAbrir == null) return tarjeta;
    return Semantics(
      button: true,
      label: 'Abrir tarea ${tarea.nombre}',
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onAbrir,
          child: tarjeta,
        ),
      ),
    );
  }

  Widget _horaSoloPicto(BuildContext context) {
    final p = context.palette;
    final tramo = TramoHorarioPictograma(
      horaInicio: tarea.horaInicio,
      horaFinal: tarea.horaFinal,
      tamano: context.medida(42),
    );

    if (actual && !completada) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: p.badge,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: tramo),
            if (!(context
                    .watch<AuthViewModel?>()
                    ?.usuario
                    ?.ocultarBarraTiempo ??
                false)) ...[
              const SizedBox(height: 6),
              BarraProgresoTarea(tarea: tarea),
            ],
          ],
        ),
      );
    }

    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: p.surface.withValues(alpha: 0.75),
          borderRadius: BorderRadius.circular(12),
        ),
        child: tramo,
      ),
    );
  }

  Widget _botonHecha(BuildContext context, double alto) {
    final p = context.palette;
    return Semantics(
      container: true,
      onTap: onToggle,
      button: true,
      label: onToggle == null
          ? 'Tarea terminada'
          : completada
          ? 'Marcar como pendiente'
          : 'Marcar como hecha',
      excludeSemantics: true,
      child: Material(
        color: completada ? p.green : p.checkEmpty,
        borderRadius: BorderRadius.circular(alto),
        child: InkWell(
          borderRadius: BorderRadius.circular(alto),
          onTap: onToggle,
          child: SizedBox(
            height: alto,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.check_rounded,
                  size: alto * 0.7,
                  color: completada ? Colors.white : p.surface,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _textosAjustados(BuildContext context, BoxConstraints c) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.topCenter,
    child: SizedBox(width: c.maxWidth, child: _textos(context)),
  );

  Widget _textos(BuildContext context) {
    final p = context.palette;
    final hora = Text(
      '${_hora(tarea.horaInicio)} - ${_hora(tarea.horaFinal)}',
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: context.letra(Letra.detalle),
        fontWeight: FontWeight.w800,
        color: p.primary,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tarea.nombre,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: context.letra(Letra.destacado),
            fontWeight: FontWeight.w800,
            color: completada ? p.textSoft : p.textDark,
            height: 1.1,
          ),
        ),
        if (lugar != null && lugar!.isNotEmpty) ...[
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.place_outlined,
                size: context.letra(Letra.detalle),
                color: p.textSoft,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  lugar!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: context.letra(Letra.detalle),
                    color: p.textSoft,
                  ),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        if (actual && !completada)
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: p.badge,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                hora,
                const SizedBox(height: 4),
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: p.primary,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'AHORA',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: context.letra(Letra.detalle) * 0.72,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                // El tutor puede quitar la barra; por defecto se ve
                if (!(context
                        .watch<AuthViewModel?>()
                        ?.usuario
                        ?.ocultarBarraTiempo ??
                    false)) ...[
                  const SizedBox(height: 6),
                  BarraProgresoTarea(tarea: tarea),
                ],
              ],
            ),
          )
        else
          hora,
      ],
    );
  }

  Widget _botonesMultimedia(
    BuildContext context,
    bool tieneVideo,
    bool tieneEnlace,
  ) {
    final p = context.palette;
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 10,
      runSpacing: 8,
      children: [
        if (tieneVideo)
          IconButton.filled(
            tooltip: 'Ver vídeo',
            style: IconButton.styleFrom(backgroundColor: p.primary),
            iconSize: context.medida(30),
            onPressed: () => _mostrarVideo(context, tarea.videoUrl!),
            icon: const Icon(Icons.play_circle_fill),
          ),
        if (tieneEnlace)
          IconButton.outlined(
            tooltip: 'Abrir enlace',
            iconSize: context.medida(28),
            color: p.primary,
            onPressed: () => _abrirEnlace(context, tarea.enlaceWeb!),
            icon: const Icon(Icons.open_in_new),
          ),
      ],
    );
  }
}
