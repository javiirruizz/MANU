import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/app_theme.dart';
import '../core/tamanos.dart';
import '../data/amistad_repository.dart';
import '../data/audio_service.dart';
import '../data/notificacion_repository.dart';
import '../data/usuario_repository.dart';
import '../models/notificacion.dart';
import '../models/usuario.dart';
import 'widgets/avatar_usuario.dart';
import 'widgets/pictograma_imagen.dart';
import 'widgets/responder_aviso_dialog.dart';

/// HU 36: bandeja de entrada del alumno.
class NotificacionesPage extends StatefulWidget {
  const NotificacionesPage({
    super.key,
    required this.alumno,
    this.servicio,
    this.usuarioRepository,
    this.amistades,
    this.audio,
  });

  final Usuario alumno;
  final NotificacionRepository? servicio;
  final UsuarioRepository? usuarioRepository;
  final AmistadRepository? amistades;
  final AudioService? audio;

  @override
  State<NotificacionesPage> createState() => _NotificacionesPageState();
}

class _NotificacionesPageState extends State<NotificacionesPage> {
  late final NotificacionRepository _servicio =
      widget.servicio ?? NotificacionRepository();
  late final UsuarioRepository _usuarioRepo =
      widget.usuarioRepository ?? UsuarioRepository();
  late final AmistadRepository _amistades =
      widget.amistades ?? AmistadRepository(notificaciones: _servicio);
  AudioService? _audioOwned;
  AudioService get _audio => widget.audio ?? (_audioOwned ??= AudioService());
  final _emisores = <String, Future<Usuario?>>{};

  @override
  void dispose() {
    _audioOwned?.detenerTodo();
    super.dispose();
  }

  Future<Usuario?> _emisor(String? id) {
    if (id == null || id.isEmpty) return Future.value(null);
    return _emisores.putIfAbsent(
      id,
      () => _usuarioRepo.obtenerUsuarioPorId(id),
    );
  }

  Future<void> _abrir(Notificacion n) async {
    final soloPicto = context.soloPictogramas;
    // Al abrirlo pasa de "No leído" a "Leído"
    _servicio.marcarComoLeida(n.idNotificacion, widget.alumno.id);
    final emisor = await _emisor(n.emisorId);
    if (!mounted) return;
    // HU 37.2 / HU 38: peticiones de amistad e invitaciones se contestan aquí mismo
    if (n.requiereRespuestaDelAlumno) {
      final messenger = ScaffoldMessenger.of(context);
      final resultado = await mostrarRespuestaAviso(
        context,
        noti: n,
        yo: widget.alumno,
        emisor: emisor,
        repositorio: _amistades,
        audio: _audio,
      );
      if (resultado != null && !soloPicto) {
        messenger.showSnackBar(SnackBar(content: Text(resultado)));
      }
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => SoloPictogramasScope(
          activo: soloPicto,
          child: _DetalleAvisoPage(noti: n, emisor: emisor, audio: _audio),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final soloPicto = context.soloPictogramas;
    return Scaffold(
      appBar: AppBar(
        title: soloPicto
            ? Semantics(
                label: 'Mis avisos',
                child: Icon(
                  Icons.notifications_active_outlined,
                  color: p.primary,
                  size: 32,
                ),
              )
            : Text(
                'Mis avisos',
                style: TextStyle(
                  color: p.primary,
                  fontWeight: FontWeight.w800,
                  fontSize: context.letra(Letra.destacado),
                ),
              ),
      ),
      body: SafeArea(
        child: StreamBuilder<List<Notificacion>>(
          stream: _servicio.watchNotificacionesAlumno(widget.alumno.id),
          builder: (context, snap) {
            if (snap.hasError) {
              return Center(
                child: soloPicto
                    ? Semantics(
                        label: 'No se pudieron cargar los avisos.',
                        child: Icon(
                          Icons.error_outline_rounded,
                          size: 64,
                          color: p.orange,
                        ),
                      )
                    : Text(
                        'No se pudieron cargar los avisos.',
                        style: TextStyle(fontSize: context.letra(Letra.normal)),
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
                    const SizedBox(height: 12),
                    if (soloPicto)
                      Semantics(
                        container: true,
                        button: true,
                        onTap: () => _audio.leerTexto('No tienes avisos.'),
                        label: 'No tienes avisos',
                        excludeSemantics: true,
                        child: Material(
                          color: p.green,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => _audio.leerTexto('No tienes avisos.'),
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
                      )
                    else
                      Text(
                        'No tienes avisos.',
                        style: TextStyle(
                          fontSize: context.letra(Letra.normal),
                          color: p.textSoft,
                        ),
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
                  audio: _audio,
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
    required this.audio,
    required this.onTap,
  });

  final Notificacion noti;
  final bool leida;
  final Future<Usuario?> emisor;
  final AudioService audio;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final soloPicto = context.soloPictogramas;
    if (soloPicto) {
      final tipoIcono = noti.esInvitacionPlan
          ? Icons.celebration_outlined
          : noti.esSolicitudAmistad
          ? Icons.groups_rounded
          : noti.esContrapropuestaPlan
          ? Icons.swap_horiz_rounded
          : noti.esRespuestaInvitacionOcio
          ? Icons.mark_chat_read_outlined
          : Icons.notifications_outlined;
      final lectura =
          '${_textoAviso(noti)}. Te lo envía ${noti.emisorNombre ?? 'tu profesor'}.';

      return Semantics(
        button: true,
        label: _textoAviso(noti),
        child: Material(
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
                    decorativa: true,
                    url: noti.pictogramaUrl,
                    id: noti.pictogramaId,
                    consulta: noti.mensaje.isEmpty ? noti.titulo : noti.mensaje,
                    size: 96,
                    iconoReserva: tipoIcono,
                  ),
                  const SizedBox(width: 14),
                  FutureBuilder<Usuario?>(
                    future: emisor,
                    builder: (_, s) => AvatarUsuario(
                      nombre: s.data?.nombre ?? noti.emisorNombre ?? '?',
                      fotoUrl: s.data?.fotoUrl,
                      size: 56,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: p.badge,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(tipoIcono, color: p.primary, size: 28),
                  ),
                  const SizedBox(width: 10),
                  Icon(
                    leida ? Icons.drafts_outlined : Icons.mark_email_unread,
                    color: leida ? p.greenDark : p.primary,
                    size: 28,
                  ),
                  const Spacer(),
                  Semantics(
                    container: true,
                    button: true,
                    onTap: () => audio.leerTexto(lectura),
                    label: 'Escuchar aviso',
                    excludeSemantics: true,
                    child: Material(
                      color: p.green,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => audio.leerTexto(lectura),
                        child: const SizedBox(
                          width: 52,
                          height: 52,
                          child: Icon(
                            Icons.volume_up_rounded,
                            color: Colors.white,
                            size: 30,
                          ),
                        ),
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
                decorativa: true,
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
                    if (noti.esInvitacionPlan) ...[
                      _ChipTipoAviso(
                        icono: Icons.celebration_outlined,
                        texto: 'Invitación',
                        fondo: p.greenSoft,
                        colorTexto: p.greenDark,
                      ),
                      const SizedBox(height: 6),
                    ] else if (noti.esSolicitudAmistad) ...[
                      _ChipTipoAviso(
                        icono: Icons.groups_rounded,
                        texto: 'Amistad',
                        fondo: p.orangeSoft,
                        colorTexto: p.orange,
                      ),
                      const SizedBox(height: 6),
                    ] else if (noti.esContrapropuestaPlan) ...[
                      _ChipTipoAviso(
                        icono: Icons.swap_horiz_rounded,
                        texto: 'Propuesta',
                        fondo: p.orangeSoft,
                        colorTexto: p.orange,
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
                        fontSize: context.letra(Letra.normal),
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
                            style: TextStyle(
                              fontSize: context.letra(Letra.detalle),
                              color: p.textSoft,
                            ),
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
                        fontSize: context.letra(Letra.detalle),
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
              fontSize: context.letra(Letra.detalle),
              fontWeight: FontWeight.w800,
              color: colorTexto,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetalleAvisoPage extends StatelessWidget {
  const _DetalleAvisoPage({
    required this.noti,
    required this.emisor,
    required this.audio,
  });

  final Notificacion noti;
  final Usuario? emisor;
  final AudioService audio;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final soloPicto = context.soloPictogramas;
    // Sin diálogo ni scroll: pantalla completa adaptada al tamaño
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        title: soloPicto
            ? Semantics(
                label: 'Aviso',
                child: Icon(
                  Icons.notifications_outlined,
                  color: p.primary,
                  size: 30,
                ),
              )
            : Text(
                'Aviso',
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
                    width: math.max(0.0, c.maxWidth - 48),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PictogramaImagen(
                          decorativa: true,
                          url: noti.pictogramaUrl,
                          id: noti.pictogramaId,
                          consulta: noti.mensaje.isEmpty
                              ? noti.titulo
                              : noti.mensaje,
                          size: soloPicto ? 200 : 190,
                          iconoReserva: Icons.notifications_outlined,
                        ),
                        const SizedBox(height: 16),
                        if (!soloPicto) ...[
                          Text(
                            _textoAviso(noti),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: context.letra(Letra.destacado),
                              fontWeight: FontWeight.w800,
                              color: p.textDark,
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AvatarUsuario(
                              nombre:
                                  emisor?.nombre ?? noti.emisorNombre ?? '?',
                              fotoUrl: emisor?.fotoUrl,
                              size: soloPicto ? 72 : 56,
                            ),
                            if (!soloPicto) ...[
                              const SizedBox(width: 12),
                              Text(
                                noti.emisorNombre ?? 'Tu profesor',
                                style: TextStyle(
                                  fontSize: context.letra(Letra.normal),
                                  color: p.textSoft,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Expanded(
                              child: soloPicto
                                  ? Semantics(
                                      container: true,
                                      button: true,
                                      onTap: () => audio.leerTexto(
                                        '${_textoAviso(noti)}. Te lo envía ${noti.emisorNombre ?? 'tu profesor'}.',
                                      ),
                                      label: 'Escuchar',
                                      excludeSemantics: true,
                                      child: OutlinedButton(
                                        onPressed: () => audio.leerTexto(
                                          '${_textoAviso(noti)}. Te lo envía ${noti.emisorNombre ?? 'tu profesor'}.',
                                        ),
                                        style: OutlinedButton.styleFrom(
                                          backgroundColor: p.greenSoft,
                                          minimumSize: const Size.fromHeight(
                                            62,
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.volume_up_rounded,
                                          size: 32,
                                          color: p.greenDark,
                                        ),
                                      ),
                                    )
                                  : OutlinedButton.icon(
                                      onPressed: () => audio.leerTexto(
                                        '${_textoAviso(noti)}. Te lo envía ${noti.emisorNombre ?? 'tu profesor'}.',
                                      ),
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
                                        minimumSize: const Size.fromHeight(62),
                                      ),
                                    ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: soloPicto
                                  ? Semantics(
                                      container: true,
                                      button: true,
                                      onTap: () => Navigator.of(context).pop(),
                                      label: 'Entendido',
                                      excludeSemantics: true,
                                      child: FilledButton(
                                        onPressed: () =>
                                            Navigator.of(context).pop(),
                                        style: FilledButton.styleFrom(
                                          backgroundColor: p.primary,
                                          minimumSize: const Size.fromHeight(
                                            62,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.check_rounded,
                                          size: 34,
                                        ),
                                      ),
                                    )
                                  : FilledButton(
                                      onPressed: () =>
                                          Navigator.of(context).pop(),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: p.primary,
                                        minimumSize: const Size.fromHeight(62),
                                      ),
                                      child: Text(
                                        'ENTENDIDO',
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

/// Lo que se enseña de un aviso: directamente el mensaje ("¡Muy buen
/// trabajo!"), no el título genérico "Aviso de …". Quién lo manda ya se ve
/// debajo, con su foto y su nombre.
String _textoAviso(Notificacion n) =>
    n.mensaje.trim().isNotEmpty ? n.mensaje.trim() : n.titulo;
