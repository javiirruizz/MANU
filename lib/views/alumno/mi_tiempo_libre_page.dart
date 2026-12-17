import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show setEquals;
import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../data/amistad_repository.dart';
import '../../data/galeria_repository.dart';
import '../../data/tarea_repository.dart';
import '../../data/usuario_repository.dart';
import '../../models/invitacion_plan.dart';
import '../../models/solicitud_amistad.dart';
import '../../models/tarea.dart';
import '../../models/usuario.dart';
import '../widgets/avatar_usuario.dart';
import '../widgets/invitar_amigos_dialog.dart';
import '../widgets/lista_paginada.dart';
import '../widgets/pictograma_imagen.dart';
import '../widgets/routine_section.dart';
import '../widgets/tarea_ocio_dialog.dart';
import 'galeria_page.dart';
import 'subir_foto_page.dart';

/// HU 37.2: espacio de "Mi tiempo libre" para los alumnos con acceso a la red.
/// - "Mis planes": las tareas de la tarde que se ha creado el propio alumno,
///   para invitar a sus amigos. Si un amigo propone otra actividad u otro
///   lugar (HU 39), aquí se acepta o se dice "ahora no".
/// - "Mis amigos": pedir la amistad a otros alumnos de la red, contestar a las
///   peticiones que le llegan y ver a sus amigos.
class MiTiempoLibrePage extends StatefulWidget {
  const MiTiempoLibrePage({
    super.key,
    required this.yo,
    this.amistades,
    this.usuarios,
    this.tareas,
    this.galeria,
    this.ahora,
    this.incrustada = false,
    this.soloAmigos = false,
  });

  final Usuario yo;

  /// Dentro de la agenda (la tarde del alumno): sin barra de arriba, solo
  /// las pestañas y su contenido en una caja que ocupa todo el sitio.
  final bool incrustada;

  /// Con [incrustada]: solo los amigos (la tarde de la agenda ya enseña las
  /// actividades como tarjetas).
  final bool soloAmigos;

  /// Solo para pruebas: repositorios y reloj alternativos.
  final AmistadRepository? amistades;
  final UsuarioRepository? usuarios;
  final TareaRepository? tareas;
  final GaleriaRepository? galeria;
  final DateTime Function()? ahora;

  @override
  State<MiTiempoLibrePage> createState() => _MiTiempoLibrePageState();
}

class _MiTiempoLibrePageState extends State<MiTiempoLibrePage> {
  static const _separacion = 12.0;

  late final AmistadRepository _amistades =
      widget.amistades ?? AmistadRepository();
  late final UsuarioRepository _usuariosRepo =
      widget.usuarios ?? UsuarioRepository();
  late final TareaRepository _tareasRepo = widget.tareas ?? TareaRepository();
  late final GaleriaRepository _galeria = widget.galeria ?? GaleriaRepository();
  late final DateTime Function() _ahora = widget.ahora ?? DateTime.now;

  final List<StreamSubscription<dynamic>> _subs = [];

  /// El alumno tal como está ahora en la base de datos (su acceso puede haber cambiado).
  late Usuario _yo = widget.yo;
  List<Usuario> _red = const [];
  List<SolicitudAmistad> _solicitudes = const [];
  List<InvitacionPlan> _enviadas = const [];
  List<Tarea> _tareas = const [];
  Set<String> _amigosYaCopiados = {};
  int _paginaPlanes = 0;

  void _irAPaginaPlanes(int p) => setState(() => _paginaPlanes = p);

  @override
  void initState() {
    super.initState();
    void error(Object e) => debugPrint('Error en Mi tiempo libre: $e');

    _subs.add(
      _usuariosRepo.streamUsuario(widget.yo.id).listen((u) {
        if (u != null && mounted) setState(() => _yo = u);
      }, onError: error),
    );
    _subs.add(
      _usuariosRepo.streamUsuariosConAgenda().listen((lista) {
        if (!mounted) return;
        setState(
          () => _red =
              lista
                  .where((u) => u.id != widget.yo.id && u.puedeUsarTiempoLibre)
                  .toList()
                ..sort((a, b) => a.nombre.compareTo(b.nombre)),
        );
      }, onError: error),
    );
    _subs.add(
      _amistades.streamSolicitudes(widget.yo.id).listen((lista) {
        if (!mounted) return;
        setState(() => _solicitudes = lista);
        _copiarAmigosAlPerfil(lista);
      }, onError: error),
    );
    _subs.add(
      _amistades.streamInvitacionesEnviadas(widget.yo.id).listen((lista) {
        if (mounted) setState(() => _enviadas = lista);
      }, onError: error),
    );
    _subs.add(
      _tareasRepo.streamTareasAlumnoDesde(widget.yo.id, _ahora()).listen((l) {
        if (mounted) setState(() => _tareas = l);
      }, onError: error),
    );
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  /// Cuando alguien acepta una amistad que pediste, se apunta en tu perfil
  /// para que tu familia la vea en "Supervisión de Ocio" (HU 43).
  void _copiarAmigosAlPerfil(List<SolicitudAmistad> lista) {
    final amigos = AmistadRepository.amigosDe(lista, widget.yo.id);
    if (setEquals(amigos, _amigosYaCopiados)) return;
    _amigosYaCopiados = amigos;
    if (amigos.any((id) => !_yo.amigosIds.contains(id))) {
      _amistades
          .sincronizarAmigosIds(widget.yo.id)
          .catchError(
            (Object e) => debugPrint('No se copiaron los amigos: $e'),
          );
    }
  }

  // --------------------------------------------------------------- acciones

  void _mensaje(String texto, {bool bueno = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          texto,
          style: TextStyle(fontSize: context.letra(Letra.detalle)),
        ),
        backgroundColor: bueno ? context.palette.greenDark : null,
      ),
    );
  }

  Future<void> _ejecutar(
    Future<String> Function() accion, {
    required String errorGenerico,
  }) async {
    try {
      _mensaje(await accion(), bueno: true);
    } on AmistadException catch (e) {
      _mensaje(e.mensaje);
    } catch (e) {
      debugPrint('Error en Mi tiempo libre: $e');
      _mensaje(errorGenerico);
    }
  }

  Future<void> _pedirAmistad(Usuario otro) => _ejecutar(() async {
    final s = await _amistades.enviarSolicitud(de: _yo, para: otro);
    return s.estaAceptada
        ? '¡Ahora ${otro.nombre} y tú sois amigos!'
        : '¡Petición enviada a ${otro.nombre}!';
  }, errorGenerico: 'No se ha podido enviar. Inténtalo otra vez.');

  Future<void> _responderAmistad(SolicitudAmistad s, bool aceptar) =>
      _ejecutar(() async {
        await _amistades.responderSolicitud(
          solicitud: s,
          yo: _yo,
          aceptar: aceptar,
        );
        return aceptar
            ? '¡Ahora ${s.solicitanteNombre} y tú sois amigos!'
            : 'Hecho.';
      }, errorGenerico: 'No se ha podido guardar. Inténtalo otra vez.');

  /// HU 39: contesta a la alternativa que ha propuesto un amigo.
  Future<void> _responderAlternativa(InvitacionPlan i, bool aceptar) =>
      _ejecutar(() async {
        await _amistades.responderContrapropuesta(
          invitacion: i,
          yo: _yo,
          aceptar: aceptar,
        );
        return aceptar
            ? '¡Plan cambiado! Lo veréis ${i.invitadoNombre} y tú en la agenda.'
            : 'Hecho.';
      }, errorGenerico: 'No se ha podido guardar. Inténtalo otra vez.');

  /// HU 41: mi galería (fotos privadas y compartidas) y las fotos en las que
  /// estoy etiquetado.
  void _abrirMiGaleria() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => GaleriaPage(yo: _yo, galeria: _galeria),
      ),
    );
  }

  /// HU 41: las fotos de un amigo en las que yo salgo etiquetado.
  void _abrirFotosDeAmigo(String id, String nombre) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => GaleriaPage(
          yo: _yo,
          amigoId: id,
          amigoNombre: nombre,
          galeria: _galeria,
        ),
      ),
    );
  }

  Future<void> _invitar(Tarea plan) async {
    final amigosIds = AmistadRepository.amigosDe(_solicitudes, _yo.id);
    final yaInvitados = {
      for (final i in _enviadas)
        if (i.tareaId == plan.id && !i.permiteReinvitar) i.invitadoId,
    };
    final candidatos = _red
        .where(
          (u) =>
              amigosIds.contains(u.id) &&
              !plan.alumnoIds.contains(u.id) &&
              !yaInvitados.contains(u.id),
        )
        .toList();
    if (candidatos.isEmpty) {
      _mensaje(
        amigosIds.isEmpty
            ? 'Todavía no tienes amigos. Pídeles la amistad en «Mis amigos».'
            : 'Ya has invitado a todos tus amigos a este plan.',
      );
      return;
    }
    final elegidos = await mostrarInvitarAmigos(
      context,
      plan: plan,
      amigos: candidatos,
    );
    if (elegidos == null || elegidos.isEmpty) return;
    await _ejecutar(() async {
      final enviadas = await _amistades.invitarAmigos(
        anfitrion: _yo,
        plan: plan,
        amigos: elegidos,
      );
      if (enviadas.isEmpty) return 'Ya les habías invitado.';
      return enviadas.length == 1
          ? '¡Invitación enviada!'
          : '¡Invitaciones enviadas!';
    }, errorGenerico: 'No se ha podido enviar. Inténtalo otra vez.');
  }

  Future<void> _abrirFormularioOcio([Tarea? existente]) async {
    await mostrarTareaOcio(
      context,
      alumno: _yo,
      tareaRepository: _tareasRepo,
      tareasExistentes: _tareas,
      diaInicial: _ahora(),
      tareaExistente: existente,
    );
  }

  Future<void> _confirmarBorrado(Tarea plan) async {
    final confirmar = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => _ConfirmarBorradoOcioPage(plan: plan)),
    );
    if (confirmar != true || !mounted) return;
    try {
      await _tareasRepo.eliminarTarea(plan.id);
      _mensaje('Actividad borrada.', bueno: true);
    } catch (_) {
      _mensaje('No se ha podido borrar la actividad.');
    }
  }

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final peticiones = _solicitudes
        .where((s) => s.estaPendiente && s.destinatarioId == _yo.id)
        .length;
    final estiloTab = TextStyle(
      fontSize: context.letra(Letra.detalle),
      fontWeight: FontWeight.w800,
    );

    final pestanas = TabBar(
      labelColor: p.primary,
      unselectedLabelColor: p.textSoft,
      indicatorColor: p.primary,
      labelStyle: estiloTab,
      unselectedLabelStyle: estiloTab,
      tabs: [
        const Tab(
          icon: Icon(Icons.event_available_rounded),
          text: 'Mis planes',
        ),
        Tab(
          icon: Icon(Icons.groups_rounded),
          text: peticiones > 0 ? 'Mis amigos ($peticiones)' : 'Mis amigos',
        ),
      ],
    );
    final contenido = TabBarView(
      children: [_pestanaPlanes(p), _pestanaAmigos(p)],
    );

    // En la tarde de la agenda: una caja con las pestañas, sin barra
    if (widget.incrustada && widget.soloAmigos) {
      return Container(
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(20),
        ),
        clipBehavior: Clip.antiAlias,
        padding: const EdgeInsets.all(16),
        child: _pestanaAmigos(p),
      );
    }
    if (widget.incrustada) {
      return DefaultTabController(
        length: 2,
        child: Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(20),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              pestanas,
              Expanded(child: contenido),
            ],
          ),
        ),
      );
    }

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: p.background,
        appBar: AppBar(
          title: Text(
            'Mi tiempo libre',
            style: TextStyle(
              color: p.primary,
              fontWeight: FontWeight.w800,
              fontSize: 26,
            ),
          ),
          bottom: pestanas,
        ),
        body: SafeArea(child: contenido),
      ),
    );
  }

  // ------------------------------------------------------------ Mis planes

  Widget _pestanaPlanes(AppPalette p) {
    final ahora = _ahora();
    final planes = _tareas
        .where(
          (t) =>
              AmistadRepository.esPlanInvitable(t, _yo.id, ahora) ||
              t.esPropiaDeOcio(_yo.id) ||
              (t.esDeTiempoLibre && t.horaFinal.isAfter(ahora)),
        )
        .toList();

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Mis planes de tiempo libre',
                  style: TextStyle(
                    fontSize: context.letra(Letra.destacado),
                    fontWeight: FontWeight.w800,
                    color: p.textDark,
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: () => _abrirFormularioOcio(),
                icon: const Icon(Icons.add_rounded),
                style: FilledButton.styleFrom(
                  backgroundColor: p.primary,
                  minimumSize: const Size(0, 54),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                ),
                label: Text(
                  'Nueva actividad',
                  style: TextStyle(
                    fontSize: context.letra(Letra.detalle),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: planes.isEmpty
                ? _Vacio(
                    icono: Icons.event_note_rounded,
                    texto: 'No tienes actividades de tiempo libre todavía.',
                    accion: FilledButton.icon(
                      onPressed: () => _abrirFormularioOcio(),
                      icon: const Icon(Icons.add_rounded),
                      style: FilledButton.styleFrom(
                        backgroundColor: p.primary,
                        minimumSize: const Size(0, 58),
                        padding: const EdgeInsets.symmetric(horizontal: 22),
                      ),
                      label: Text(
                        'Crear mi primera actividad',
                        style: TextStyle(
                          fontSize: context.letra(Letra.normal),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  )
                : LayoutBuilder(
                    builder: (context, c) {
                      final anchoMinimo = context.medida(290);
                      final porPagina =
                          ((c.maxWidth + _separacion) /
                                  (anchoMinimo + _separacion))
                              .floor()
                              .clamp(1, 3);
                      final paginas = (planes.length / porPagina).ceil();
                      final pagina = _paginaPlanes.clamp(0, paginas - 1);
                      final inicio = pagina * porPagina;
                      final visibles = planes.sublist(
                        inicio,
                        math.min(inicio + porPagina, planes.length),
                      );

                      return GestureDetector(
                        onHorizontalDragEnd: (d) {
                          final v = d.primaryVelocity ?? 0;
                          if (v < -200 && pagina < paginas - 1) {
                            _irAPaginaPlanes(pagina + 1);
                          }
                          if (v > 200 && pagina > 0) {
                            _irAPaginaPlanes(pagina - 1);
                          }
                        },
                        child: Column(
                          children: [
                            Expanded(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (var i = 0; i < porPagina; i++) ...[
                                    if (i > 0)
                                      const SizedBox(width: _separacion),
                                    Expanded(
                                      child: i < visibles.length
                                          ? _buildTarjetaPlan(
                                              visibles[i],
                                              ahora,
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
                                      etiqueta: 'Planes anteriores',
                                      onTap: pagina > 0
                                          ? () => _irAPaginaPlanes(pagina - 1)
                                          : null,
                                    ),
                                    Expanded(
                                      child: PuntosPagina(
                                        total: paginas,
                                        actual: pagina,
                                        onTap: _irAPaginaPlanes,
                                      ),
                                    ),
                                    FlechaPagina(
                                      icono: Icons.chevron_right,
                                      etiqueta: 'Planes siguientes',
                                      onTap: pagina < paginas - 1
                                          ? () => _irAPaginaPlanes(pagina + 1)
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
    );
  }

  Widget _buildTarjetaPlan(Tarea plan, DateTime ahora) {
    final propio = AmistadRepository.esPlanInvitable(plan, _yo.id, ahora);
    return _TarjetaPlan(
      plan: plan,
      propio: propio,
      invitaciones: _enviadas.where((v) => v.tareaId == plan.id).toList(),
      onInvitar: propio ? () => _invitar(plan) : null,
      onEditar: plan.esPropiaDeOcio(_yo.id)
          ? () => _abrirFormularioOcio(plan)
          : null,
      onBorrar: plan.esPropiaDeOcio(_yo.id)
          ? () => _confirmarBorrado(plan)
          : null,
      onResponderAlternativa: _responderAlternativa,
    );
  }

  // ----------------------------------------------------------- Mis amigos

  Usuario? _enRed(String id) => _red.where((u) => u.id == id).firstOrNull;

  Widget _pestanaAmigos(AppPalette p) {
    final recibidas = _solicitudes
        .where((s) => s.estaPendiente && s.destinatarioId == _yo.id)
        .toList();
    final amigos = _solicitudes.where((s) => s.estaAceptada).toList()
      ..sort(
        (a, b) => a.nombreDelOtro(_yo.id).compareTo(b.nombreDelOtro(_yo.id)),
      );
    final porPersona = {for (final s in _solicitudes) s.otroMiembro(_yo.id): s};
    // A quien te dijo "ahora no" no se le vuelve a pedir; a quien tú dijiste
    // "ahora no" sí, por si cambias de idea.
    final paraPedir = _red.where((u) {
      final s = porPersona[u.id];
      if (s == null) return true;
      if (s.estaPendiente) return s.solicitanteId == _yo.id; // enviada
      return s.estaRechazada && s.destinatarioId == _yo.id;
    }).toList();

    final altoTitulo = context.letra(Letra.destacado) * 1.5 + 18;
    final altoNota = context.letra(Letra.detalle) * 1.6 + 8;
    final altoFila = math.max(context.medida(60), 56.0) + 34;
    ElementoPagina titulo(String t) =>
        ElementoPagina(alto: altoTitulo, child: _Titulo(t, p));
    ElementoPagina nota(String t) =>
        ElementoPagina(alto: altoNota, child: _Nota(t, p));
    ElementoPagina fila(_FilaPersona f) =>
        ElementoPagina(alto: altoFila, child: f);

    final elementos = <ElementoPagina>[
      if (recibidas.isNotEmpty) ...[
        titulo('Quieren ser tus amigos'),
        for (final s in recibidas)
          fila(
            _FilaPersona(
              nombre: s.solicitanteNombre,
              fotoUrl: _enRed(s.solicitanteId)?.fotoUrl,
              acciones: [
                FilledButton(
                  onPressed: () => _responderAmistad(s, true),
                  style: FilledButton.styleFrom(
                    backgroundColor: p.greenDark,
                    minimumSize: const Size(0, 56),
                    textStyle: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: const Text('Aceptar'),
                ),
                OutlinedButton(
                  onPressed: () => _responderAmistad(s, false),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 56),
                    textStyle: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: const Text('Ahora no'),
                ),
              ],
            ),
          ),
      ],
      if (!widget.incrustada)
        fila(
          _FilaPersona(
            nombre: 'Mi galería',
            icono: Icons.photo_library_rounded,
            etiqueta: 'Mis fotos privadas y compartidas',
            acciones: [
              FilledButton.icon(
                onPressed: _abrirMiGaleria,
                icon: const Icon(Icons.photo_library_rounded),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 56),
                  textStyle: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                label: const Text('Ver'),
              ),
            ],
          ),
        ),
      titulo('Mis amigos (${amigos.length})'),
      if (amigos.isEmpty)
        nota('Todavía no tienes amigos. Pide la amistad a alguien.')
      else
        for (final s in amigos)
          fila(
            _FilaPersona(
              nombre: s.nombreDelOtro(_yo.id),
              fotoUrl: _enRed(s.otroMiembro(_yo.id))?.fotoUrl,
              etiqueta: 'Amigo',
              acciones: [
                OutlinedButton.icon(
                  onPressed: () => _abrirFotosDeAmigo(
                    s.otroMiembro(_yo.id),
                    s.nombreDelOtro(_yo.id),
                  ),
                  icon: const Icon(Icons.photo_library_rounded),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 56),
                    textStyle: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  label: const Text('Sus fotos'),
                ),
              ],
            ),
          ),
      titulo('Pedir amistad'),
      if (paraPedir.isEmpty)
        nota('No hay nadie más en Mi tiempo libre.')
      else
        for (final u in paraPedir)
          fila(
            _FilaPersona(
              nombre: u.nombre,
              fotoUrl: u.fotoUrl,
              etiqueta: porPersona[u.id]?.estaPendiente == true
                  ? 'Petición enviada'
                  : null,
              acciones: porPersona[u.id]?.estaPendiente == true
                  ? const []
                  : [
                      FilledButton.icon(
                        onPressed: () => _pedirAmistad(u),
                        icon: const Icon(Icons.person_add_alt_1_rounded),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 56),
                          textStyle: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        label: const Text('Pedir amistad'),
                      ),
                    ],
            ),
          ),
    ];

    // Sin scroll: si no caben, se pasa de página con las flechas
    return ListaPaginada(
      etiquetaAnterior: 'Amigos anteriores',
      etiquetaSiguiente: 'Amigos siguientes',
      elementos: elementos,
    );
  }
}

// ------------------------------------------------------------------ widgets

class _Vacio extends StatelessWidget {
  const _Vacio({required this.icono, required this.texto, this.accion});

  final IconData icono;
  final String texto;
  final Widget? accion;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, size: 80, color: p.textSoft),
            const SizedBox(height: 12),
            Text(
              texto,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: context.letra(Letra.normal),
                color: p.textSoft,
              ),
            ),
            if (accion != null) ...[const SizedBox(height: 16), accion!],
          ],
        ),
      ),
    );
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.texto, this.p);

  final String texto;
  final AppPalette p;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
    child: Text(
      texto,
      style: TextStyle(
        fontSize: context.letra(Letra.destacado),
        fontWeight: FontWeight.w800,
        color: p.primary,
      ),
    ),
  );
}

class _Nota extends StatelessWidget {
  const _Nota(this.texto, this.p);

  final String texto;
  final AppPalette p;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
    child: Text(
      texto,
      style: TextStyle(
        fontSize: context.letra(Letra.detalle),
        color: p.textSoft,
      ),
    ),
  );
}

class _FilaPersona extends StatelessWidget {
  const _FilaPersona({
    required this.nombre,
    this.fotoUrl,
    this.etiqueta,
    this.icono,
    this.acciones = const [],
  });

  final IconData? icono;
  final String nombre;
  final String? fotoUrl;
  final String? etiqueta;
  final List<Widget> acciones;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.divider, width: 1.5),
      ),
      child: Row(
        children: [
          if (icono != null)
            SizedBox(
              width: context.medida(60),
              height: context.medida(60),
              child: Icon(icono, size: context.medida(44), color: p.primary),
            )
          else
            AvatarUsuario(
              nombre: nombre,
              fotoUrl: fotoUrl,
              size: context.medida(60),
            ),
          const SizedBox(width: 14),
          Expanded(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nombre,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: context.letra(Letra.normal),
                    fontWeight: FontWeight.w800,
                    color: p.textDark,
                  ),
                ),
                if (etiqueta != null)
                  Text(
                    etiqueta!,
                    style: TextStyle(
                      fontSize: context.letra(Letra.detalle),
                      color: p.textSoft,
                    ),
                  ),
              ],
            ),
          ),
          if (acciones.isNotEmpty)
            Flexible(
              flex: 3,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: acciones,
              ),
            ),
        ],
      ),
    );
  }
}

class _TarjetaPlan extends StatelessWidget {
  const _TarjetaPlan({
    required this.plan,
    required this.propio,
    required this.invitaciones,
    required this.onResponderAlternativa,
    this.onInvitar,
    this.onEditar,
    this.onBorrar,
  });

  final Tarea plan;
  final bool propio;
  final List<InvitacionPlan> invitaciones;
  final void Function(InvitacionPlan invitacion, bool aceptar)
  onResponderAlternativa;
  final VoidCallback? onInvitar;
  final VoidCallback? onEditar;
  final VoidCallback? onBorrar;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final url = plan.pictogramas.isNotEmpty
        ? plan.pictogramas.first.urlResuelta
        : null;
    final alternativas = invitaciones
        .where((v) => v.estaContrapropuesta)
        .toList();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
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
                  plan.tramoHorario,
                  style: TextStyle(
                    fontSize: context.letra(Letra.detalle),
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              if (!propio)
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
            ],
          ),
          const SizedBox(height: 10),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: PictogramaImagen(
                url: url,
                id: plan.pictogramaId,
                consulta: plan.nombre,
                size: context.medida(alternativas.isNotEmpty ? 64 : 92),
                iconoReserva: Icons.park_outlined,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            plan.nombre,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: context.letra(Letra.destacado),
              fontWeight: FontWeight.w800,
              color: p.textDark,
            ),
          ),
          if (plan.lugar.isNotEmpty && plan.lugar != Tarea.aulaTiempoLibre) ...[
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
                    plan.lugar,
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
          if (invitaciones.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: [for (final i in invitaciones) _EtiquetaInvitado(i)],
            ),
          ],
          // HU 39: alternativas de los amigos que esperan tu respuesta
          for (final i in alternativas)
            _AlternativaPropuesta(
              invitacion: i,
              onResponder: (aceptar) => onResponderAlternativa(i, aceptar),
            ),
          if (onInvitar != null || onEditar != null || onBorrar != null) ...[
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: [
                if (onInvitar != null)
                  FilledButton.icon(
                    onPressed: onInvitar,
                    icon: const Icon(Icons.person_add_alt_1_rounded),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                    ),
                    label: Text(
                      'Invitar amigos',
                      style: TextStyle(
                        fontSize: context.letra(Letra.detalle),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                if (onEditar != null)
                  OutlinedButton.icon(
                    onPressed: onEditar,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                    ),
                    icon: const Icon(Icons.edit_outlined),
                    label: Text(
                      'Editar',
                      style: TextStyle(fontSize: context.letra(Letra.detalle)),
                    ),
                  ),
                if (onBorrar != null)
                  OutlinedButton.icon(
                    onPressed: onBorrar,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red.shade700,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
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
        ],
      ),
    );
  }
}

class _EtiquetaInvitado extends StatelessWidget {
  const _EtiquetaInvitado(this.invitacion);

  final InvitacionPlan invitacion;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (
      IconData icono,
      Color color,
      String texto,
    ) = switch (invitacion.estado) {
      EstadoInvitacionPlan.aceptada => (
        Icons.check_circle_rounded,
        p.greenDark,
        'viene',
      ),
      EstadoInvitacionPlan.rechazada => (
        Icons.cancel_rounded,
        p.textSoft,
        'ahora no',
      ),
      EstadoInvitacionPlan.pendiente => (
        Icons.hourglass_top_rounded,
        p.orange,
        'esperando',
      ),
      EstadoInvitacionPlan.contrapropuesta => (
        Icons.swap_horiz_rounded,
        p.orange,
        'propone otra cosa',
      ),
      EstadoInvitacionPlan.contrapropuestaRechazada => (
        Icons.cancel_rounded,
        p.textSoft,
        'ahora no',
      ),
    };
    return Chip(
      avatar: Icon(icono, color: color, size: 22),
      label: Text(
        '${invitacion.invitadoNombre}: $texto',
        style: TextStyle(
          fontSize: context.letra(Letra.detalle),
          fontWeight: FontWeight.w700,
          color: p.textDark,
        ),
      ),
    );
  }
}

/// HU 39: lo que propone un amigo en vez de tu plan, con "Aceptar" y
/// "Ahora no". Al aceptar, el plan cambia y el amigo entra en él.
class _AlternativaPropuesta extends StatelessWidget {
  const _AlternativaPropuesta({
    required this.invitacion,
    required this.onResponder,
  });

  final InvitacionPlan invitacion;
  final void Function(bool aceptar) onResponder;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: p.orangeSoft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.swap_horiz_rounded, color: p.orange, size: 24),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${invitacion.invitadoNombre} propone: '
                  '${invitacion.textoPlanFinal}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: context.letra(Letra.detalle),
                    fontWeight: FontWeight.w800,
                    color: p.textDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              FilledButton(
                onPressed: () => onResponder(true),
                style: FilledButton.styleFrom(
                  backgroundColor: p.greenDark,
                  minimumSize: const Size(0, 44),
                  textStyle: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                child: const Text('Aceptar'),
              ),
              OutlinedButton(
                onPressed: () => onResponder(false),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  textStyle: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                child: const Text('Ahora no'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ConfirmarBorradoOcioPage extends StatelessWidget {
  const _ConfirmarBorradoOcioPage({required this.plan});

  final Tarea plan;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        title: Text(
          'Borrar actividad',
          style: TextStyle(
            color: p.primary,
            fontWeight: FontWeight.w800,
            fontSize: 26,
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: LayoutBuilder(
              builder: (context, c) => Padding(
                padding: const EdgeInsets.all(24),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: math.max(0.0, c.maxWidth - 48),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PictogramaImagen(
                          id: plan.pictogramaId,
                          consulta: plan.nombre,
                          size: 140,
                          iconoReserva: Icons.delete_outline,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          '¿Seguro que quieres borrar «${plan.nombre}» de Mi tiempo libre?',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: context.letra(Letra.destacado),
                            fontWeight: FontWeight.w800,
                            color: p.textDark,
                          ),
                        ),
                        const SizedBox(height: 24),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () =>
                                    Navigator.of(context).pop(false),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size.fromHeight(62),
                                ),
                                child: Text(
                                  'Cancelar',
                                  style: TextStyle(
                                    fontSize: context.letra(Letra.normal),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.red.shade700,
                                  minimumSize: const Size.fromHeight(62),
                                ),
                                onPressed: () =>
                                    Navigator.of(context).pop(true),
                                child: Text(
                                  'Sí, borrar',
                                  style: TextStyle(
                                    fontSize: context.letra(Letra.normal),
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------- un plan abierto

/// Un plan de la tarde abierto dentro de la caja de la agenda (como se abren
/// los pasos de una tarea), con lo que se puede hacer con él. Sin pasos ni
/// valoración.
class PlanAbierto extends StatelessWidget {
  const PlanAbierto({
    super.key,
    required this.yo,
    required this.plan,
    required this.tareas,
    required this.tareasDelDia,
    required this.hecha,
    required this.onCambiarHecha,
    required this.onCerrar,
    this.ahora,
  });

  final Usuario yo;
  final Tarea plan;
  final TareaRepository tareas;
  final List<Tarea> tareasDelDia;
  final bool hecha;
  final VoidCallback onCambiarHecha;
  final VoidCallback onCerrar;
  final DateTime Function()? ahora;

  Future<void> _hacer(BuildContext context, String opcion) async {
    final avisos = ScaffoldMessenger.of(context);
    void mensaje(String texto) => avisos.showSnackBar(
      SnackBar(
        content: Text(texto, style: const TextStyle(fontSize: 18)),
        duration: const Duration(seconds: 4),
      ),
    );

    switch (opcion) {
      case 'hecha':
        onCambiarHecha();
      case 'fotos':
        final galeria = GaleriaRepository();
        bool puede = false;
        try {
          puede = await galeria.puedeUsarGaleria(yo);
        } catch (e) {
          debugPrint('Galería: $e');
        }
        if (!puede) {
          mensaje('Tu familia aún no ha dado permiso para subir fotos.');
          return;
        }
        if (!context.mounted) return;
        await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) => SubirFotoPage(
              yo: yo,
              tareaId: plan.id,
              tareaNombre: plan.nombre,
              galeria: galeria,
            ),
          ),
        );
      case 'editar':
        await mostrarTareaOcio(
          context,
          alumno: yo,
          tareaRepository: tareas,
          tareasExistentes: tareasDelDia,
          diaInicial: plan.horaInicio,
          tareaExistente: plan,
        );
      case 'borrar':
        final seguro = await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) => _ConfirmarBorradoOcioPage(plan: plan),
          ),
        );
        if (seguro != true) return;
        try {
          await tareas.eliminarTarea(plan.id);
          mensaje('Actividad borrada.');
          onCerrar();
        } catch (e) {
          debugPrint('No se ha podido borrar el plan: $e');
          mensaje('No se ha podido borrar la actividad.');
        }
      case 'invitar':
        await _invitarAPlan(
          context,
          yo: yo,
          plan: plan,
          amistades: AmistadRepository(),
          usuarios: UsuarioRepository(),
          mensaje: mensaje,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final reloj = ahora ?? DateTime.now;
    final invitable = AmistadRepository.esPlanInvitable(plan, yo.id, reloj());
    final propia = plan.esPropiaDeOcio(yo.id);
    final url = plan.pictogramas.isNotEmpty
        ? plan.pictogramas.first.urlResuelta
        : null;

    // Colores pastel y pictogramas (no iconos), como el resto de la agenda
    final opciones = <_OpcionPlan>[
      _OpcionPlan(
        'hecha',
        hecha ? 'repetir' : 'terminado',
        hecha ? Icons.undo_rounded : Icons.check_rounded,
        hecha ? 'Todavía no lo he hecho' : 'Ya lo he hecho',
        const Color(0xFFC8E6C9),
      ),
      if (invitable)
        const _OpcionPlan(
          'invitar',
          'invitar',
          Icons.send_rounded,
          'Invitar a amigos',
          Color(0xFFF8BBD0),
        ),
      const _OpcionPlan(
        'fotos',
        'hacer fotos',
        Icons.add_photo_alternate_rounded,
        'Subir fotos',
        Color(0xFFBBDEFB),
      ),
      if (propia)
        const _OpcionPlan(
          'editar',
          'cambiar',
          Icons.edit_rounded,
          'Cambiar',
          Color(0xFFFFE0B2),
        ),
      if (propia)
        const _OpcionPlan(
          'borrar',
          'borrar',
          Icons.delete_rounded,
          'Borrar',
          Color(0xFFFFCDD2),
        ),
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              FilledButton.tonalIcon(
                key: const Key('plan_volver'),
                onPressed: onCerrar,
                icon: const Icon(Icons.arrow_back_rounded, size: 28),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 60),
                  textStyle: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                label: const Text('Volver'),
              ),
              const SizedBox(width: 16),
              if (url != null) ...[
                PictogramaImagen(
                  url: url,
                  size: context.medida(64),
                  iconoReserva: Icons.event_available_rounded,
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plan.nombre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: context.letra(Letra.destacado),
                        fontWeight: FontWeight.w800,
                        color: p.textDark,
                      ),
                    ),
                    Text(
                      [
                        plan.tramoHorario,
                        if (plan.lugar.isNotEmpty &&
                            plan.lugar != Tarea.aulaTiempoLibre)
                          plan.lugar,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: context.letra(Letra.detalle),
                        color: p.textSoft,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) {
                const sep = 14.0;
                final cols = opciones.length <= 3 ? opciones.length : 3;
                final filas = (opciones.length / cols).ceil();
                final ancho = (c.maxWidth - sep * (cols - 1)) / cols;
                final alto = math.min(
                  (c.maxHeight - sep * (filas - 1)) / filas,
                  context.medida(200),
                );
                return Wrap(
                  spacing: sep,
                  runSpacing: sep,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final o in opciones)
                      SizedBox(
                        width: ancho,
                        height: alto,
                        child: _BotonOpcionPlan(
                          opcion: o,
                          onTap: () => _hacer(context, o.valor),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _OpcionPlan {
  const _OpcionPlan(
    this.valor,
    this.pictograma,
    this.icono,
    this.texto,
    this.color,
  );
  final String valor;

  /// Palabra para buscar el pictograma de ARASAAC (el icono, si no llega).
  final String pictograma;
  final IconData icono;
  final String texto;
  final Color color;
}

class _BotonOpcionPlan extends StatelessWidget {
  const _BotonOpcionPlan({required this.opcion, required this.onTap});

  final _OpcionPlan opcion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      onTap: onTap,
      label: opcion.texto,
      excludeSemantics: true,
      child: Material(
        color: opcion.color,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          key: Key('plan_${opcion.valor}'),
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: FittedBox(
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: PictogramaImagen(
                        consulta: opcion.pictograma,
                        size: 84,
                        iconoReserva: opcion.icono,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    opcion.texto,
                    style: TextStyle(
                      fontSize: context.letra(Letra.normal),
                      fontWeight: FontWeight.w800,
                      color: context.palette.textDark,
                    ),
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

Future<void> _invitarAPlan(
  BuildContext context, {
  required Usuario yo,
  required Tarea plan,
  required AmistadRepository amistades,
  required UsuarioRepository usuarios,
  required void Function(String) mensaje,
}) async {
  try {
    final solicitudes = await amistades.streamSolicitudes(yo.id).first;
    final enviadas = await amistades.streamInvitacionesEnviadas(yo.id).first;
    final red = await usuarios.streamUsuariosConAgenda().first;
    final amigosIds = AmistadRepository.amigosDe(solicitudes, yo.id);
    final yaInvitados = {
      for (final i in enviadas)
        if (i.tareaId == plan.id && !i.permiteReinvitar) i.invitadoId,
    };
    final candidatos =
        red
            .where(
              (u) =>
                  u.puedeUsarTiempoLibre &&
                  amigosIds.contains(u.id) &&
                  !plan.alumnoIds.contains(u.id) &&
                  !yaInvitados.contains(u.id),
            )
            .toList()
          ..sort((a, b) => a.nombre.compareTo(b.nombre));
    if (candidatos.isEmpty) {
      mensaje(
        amigosIds.isEmpty
            ? 'Todavía no tienes amigos. Pídeles la amistad en «Mis amigos».'
            : 'Ya has invitado a todos tus amigos a este plan.',
      );
      return;
    }
    if (!context.mounted) return;
    final elegidos = await mostrarInvitarAmigos(
      context,
      plan: plan,
      amigos: candidatos,
    );
    if (elegidos == null || elegidos.isEmpty) return;
    final hechas = await amistades.invitarAmigos(
      anfitrion: yo,
      plan: plan,
      amigos: elegidos,
    );
    mensaje(
      hechas.isEmpty
          ? 'Ya les habías invitado.'
          : hechas.length == 1
          ? '¡Invitación enviada!'
          : '¡Invitaciones enviadas!',
    );
  } on AmistadException catch (e) {
    mensaje(e.mensaje);
  } catch (e) {
    // El motivo real sale en la consola del navegador (F12)
    debugPrint('Error al invitar a un plan: $e');
    mensaje(
      e.toString().contains('permission-denied')
          ? 'No se ha podido invitar: no hay permiso (reglas de Firebase).'
          : 'No se ha podido invitar. Inténtalo otra vez.',
    );
  }
}
