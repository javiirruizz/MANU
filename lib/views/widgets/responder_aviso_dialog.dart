import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../data/amistad_repository.dart';
import '../../data/audio_service.dart';
import '../../models/invitacion_plan.dart';
import '../../models/notificacion.dart';
import '../../models/solicitud_amistad.dart';
import '../../models/usuario.dart';
import 'avatar_usuario.dart';
import 'pictograma_imagen.dart';
import 'proponer_alternativa_dialog.dart';

/// HU 37.2 / HU 38: pantalla accesible para responder a una petición de amistad
/// o una invitación a un plan usando pictogramas pulgar arriba/abajo y colores
/// semáforo (verde ACEPTAR / rojo RECHAZAR), sin ventana emergente ni scroll.
/// Devuelve un texto para enseñar al cerrar, o null.
///
/// HU 39: en una invitación también puede "Proponer otra cosa" (otra
/// actividad u otro lugar). Quien invitó recibe esa alternativa como aviso y
/// la contesta aquí mismo.
Future<String?> mostrarRespuestaAviso(
  BuildContext context, {
  required Notificacion noti,
  required Usuario yo,
  Usuario? emisor,
  AmistadRepository? repositorio,
  AudioService? audio,
}) {
  // Una pantalla entera, no una ventana emergente
  final soloPicto = context.soloPictogramas;
  return Navigator.of(context).push<String>(
    MaterialPageRoute(
      builder: (_) => SoloPictogramasScope(
        activo: soloPicto,
        child: _RespuestaAviso(
          noti: noti,
          yo: yo,
          emisor: emisor,
          repo: repositorio ?? AmistadRepository(),
          audio: audio ?? AudioService(),
        ),
      ),
    ),
  );
}

class _RespuestaAviso extends StatefulWidget {
  const _RespuestaAviso({
    required this.noti,
    required this.yo,
    required this.emisor,
    required this.repo,
    required this.audio,
  });

  final Notificacion noti;
  final Usuario yo;
  final Usuario? emisor;
  final AmistadRepository repo;
  final AudioService audio;

  @override
  State<_RespuestaAviso> createState() => _RespuestaAvisoState();
}

class _RespuestaAvisoState extends State<_RespuestaAviso> {
  bool _cargando = true;
  bool _enviando = false;
  String? _error;
  SolicitudAmistad? _solicitud;
  InvitacionPlan? _invitacion;

  bool get _esAmistad => widget.noti.esSolicitudAmistad;
  bool get _esContrapropuesta => widget.noti.esContrapropuestaPlan;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final id = widget.noti.referenciaId ?? '';
    try {
      if (id.isNotEmpty) {
        if (_esAmistad) {
          _solicitud = await widget.repo.obtenerSolicitud(id);
        } else {
          _invitacion = await widget.repo.obtenerInvitacion(id);
        }
      }
    } catch (e) {
      debugPrint(
        'No se pudo cargar el aviso ${widget.noti.idNotificacion}: $e',
      );
    }
    if (mounted) setState(() => _cargando = false);
  }

  /// null = todavía se puede contestar; si no, lo que hay que decirle.
  String? get _yaContestado {
    final s = _solicitud;
    final i = _invitacion;
    if (s == null && i == null) return 'Esto ya no está disponible.';
    if (s != null) {
      if (s.estaAceptada) return '¡Ya sois amigos!';
      if (s.estaRechazada) return 'Dijiste «ahora no».';
      return null;
    }
    return _esContrapropuesta
        ? _yaContestadoPorAnfitrion(i!)
        : _yaContestadoPorInvitado(i!);
  }

  String? _yaContestadoPorInvitado(InvitacionPlan i) {
    if (i.estaAceptada) return '¡Plan aceptado! Ya está en tu agenda personal.';
    if (i.estaRechazada) return 'Has rechazado este plan.';
    if (i.estaContrapropuesta) {
      return 'Has propuesto otra cosa. Espera a que ${i.anfitrionNombre} conteste.';
    }
    if (i.estaContrapropuestaRechazada) {
      return '${i.anfitrionNombre} ha dicho «ahora no» a tu propuesta.';
    }
    if (i.haCaducado(DateTime.now())) return 'Este plan ya ha pasado.';
    return null;
  }

  String? _yaContestadoPorAnfitrion(InvitacionPlan i) {
    if (i.estaAceptada) return '¡El plan ya está cambiado!';
    if (i.estaContrapropuestaRechazada) return 'Has rechazado esta propuesta.';
    if (!i.estaContrapropuesta) return 'Esta propuesta ya no está disponible.';
    if (i.haCaducado(DateTime.now())) return 'Este plan ya ha pasado.';
    return null;
  }

  Future<void> _responder(bool aceptar) async {
    setState(() {
      _enviando = true;
      _error = null;
    });
    try {
      String mensaje;
      if (_esAmistad) {
        await widget.repo.responderSolicitud(
          solicitud: _solicitud!,
          yo: widget.yo,
          aceptar: aceptar,
        );
        mensaje = aceptar
            ? '¡Ahora ${_solicitud!.solicitanteNombre} y tú sois amigos!'
            : 'De acuerdo, hemos respondido con respeto.';
      } else if (_esContrapropuesta) {
        await widget.repo.responderContrapropuesta(
          invitacion: _invitacion!,
          yo: widget.yo,
          aceptar: aceptar,
        );
        mensaje = aceptar
            ? '¡Plan cambiado! Lo veréis los dos en vuestra agenda.'
            : 'De acuerdo, el plan se mantiene como estaba.';
      } else {
        await widget.repo.responderInvitacion(
          invitacion: _invitacion!,
          yo: widget.yo,
          aceptar: aceptar,
        );
        mensaje = aceptar
            ? '¡Genial! Hemos añadido el plan a tu agenda personal.'
            : 'De acuerdo. Hemos enviado un aviso respetuoso a ${_invitacion!.anfitrionNombre}.';
      }
      widget.audio.leerTexto(mensaje).then((_) {}, onError: (_) {});
      if (mounted) Navigator.of(context).pop(mensaje);
    } on AmistadException catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } catch (e) {
      debugPrint('Error al contestar un aviso: $e');
      if (mounted) {
        setState(() => _error = 'No se ha podido guardar. Inténtalo otra vez.');
      }
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  /// HU 39: en vez de sí o no, el invitado propone otra actividad u otro lugar.
  Future<void> _proponer() async {
    final invitacion = _invitacion;
    if (invitacion == null) return;
    final alternativa = await mostrarProponerAlternativa(
      context,
      invitacion: invitacion,
      audio: widget.audio,
    );
    if (alternativa == null || !mounted) return;
    setState(() {
      _enviando = true;
      _error = null;
    });
    try {
      await widget.repo.proponerAlternativa(
        invitacion: invitacion,
        yo: widget.yo,
        actividad: alternativa.actividad,
        lugar: alternativa.lugar,
      );
      final mensaje = '¡Propuesta enviada a ${invitacion.anfitrionNombre}!';
      widget.audio.leerTexto(mensaje).then((_) {}, onError: (_) {});
      if (mounted) {
        Navigator.of(context).pop(mensaje);
      }
    } on AmistadException catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } catch (e) {
      debugPrint('Error al proponer una alternativa: $e');
      if (mounted) {
        setState(() => _error = 'No se ha podido enviar. Inténtalo otra vez.');
      }
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final soloPicto = context.soloPictogramas;
    final noti = widget.noti;
    final invitacion = _invitacion;
    final texto = noti.mensaje.trim().isNotEmpty
        ? noti.mensaje.trim()
        : noti.titulo;
    final contestado = _cargando ? null : _yaContestado;
    final puedeContestar = !_cargando && contestado == null;

    final titulo = _esAmistad
        ? 'Petición de amistad'
        : (_esContrapropuesta ? 'Otra propuesta' : 'Invitación');
    final iconoTitulo = _esAmistad
        ? Icons.groups_rounded
        : (_esContrapropuesta
              ? Icons.swap_horiz_rounded
              : Icons.celebration_outlined);
    final nombreEmisor =
        widget.emisor?.nombre ?? noti.emisorNombre ?? 'un amigo';
    final lectura = '$texto. Te lo envía $nombreEmisor.';

    // Sin scroll: si el contenido no cabe, se encoge lo justo
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        title: soloPicto
            ? Semantics(
                label: titulo,
                child: Icon(iconoTitulo, color: p.primary, size: 32),
              )
            : Text(
                titulo,
                style: TextStyle(
                  color: p.primary,
                  fontWeight: FontWeight.w800,
                  fontSize: context.letra(Letra.destacado),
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
                    width: c.maxWidth - 48,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PictogramaImagen(
                          decorativa: true,
                          consulta: _esAmistad
                              ? 'amigo'
                              : ((_esContrapropuesta
                                        ? invitacion?.actividadFinal
                                        : invitacion?.tareaNombre) ??
                                    'parque'),
                          size: soloPicto ? 170 : 130,
                          iconoReserva: Icons.groups_rounded,
                        ),
                        const SizedBox(height: 12),
                        if (!soloPicto) ...[
                          Text(
                            texto,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: context.letra(Letra.destacado),
                              fontWeight: FontWeight.w800,
                              color: p.textDark,
                            ),
                          ),
                          if (_esContrapropuesta &&
                              !_cargando &&
                              invitacion != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              invitacion.lugar.isEmpty
                                  ? 'Tu plan: ${invitacion.tareaNombre}'
                                  : 'Tu plan: ${invitacion.tareaNombre} · ${invitacion.lugar}',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: context.letra(Letra.normal),
                                color: p.textSoft,
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                        ],
                        if (soloPicto)
                          Semantics(
                            container: true,
                            button: true,
                            label: noti.emisorNombre ?? 'Un amigo',
                            excludeSemantics: true,
                            onTap: () => widget.audio.leerTexto(
                              'Te lo envía $nombreEmisor',
                            ),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(40),
                              onTap: () => widget.audio.leerTexto(
                                'Te lo envía $nombreEmisor',
                              ),
                              child: AvatarUsuario(
                                nombre:
                                    widget.emisor?.nombre ??
                                    noti.emisorNombre ??
                                    '?',
                                fotoUrl: widget.emisor?.fotoUrl,
                                size: 68,
                              ),
                            ),
                          )
                        else
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              AvatarUsuario(
                                nombre:
                                    widget.emisor?.nombre ??
                                    noti.emisorNombre ??
                                    '?',
                                fotoUrl: widget.emisor?.fotoUrl,
                                size: 52,
                              ),
                              const SizedBox(width: 12),
                              Text(
                                noti.emisorNombre ?? '',
                                style: TextStyle(
                                  fontSize: context.letra(Letra.normal),
                                  color: p.textSoft,
                                ),
                              ),
                            ],
                          ),
                        const SizedBox(height: 18),
                        if (_cargando)
                          const Padding(
                            padding: EdgeInsets.all(12),
                            child: CircularProgressIndicator(),
                          )
                        else if (contestado != null) ...[
                          if (soloPicto)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Semantics(
                                  label: contestado,
                                  child: Icon(
                                    (_solicitud?.estaAceptada == true ||
                                            invitacion?.estaAceptada == true)
                                        ? Icons.check_circle_rounded
                                        : (invitacion?.estaContrapropuesta ==
                                                  true &&
                                              !_esContrapropuesta)
                                        ? Icons.hourglass_top_rounded
                                        : Icons.cancel_rounded,
                                    size: 52,
                                    color:
                                        (_solicitud?.estaAceptada == true ||
                                            invitacion?.estaAceptada == true)
                                        ? p.greenDark
                                        : (invitacion?.estaContrapropuesta ==
                                                  true &&
                                              !_esContrapropuesta)
                                        ? p.orange
                                        : p.textSoft,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Semantics(
                                  container: true,
                                  button: true,
                                  label: 'Escuchar estado',
                                  excludeSemantics: true,
                                  onTap: () =>
                                      widget.audio.leerTexto(contestado),
                                  child: Material(
                                    color: p.green,
                                    shape: const CircleBorder(),
                                    child: InkWell(
                                      customBorder: const CircleBorder(),
                                      onTap: () =>
                                          widget.audio.leerTexto(contestado),
                                      child: const SizedBox(
                                        width: 56,
                                        height: 56,
                                        child: Icon(
                                          Icons.volume_up_rounded,
                                          color: Colors.white,
                                          size: 32,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            )
                          else
                            Text(
                              contestado,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: context.letra(Letra.normal),
                                fontWeight: FontWeight.w700,
                                color: p.textSoft,
                              ),
                            ),
                          const SizedBox(height: 16),
                          _botonEntendido(p, soloPicto),
                        ] else ...[
                          if (_error != null) ...[
                            if (soloPicto)
                              Semantics(
                                label: _error!,
                                child: Icon(
                                  Icons.error_outline_rounded,
                                  size: 36,
                                  color: Colors.red.shade700,
                                ),
                              )
                            else
                              Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: context.letra(Letra.detalle),
                                  color: Colors.red.shade700,
                                ),
                              ),
                            const SizedBox(height: 10),
                          ],
                          Row(
                            children: [
                              Expanded(
                                child: _BotonSemaforoRespuesta(
                                  icono: Icons.thumb_up_rounded,
                                  titulo: 'ACEPTAR',
                                  subtitulo: _esAmistad
                                      ? 'Sí, ser amigos'
                                      : (_esContrapropuesta
                                            ? 'Cambiar plan'
                                            : 'Añadir a mi agenda'),
                                  color: p.greenDark,
                                  etiquetaSemantica: _esAmistad
                                      ? 'Aceptar amistad'
                                      : (_esContrapropuesta
                                            ? 'Aceptar cambio de plan'
                                            : 'Aceptar invitación y añadir a mi agenda'),
                                  habilitado: !_enviando && puedeContestar,
                                  soloPictogramas: soloPicto,
                                  onTap: () => _responder(true),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: _BotonSemaforoRespuesta(
                                  icono: Icons.thumb_down_rounded,
                                  titulo: 'RECHAZAR',
                                  subtitulo: 'Ahora no',
                                  color: Colors.red.shade700,
                                  etiquetaSemantica: _esContrapropuesta
                                      ? 'Rechazar cambio de plan'
                                      : 'Rechazar invitación',
                                  habilitado: !_enviando && puedeContestar,
                                  soloPictogramas: soloPicto,
                                  onTap: () => _responder(false),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (soloPicto)
                            Row(
                              children: [
                                Expanded(
                                  child: Semantics(
                                    container: true,
                                    button: true,
                                    label: 'Escuchar',
                                    excludeSemantics: true,
                                    onTap: () =>
                                        widget.audio.leerTexto(lectura),
                                    child: OutlinedButton(
                                      onPressed: () =>
                                          widget.audio.leerTexto(lectura),
                                      style: OutlinedButton.styleFrom(
                                        backgroundColor: p.greenSoft,
                                        minimumSize: const Size.fromHeight(58),
                                      ),
                                      child: Icon(
                                        Icons.volume_up_rounded,
                                        size: 32,
                                        color: p.greenDark,
                                      ),
                                    ),
                                  ),
                                ),
                                if (!_esAmistad && !_esContrapropuesta) ...[
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Semantics(
                                      container: true,
                                      button: true,
                                      enabled: !_enviando && puedeContestar,
                                      label: 'Proponer otra cosa',
                                      excludeSemantics: true,
                                      onTap: _enviando || !puedeContestar
                                          ? null
                                          : _proponer,
                                      child: OutlinedButton(
                                        onPressed: _enviando || !puedeContestar
                                            ? null
                                            : _proponer,
                                        style: OutlinedButton.styleFrom(
                                          minimumSize: const Size.fromHeight(
                                            58,
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.swap_horiz_rounded,
                                          size: 32,
                                          color: p.orange,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                                const SizedBox(width: 12),
                                Expanded(child: _botonEntendido(p, true)),
                              ],
                            )
                          else ...[
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () =>
                                        widget.audio.leerTexto(texto),
                                    icon: const Icon(
                                      Icons.volume_up_outlined,
                                      size: 28,
                                    ),
                                    label: Text(
                                      'Escuchar',
                                      style: TextStyle(
                                        fontSize: context.letra(Letra.normal),
                                      ),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size.fromHeight(58),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(child: _botonEntendido(p, false)),
                              ],
                            ),
                            // HU 39: solo en las invitaciones a un plan
                            if (!_esAmistad && !_esContrapropuesta) ...[
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: _enviando || !puedeContestar
                                          ? null
                                          : _proponer,
                                      icon: const Icon(
                                        Icons.swap_horiz_rounded,
                                        size: 30,
                                      ),
                                      label: Text(
                                        'PROPONER OTRA COSA',
                                        style: TextStyle(
                                          fontSize: context.letra(Letra.normal),
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size.fromHeight(62),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ],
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

  Widget _botonEntendido(AppPalette p, bool soloPicto) {
    if (soloPicto) {
      return Semantics(
        container: true,
        button: true,
        label: 'Entendido',
        excludeSemantics: true,
        onTap: () => Navigator.of(context).pop(),
        child: FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          style: FilledButton.styleFrom(
            backgroundColor: p.primary,
            minimumSize: const Size.fromHeight(58),
          ),
          child: const Icon(Icons.check_rounded, size: 34),
        ),
      );
    }
    return FilledButton(
      onPressed: () => Navigator.of(context).pop(),
      style: FilledButton.styleFrom(
        backgroundColor: p.primary,
        minimumSize: const Size.fromHeight(52),
      ),
      child: Text(
        'ENTENDIDO',
        style: TextStyle(
          fontSize: context.letra(Letra.normal),
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _BotonSemaforoRespuesta extends StatelessWidget {
  const _BotonSemaforoRespuesta({
    required this.icono,
    required this.titulo,
    required this.subtitulo,
    required this.color,
    required this.etiquetaSemantica,
    required this.habilitado,
    required this.onTap,
    this.soloPictogramas = false,
  });

  final IconData icono;
  final String titulo;
  final String subtitulo;
  final Color color;
  final String etiquetaSemantica;
  final bool habilitado;
  final VoidCallback onTap;
  final bool soloPictogramas;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      onTap: habilitado ? onTap : null,
      button: true,
      enabled: habilitado,
      label: etiquetaSemantica,
      excludeSemantics: soloPictogramas,
      child: Material(
        color: habilitado ? color : color.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: habilitado ? onTap : null,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: soloPictogramas ? 96 : 84),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: soloPictogramas
                  ? Center(
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(icono, color: color, size: 44),
                      ),
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(icono, color: color, size: 32),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          titulo,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: context.letra(Letra.normal),
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitulo,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: context.letra(Letra.detalle),
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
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
