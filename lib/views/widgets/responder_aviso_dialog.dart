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

/// HU 37.2: ventana del aviso de una petición de amistad o de una invitación
/// a un plan. Aquí el alumno contesta "Sí" o "Ahora no". Devuelve un texto
/// para enseñar al cerrar (por ejemplo "¡Ya sois amigos!"), o null.
Future<String?> mostrarRespuestaAviso(
  BuildContext context, {
  required Notificacion noti,
  required Usuario yo,
  Usuario? emisor,
  AmistadRepository? repositorio,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _RespuestaAviso(
      noti: noti,
      yo: yo,
      emisor: emisor,
      repo: repositorio ?? AmistadRepository(),
    ),
  );
}

class _RespuestaAviso extends StatefulWidget {
  const _RespuestaAviso({
    required this.noti,
    required this.yo,
    required this.emisor,
    required this.repo,
  });

  final Notificacion noti;
  final Usuario yo;
  final Usuario? emisor;
  final AmistadRepository repo;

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
    if (i!.estaAceptada) return '¡Ya vas a este plan!';
    if (i.estaRechazada) return 'Dijiste «ahora no».';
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
            : 'Hecho.';
      } else {
        await widget.repo.responderInvitacion(
          invitacion: _invitacion!,
          yo: widget.yo,
          aceptar: aceptar,
        );
        mensaje = aceptar
            ? '¡Apuntado! Lo verás en tu agenda.'
            : 'Hecho.';
      }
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
    final texto = noti.mensaje.trim().isNotEmpty ? noti.mensaje.trim() : noti.titulo;
    final contestado = _cargando ? null : _yaContestado;
    final puedeContestar = !_cargando && contestado == null;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PictogramaImagen(
                consulta: _esAmistad ? 'amigo' : (_invitacion?.tareaNombre ?? 'invitación'),
                size: 160,
                iconoReserva: Icons.groups_rounded,
              ),
              const SizedBox(height: 16),
              Text(
                texto,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  color: p.textDark,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AvatarUsuario(
                    nombre: widget.emisor?.nombre ?? noti.emisorNombre ?? '?',
                    fotoUrl: widget.emisor?.fotoUrl,
                    size: 56,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    noti.emisorNombre ?? '',
                    style: TextStyle(fontSize: 20, color: p.textSoft),
                  ),
                ],
              ),
              const SizedBox(height: 20),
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
                    fontSize: 24,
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
                    style: TextStyle(fontSize: 20, color: Colors.red.shade700),
                  ),
                  const SizedBox(height: 12),
                ],
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => AudioService().leerTexto(texto),
                        icon: const Icon(Icons.volume_up_outlined, size: 28),
                        label: const Text('Escuchar', style: TextStyle(fontSize: 20)),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(62),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _enviando || !puedeContestar
                            ? null
                            : () => _responder(false),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(66),
                        ),
                        child: const Text(
                          'AHORA NO',
                          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: _enviando || !puedeContestar
                            ? null
                            : () => _responder(true),
                        style: FilledButton.styleFrom(
                          backgroundColor: p.greenDark,
                          minimumSize: const Size.fromHeight(66),
                        ),
                        child: const Text(
                          'SÍ',
                          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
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
      minimumSize: const Size.fromHeight(62),
    ),
    child: const Text(
      'ENTENDIDO',
      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
    ),
  );
}
