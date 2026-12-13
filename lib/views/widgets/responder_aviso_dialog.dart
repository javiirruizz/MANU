import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../data/amistad_repository.dart';
import '../../data/audio_service.dart';
import '../../models/invitacion_plan.dart';
import '../../models/notificacion.dart';
import '../../models/solicitud_amistad.dart';
import '../../models/usuario.dart';
import 'avatar_usuario.dart';
import 'pictograma_imagen.dart';

/// HU 37.2 / HU 38: diálogo accesible para responder a una petición de amistad
/// o una invitación a un plan usando pictogramas pulgar arriba/abajo y colores
/// semáforo (verde ACEPTAR / rojo RECHAZAR).
Future<String?> mostrarRespuestaAviso(
  BuildContext context, {
  required Notificacion noti,
  required Usuario yo,
  Usuario? emisor,
  AmistadRepository? repositorio,
  AudioService? audio,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _RespuestaAviso(
      noti: noti,
      yo: yo,
      emisor: emisor,
      repo: repositorio ?? AmistadRepository(),
      audio: audio ?? AudioService(),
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
      debugPrint('No se pudo cargar el aviso ${widget.noti.idNotificacion}: $e');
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
    if (i!.estaAceptada) return '¡Plan aceptado! Ya está en tu agenda personal.';
    if (i.estaRechazada) return 'Has rechazado este plan.';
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

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final noti = widget.noti;
    final texto =
        noti.mensaje.trim().isNotEmpty ? noti.mensaje.trim() : noti.titulo;
    final contestado = _cargando ? null : _yaContestado;
    final puedeContestar = !_cargando && contestado == null;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PictogramaImagen(
                consulta:
                    _esAmistad ? 'amigo' : (_invitacion?.tareaNombre ?? 'parque'),
                size: 130,
                iconoReserva: Icons.groups_rounded,
              ),
              const SizedBox(height: 14),
              Text(
                texto,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: p.textDark,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AvatarUsuario(
                    nombre: widget.emisor?.nombre ?? noti.emisorNombre ?? '?',
                    fotoUrl: widget.emisor?.fotoUrl,
                    size: 50,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    noti.emisorNombre ?? '',
                    style: TextStyle(fontSize: 20, color: p.textSoft),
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
                Text(
                  contestado,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: p.textSoft,
                  ),
                ),
                const SizedBox(height: 16),
                _botonEntendido(p),
              ] else ...[
                if (_error != null) ...[
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 18, color: Colors.red.shade700),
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
                            : 'Añadir a mi agenda',
                        color: p.greenDark,
                        etiquetaSemantica: _esAmistad
                            ? 'Aceptar amistad'
                            : 'Aceptar invitación y añadir a mi agenda',
                        habilitado: !_enviando && puedeContestar,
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
                        etiquetaSemantica: 'Rechazar invitación',
                        habilitado: !_enviando && puedeContestar,
                        onTap: () => _responder(false),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => widget.audio.leerTexto(texto),
                        icon: const Icon(Icons.volume_up_outlined, size: 28),
                        label: const Text(
                          'Escuchar',
                          style: TextStyle(fontSize: 20),
                        ),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(58),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: _botonEntendido(p)),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _botonEntendido(AppPalette p) => FilledButton(
    onPressed: () => Navigator.of(context).pop(),
    style: FilledButton.styleFrom(
      backgroundColor: p.primary,
      minimumSize: const Size.fromHeight(58),
    ),
    child: const Text(
      'ENTENDIDO',
      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
    ),
  );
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
  });

  final IconData icono;
  final String titulo;
  final String subtitulo;
  final Color color;
  final String etiquetaSemantica;
  final bool habilitado;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: habilitado,
      label: etiquetaSemantica,
      child: Material(
        color: habilitado ? color : color.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: habilitado ? onTap : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 92),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Column(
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
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitulo,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 15,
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
