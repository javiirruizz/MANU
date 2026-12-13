import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show setEquals;
import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../data/amistad_repository.dart';
import '../../data/tarea_repository.dart';
import '../../data/usuario_repository.dart';
import '../../models/invitacion_plan.dart';
import '../../models/solicitud_amistad.dart';
import '../../models/tarea.dart';
import '../../models/usuario.dart';
import '../widgets/avatar_usuario.dart';
import '../widgets/invitar_amigos_dialog.dart';
import '../widgets/lista_paginada.dart';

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
    this.ahora,
  });

  final Usuario yo;

  /// Solo para pruebas: repositorios y reloj alternativos.
  final AmistadRepository? amistades;
  final UsuarioRepository? usuarios;
  final TareaRepository? tareas;
  final DateTime Function()? ahora;

  @override
  State<MiTiempoLibrePage> createState() => _MiTiempoLibrePageState();
}

class _MiTiempoLibrePageState extends State<MiTiempoLibrePage> {
  late final AmistadRepository _amistades =
      widget.amistades ?? AmistadRepository();
  late final UsuarioRepository _usuariosRepo =
      widget.usuarios ?? UsuarioRepository();
  late final TareaRepository _tareasRepo = widget.tareas ?? TareaRepository();
  late final DateTime Function() _ahora = widget.ahora ?? DateTime.now;

  final List<StreamSubscription<dynamic>> _subs = [];

  /// El alumno tal como está ahora en la base de datos (su acceso puede haber cambiado).
  late Usuario _yo = widget.yo;
  List<Usuario> _red = const [];
  List<SolicitudAmistad> _solicitudes = const [];
  List<InvitacionPlan> _enviadas = const [];
  List<Tarea> _tareas = const [];
  Set<String> _amigosYaCopiados = {};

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
          bottom: TabBar(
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
                text: peticiones > 0
                    ? 'Mis amigos ($peticiones)'
                    : 'Mis amigos',
              ),
            ],
          ),
        ),
        body: SafeArea(
          child: TabBarView(children: [_pestanaPlanes(p), _pestanaAmigos(p)]),
        ),
      ),
    );
  }

  // ------------------------------------------------------------ Mis planes

  Widget _pestanaPlanes(AppPalette p) {
    final ahora = _ahora();
    final planes = _tareas
        .where((t) => AmistadRepository.esPlanInvitable(t, _yo.id, ahora))
        .toList();
    if (planes.isEmpty) {
      return _Vacio(
        icono: Icons.event_note_rounded,
        texto:
            'Todavía no tienes planes para invitar.\n'
            'Crea una tarea para esta tarde con «Nueva tarea» y vuelve aquí.',
      );
    }
    // Un plan por página; se pasa de uno a otro con las flechas
    return ListaPaginada(
      etiquetaAnterior: 'Plan anterior',
      etiquetaSiguiente: 'Plan siguiente',
      elementos: [
        for (final plan in planes)
          ElementoPagina.pagina(
            child: _TarjetaPlan(
              plan: plan,
              invitaciones: _enviadas
                  .where((v) => v.tareaId == plan.id)
                  .toList(),
              onInvitar: () => _invitar(plan),
              onResponderAlternativa: _responderAlternativa,
            ),
          ),
      ],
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
  const _Vacio({required this.icono, required this.texto});

  final IconData icono;
  final String texto;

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
    this.acciones = const [],
  });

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
    required this.invitaciones,
    required this.onInvitar,
    required this.onResponderAlternativa,
  });

  final Tarea plan;
  final List<InvitacionPlan> invitaciones;
  final VoidCallback onInvitar;
  final void Function(InvitacionPlan invitacion, bool aceptar)
  onResponderAlternativa;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.divider, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            plan.nombre,
            style: TextStyle(
              fontSize: context.letra(Letra.destacado),
              fontWeight: FontWeight.w800,
              color: p.textDark,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            plan.lugar.isEmpty
                ? plan.tramoHorario
                : '${plan.tramoHorario} · ${plan.lugar}',
            style: TextStyle(
              fontSize: context.letra(Letra.detalle),
              color: p.textSoft,
            ),
          ),
          if (invitaciones.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [for (final i in invitaciones) _EtiquetaInvitado(i)],
            ),
          ],
          // HU 39: alternativas de los amigos que esperan tu respuesta
          for (final i in invitaciones.where((v) => v.estaContrapropuesta))
            _AlternativaPropuesta(
              invitacion: i,
              onResponder: (aceptar) => onResponderAlternativa(i, aceptar),
            ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onInvitar,
            icon: const Icon(Icons.person_add_alt_1_rounded),
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 60),
              padding: const EdgeInsets.symmetric(horizontal: 24),
            ),
            label: Text(
              'Invitar amigos',
              style: TextStyle(
                fontSize: context.letra(Letra.detalle),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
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
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.orangeSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.swap_horiz_rounded, color: p.orange, size: 30),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${invitacion.invitadoNombre} propone: '
                  '${invitacion.textoPlanFinal}',
                  style: TextStyle(
                    fontSize: context.letra(Letra.detalle),
                    fontWeight: FontWeight.w800,
                    color: p.textDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(
                onPressed: () => onResponder(true),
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
                onPressed: () => onResponder(false),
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
        ],
      ),
    );
  }
}
