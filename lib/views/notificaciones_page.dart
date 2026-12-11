import 'package:material_ui/material_ui.dart';

import '../core/app_theme.dart';
import '../data/audio_service.dart';
import '../data/notificacion_repository.dart';
import '../data/tarea_repository.dart';
import '../data/usuario_repository.dart';
import '../models/notificacion.dart';
import '../models/usuario.dart';
import 'widgets/avatar_usuario.dart';
import 'widgets/pictograma_imagen.dart';

/// HU 36: bandeja de entrada del alumno.
class NotificacionesPage extends StatefulWidget {
  const NotificacionesPage({
    super.key,
    required this.alumno,
    this.servicio,
    this.usuarioRepository,
    this.tareaRepository,
    this.audio,
  });

  final Usuario alumno;
  final NotificacionService? servicio;
  final UsuarioRepository? usuarioRepository;
  final TareaRepository? tareaRepository;
  final AudioService? audio;

  @override
  State<NotificacionesPage> createState() => _NotificacionesPageState();
}

class _NotificacionesPageState extends State<NotificacionesPage> {
  late final NotificacionService _servicio =
      widget.servicio ?? NotificacionService();
  late final UsuarioRepository _usuarioRepo =
      widget.usuarioRepository ?? UsuarioRepository();
  late final TareaRepository _tareaRepo =
      widget.tareaRepository ?? TareaRepository();
  late final AudioService _audio = widget.audio ?? AudioService();
  final _emisores = <String, Future<Usuario?>>{};

  Future<Usuario?> _emisor(String? id) {
    if (id == null || id.isEmpty) return Future.value(null);
    return _emisores.putIfAbsent(
      id,
      () => _usuarioRepo.obtenerUsuarioPorId(id),
    );
  }

  Future<void> _abrir(Notificacion n) async {
    // Al abrirlo pasa de "No leído" a "Leído"
    _servicio.marcarComoLeida(n.idNotificacion, widget.alumno.id);
    final emisor = await _emisor(n.emisorId);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => _DetalleAviso(
        noti: n,
        alumno: widget.alumno,
        emisor: emisor,
        servicio: _servicio,
        tareaRepo: _tareaRepo,
        audio: _audio,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Mis avisos',
          style: TextStyle(
            color: p.primary,
            fontWeight: FontWeight.w800,
            fontSize: 26,
          ),
        ),
      ),
      body: SafeArea(
        child: StreamBuilder<List<Notificacion>>(
          stream: _servicio.watchNotificacionesAlumno(widget.alumno.id),
          builder: (context, snap) {
            if (snap.hasError) {
              return const Center(
                child: Text(
                  'No se pudieron cargar los avisos.',
                  style: TextStyle(fontSize: 20),
                ),
              );
            }
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final lista = snap.data!;
            if (lista.isEmpty) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.mark_email_read_outlined,
                      size: 80,
                      color: p.textSoft,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'No tienes avisos.',
                      style: TextStyle(fontSize: 24, color: p.textSoft),
                    ),
                  ],
                ),
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: lista.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, i) {
                final n = lista[i];
                return _FilaAviso(
                  noti: n,
                  leida: n.estaLeidaPor(widget.alumno.id),
                  emisor: _emisor(n.emisorId),
                  onTap: () => _abrir(n),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _FilaAviso extends StatelessWidget {
  const _FilaAviso({
    required this.noti,
    required this.leida,
    required this.emisor,
    required this.onTap,
  });

  final Notificacion noti;
  final bool leida;
  final Future<Usuario?> emisor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: leida ? p.surface : p.cardTint,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: leida ? p.divider : p.primary,
              width: leida ? 1.5 : 3,
            ),
          ),
          child: Row(
            children: [
              PictogramaImagen(
                url: noti.pictogramaUrl,
                id: noti.pictogramaId,
                consulta: noti.mensaje.isEmpty ? noti.titulo : noti.mensaje,
                size: 96,
                iconoReserva: Icons.notifications_outlined,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (noti.esInvitacionOcio) ...[
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          _ChipTipoAviso(
                            icono: Icons.celebration_outlined,
                            texto: 'Invitación',
                            fondo: p.greenSoft,
                            colorTexto: p.greenDark,
                          ),
                          if (noti.estaPendienteInvitacion)
                            _ChipTipoAviso(
                              icono: Icons.hourglass_top_rounded,
                              texto: 'Por responder',
                              fondo: p.orangeSoft,
                              colorTexto: p.orange,
                            )
                          else if (noti.estaAceptadaInvitacion)
                            _ChipTipoAviso(
                              icono: Icons.thumb_up_rounded,
                              texto: 'Aceptada',
                              fondo: p.greenSoft,
                              colorTexto: p.greenDark,
                            )
                          else if (noti.estaRechazadaInvitacion)
                            _ChipTipoAviso(
                              icono: Icons.thumb_down_rounded,
                              texto: 'Rechazada',
                              fondo: Colors.red.shade50,
                              colorTexto: Colors.red.shade700,
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                    ] else if (noti.esRespuestaInvitacionOcio) ...[
                      _ChipTipoAviso(
                        icono: Icons.mark_chat_read_outlined,
                        texto: 'Respuesta',
                        fondo: p.badge,
                        colorTexto: p.primary,
                      ),
                      const SizedBox(height: 6),
                    ],
                    Text(
                      _textoAviso(noti),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: leida ? FontWeight.w600 : FontWeight.w800,
                        color: p.textDark,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        FutureBuilder<Usuario?>(
                          future: emisor,
                          builder: (_, s) => AvatarUsuario(
                            nombre: s.data?.nombre ?? noti.emisorNombre ?? '?',
                            fotoUrl: s.data?.fotoUrl,
                            size: 40,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            noti.emisorNombre ?? 'Tu profesor',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 18, color: p.textSoft),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: leida ? p.greenSoft : p.primary,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      leida ? Icons.drafts_outlined : Icons.mark_email_unread,
                      color: leida ? p.greenDark : Colors.white,
                      size: 24,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      leida ? 'Leído' : 'No leído',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: leida ? p.greenDark : Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChipTipoAviso extends StatelessWidget {
  const _ChipTipoAviso({
    required this.icono,
    required this.texto,
    required this.fondo,
    required this.colorTexto,
  });

  final IconData icono;
  final String texto;
  final Color fondo;
  final Color colorTexto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 18, color: colorTexto),
          const SizedBox(width: 6),
          Text(
            texto,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: colorTexto,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetalleAviso extends StatefulWidget {
  const _DetalleAviso({
    required this.noti,
    required this.alumno,
    required this.emisor,
    required this.servicio,
    required this.tareaRepo,
    required this.audio,
  });

  final Notificacion noti;
  final Usuario alumno;
  final Usuario? emisor;
  final NotificacionService servicio;
  final TareaRepository tareaRepo;
  final AudioService audio;

  @override
  State<_DetalleAviso> createState() => _DetalleAvisoState();
}

class _DetalleAvisoState extends State<_DetalleAviso> {
  late String? _estadoInvitacion = widget.noti.estadoInvitacion;
  bool _procesando = false;

  bool get _esPendiente =>
      widget.noti.esInvitacionOcio &&
      (_estadoInvitacion == null ||
          _estadoInvitacion == Notificacion.estadoInvitacionPendiente);

  bool get _estaAceptada =>
      widget.noti.esInvitacionOcio &&
      _estadoInvitacion == Notificacion.estadoInvitacionAceptada;

  bool get _estaRechazada =>
      widget.noti.esInvitacionOcio &&
      _estadoInvitacion == Notificacion.estadoInvitacionRechazada;

  Future<void> _responder(bool aceptar) async {
    if (_procesando) return;
    setState(() => _procesando = true);

    final error = await widget.servicio.responderInvitacionOcio(
      invitacion: widget.noti,
      receptor: widget.alumno,
      aceptar: aceptar,
      tareaRepository: widget.tareaRepo,
    );
    if (!mounted) return;

    if (error != null) {
      setState(() => _procesando = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error, style: const TextStyle(fontSize: 16)),
          backgroundColor: Colors.red.shade700,
        ),
      );
      return;
    }

    final nuevoEstado = aceptar
        ? Notificacion.estadoInvitacionAceptada
        : Notificacion.estadoInvitacionRechazada;
    setState(() {
      _estadoInvitacion = nuevoEstado;
      _procesando = false;
    });

    final amigo = widget.noti.emisorNombre ?? 'tu amigo';
    final locucion = aceptar
        ? '¡Genial! Hemos añadido el plan a tu agenda personal.'
        : 'De acuerdo. Hemos enviado un aviso respetuoso a $amigo.';
    widget.audio.leerTexto(locucion).then((_) {}, onError: (_) {});

    final p = context.palette;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(locucion, style: const TextStyle(fontSize: 16)),
        backgroundColor: aceptar ? p.greenDark : Colors.red.shade700,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final noti = widget.noti;
    final emisor = widget.emisor;
    final amigo = noti.emisorNombre ?? 'tu amigo';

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
                url: noti.pictogramaUrl,
                id: noti.pictogramaId,
                consulta: noti.mensaje.isEmpty ? noti.titulo : noti.mensaje,
                size: 190,
                iconoReserva: Icons.notifications_outlined,
              ),
              if (noti.esInvitacionOcio) ...[
                const SizedBox(height: 12),
                _ChipTipoAviso(
                  icono: Icons.celebration_outlined,
                  texto: 'Invitación',
                  fondo: p.greenSoft,
                  colorTexto: p.greenDark,
                ),
              ] else if (noti.esRespuestaInvitacionOcio) ...[
                const SizedBox(height: 12),
                _ChipTipoAviso(
                  icono: Icons.mark_chat_read_outlined,
                  texto: 'Respuesta',
                  fondo: p.badge,
                  colorTexto: p.primary,
                ),
              ],
              const SizedBox(height: 16),
              Text(
                _textoAviso(noti),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  color: p.textDark,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AvatarUsuario(
                    nombre: emisor?.nombre ?? noti.emisorNombre ?? '?',
                    fotoUrl: emisor?.fotoUrl,
                    size: 56,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    noti.emisorNombre ?? 'Tu profesor',
                    style: TextStyle(fontSize: 20, color: p.textSoft),
                  ),
                ],
              ),
              if (noti.esInvitacionOcio) ...[
                const SizedBox(height: 20),
                if (_esPendiente) ...[
                  Text(
                    '¿Quieres ir a este plan?',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: p.textDark,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _BotonSemaforoInvitacion(
                          icono: Icons.thumb_up_rounded,
                          titulo: 'ACEPTAR',
                          subtitulo: 'Añadir a mi agenda',
                          color: p.greenDark,
                          etiquetaSemantica:
                              'Aceptar invitación y añadir a mi agenda',
                          habilitado: !_procesando,
                          onTap: () => _responder(true),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: _BotonSemaforoInvitacion(
                          icono: Icons.thumb_down_rounded,
                          titulo: 'RECHAZAR',
                          subtitulo: 'Ahora no',
                          color: Colors.red.shade700,
                          etiquetaSemantica: 'Rechazar invitación',
                          habilitado: !_procesando,
                          onTap: () => _responder(false),
                        ),
                      ),
                    ],
                  ),
                ] else if (_estaAceptada)
                  _BannerEstadoInvitacion(
                    icono: Icons.thumb_up_rounded,
                    texto: '¡Plan aceptado! Ya está en tu agenda personal.',
                    fondo: p.greenSoft,
                    borde: p.green,
                    colorTexto: p.greenDark,
                  )
                else if (_estaRechazada)
                  _BannerEstadoInvitacion(
                    icono: Icons.thumb_down_rounded,
                    texto:
                        'Has rechazado este plan. Hemos avisado a $amigo con respeto.',
                    fondo: Colors.red.shade50,
                    borde: Colors.red.shade200,
                    colorTexto: Colors.red.shade700,
                  ),
              ],
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => widget.audio.leerTexto(
                        '${_textoAviso(noti)}. Te lo envía ${noti.emisorNombre ?? 'tu profesor'}.',
                      ),
                      icon: const Icon(Icons.volume_up_outlined, size: 28),
                      label: const Text(
                        'Escuchar',
                        style: TextStyle(fontSize: 20),
                      ),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(62),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: FilledButton.styleFrom(
                        backgroundColor: p.primary,
                        minimumSize: const Size.fromHeight(62),
                      ),
                      child: const Text(
                        'ENTENDIDO',
                        style: TextStyle(
                          fontSize: 22,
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
    );
  }
}

class _BotonSemaforoInvitacion extends StatelessWidget {
  const _BotonSemaforoInvitacion({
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
            constraints: const BoxConstraints(minHeight: 96),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icono, color: color, size: 34),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    titulo,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 22,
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

class _BannerEstadoInvitacion extends StatelessWidget {
  const _BannerEstadoInvitacion({
    required this.icono,
    required this.texto,
    required this.fondo,
    required this.borde,
    required this.colorTexto,
  });

  final IconData icono;
  final String texto;
  final Color fondo;
  final Color borde;
  final Color colorTexto;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borde, width: 2),
      ),
      child: Row(
        children: [
          Icon(icono, color: colorTexto, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              texto,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: colorTexto,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Lo que se enseña de un aviso: directamente el mensaje ("¡Muy buen
/// trabajo!"), no el título genérico "Aviso de …". Quién lo manda ya se ve
/// debajo, con su foto y su nombre.
String _textoAviso(Notificacion n) =>
    n.mensaje.trim().isNotEmpty ? n.mensaje.trim() : n.titulo;
