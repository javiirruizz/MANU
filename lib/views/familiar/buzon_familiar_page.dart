import 'package:provider/provider.dart';
import 'package:material_ui/material_ui.dart';
import '../widgets/menu_mensual_dialog.dart';
import '../../viewmodels/auth_view_model.dart';
import '../../core/tamanos.dart';

import '../../core/app_theme.dart';
import '../../data/notificacion_repository.dart';
import '../../data/tarea_repository.dart';
import '../../data/usuario_repository.dart';
import '../../models/notificacion.dart';
import '../../models/tarea.dart';
import '../../models/usuario.dart';
import '../widgets/avatar_usuario.dart';

/// Buzón de avisos y notificaciones enviados al familiar.
class BuzonFamiliarPage extends StatefulWidget {
  const BuzonFamiliarPage({
    super.key,
    required this.familiar,
    this.notificacionService,
    this.tareaRepository,
    this.usuarioRepository,
  });

  final Usuario familiar;
  final NotificacionRepository? notificacionService;
  final TareaRepository? tareaRepository;
  final UsuarioRepository? usuarioRepository;

  @override
  State<BuzonFamiliarPage> createState() => _BuzonFamiliarPageState();
}

class _BuzonFamiliarPageState extends State<BuzonFamiliarPage> {
  late final _servicio = widget.notificacionService ?? NotificacionRepository();
  late final _tareaRepo = widget.tareaRepository ?? TareaRepository();
  late final _usuarioRepo = widget.usuarioRepository ?? UsuarioRepository();
  final _emisores = <String, Future<Usuario?>>{};

  Future<Usuario?> _emisor(String? id) {
    if (id == null || id.isEmpty) return Future.value(null);
    return _emisores.putIfAbsent(
      id,
      () => _usuarioRepo.obtenerUsuarioPorId(id),
    );
  }

  String _formatearFechaHora(DateTime f) {
    final dia = f.day.toString().padLeft(2, '0');
    final mes = f.month.toString().padLeft(2, '0');
    final hora = f.hour.toString().padLeft(2, '0');
    final min = f.minute.toString().padLeft(2, '0');
    return '$dia/$mes/${f.year} · $hora:$min';
  }

  Future<void> _abrirAviso(Notificacion n) async {
    if (!n.estaLeidaPor(widget.familiar.id)) {
      _servicio.marcarComoLeida(n.idNotificacion, widget.familiar.id);
    }
    final emisor = await _emisor(n.emisorId);
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (_) => _DetalleAvisoFamiliar(
        noti: n,
        familiar: widget.familiar,
        emisor: emisor,
        fechaFormateada: _formatearFechaHora(n.fecha),
        notiService: _servicio,
        tareaRepo: _tareaRepo,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(title: Text('Buzón de avisos', style: null)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: StreamBuilder<List<Notificacion>>(
              stream: _servicio.watchNotificacionesFamiliar(widget.familiar.id),
              builder: (context, snap) {
                if (snap.hasError) {
                  return Center(
                    child: Text(
                      'No se pudieron cargar los avisos.',
                      style: TextStyle(
                        fontSize: context.letra(Letra.detalle),
                        color: p.textSoft,
                      ),
                    ),
                  );
                }
                if (!snap.hasData) {
                  return Center(
                    child: CircularProgressIndicator(color: p.primary),
                  );
                }

                final lista = snap.data!;
                if (lista.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.notifications_none,
                            size: 68,
                            color: p.textSoft,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'No tienes avisos en tu buzón.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: context.letra(Letra.normal),
                              fontWeight: FontWeight.w700,
                              color: p.textSoft,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: lista.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (_, i) {
                    final n = lista[i];
                    final leida = n.estaLeidaPor(widget.familiar.id);
                    final esAutorizacion = n.esSolicitudAutorizacion;

                    final IconData iconoTarjeta;
                    final Color colorCirculo;
                    final Color colorIcono;
                    final String textoEstado;
                    final Color colorBadgeBg;
                    final Color colorBadgeText;

                    if (esAutorizacion) {
                      if (n.estaPermitida) {
                        iconoTarjeta = Icons.verified_user;
                        colorCirculo = p.greenSoft;
                        colorIcono = p.greenDark;
                        textoEstado = 'Permitido';
                        colorBadgeBg = p.greenSoft;
                        colorBadgeText = p.greenDark;
                      } else if (n.estaDenegada) {
                        iconoTarjeta = Icons.cancel_outlined;
                        colorCirculo = Colors.red.shade50;
                        colorIcono = Colors.red.shade700;
                        textoEstado = 'Denegado';
                        colorBadgeBg = Colors.red.shade50;
                        colorBadgeText = Colors.red.shade700;
                      } else {
                        iconoTarjeta = Icons.verified_user_outlined;
                        colorCirculo = p.orange;
                        colorIcono = Colors.white;
                        textoEstado = 'Pendiente';
                        colorBadgeBg = p.orangeSoft;
                        colorBadgeText = p.orange;
                      }
                    } else {
                      iconoTarjeta = leida
                          ? Icons.drafts_outlined
                          : Icons.notifications_active;
                      colorCirculo = leida ? p.background : p.primary;
                      colorIcono = leida ? p.textSoft : Colors.white;
                      textoEstado = leida ? 'Leído' : 'Nuevo';
                      colorBadgeBg = leida ? p.greenSoft : p.primary;
                      colorBadgeText = leida ? p.greenDark : Colors.white;
                    }

                    final destacado = !leida || n.estaPendienteAutorizacion;

                    return Material(
                      color: destacado ? p.cardTint : p.surface,
                      borderRadius: BorderRadius.circular(20),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => _abrirAviso(n),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: destacado ? p.primary : p.divider,
                              width: destacado ? 2.5 : 1.5,
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  color: colorCirculo,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  iconoTarjeta,
                                  color: colorIcono,
                                  size: 26,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            n.titulo,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: context.letra(
                                                Letra.detalle,
                                              ),
                                              fontWeight: destacado
                                                  ? FontWeight.w800
                                                  : FontWeight.w700,
                                              color: p.textDark,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: colorBadgeBg,
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          child: Text(
                                            textoEstado,
                                            style: TextStyle(
                                              fontSize: context.letra(
                                                Letra.detalle,
                                              ),
                                              fontWeight: FontWeight.w800,
                                              color: colorBadgeText,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (esAutorizacion &&
                                        n.alumnoObjetivoNombre != null) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        'Alumno: ${n.alumnoObjetivoNombre}',
                                        style: TextStyle(
                                          fontSize: context.letra(
                                            Letra.detalle,
                                          ),
                                          fontWeight: FontWeight.w700,
                                          color: p.primary,
                                        ),
                                      ),
                                    ],
                                    if (n.mensaje.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        n.mensaje,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: context.letra(
                                            Letra.detalle,
                                          ),
                                          color: p.textDark,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        FutureBuilder<Usuario?>(
                                          future: _emisor(n.emisorId),
                                          builder: (_, s) => AvatarUsuario(
                                            nombre:
                                                s.data?.nombre ??
                                                n.emisorNombre ??
                                                'Administración',
                                            fotoUrl: s.data?.fotoUrl,
                                            size: 28,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            '${n.emisorNombre ?? 'Administración'} · ${_formatearFechaHora(n.fecha)}',
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: context.letra(
                                                Letra.detalle,
                                              ),
                                              color: p.textSoft,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _DetalleAvisoFamiliar extends StatefulWidget {
  const _DetalleAvisoFamiliar({
    required this.noti,
    required this.familiar,
    required this.emisor,
    required this.fechaFormateada,
    required this.notiService,
    required this.tareaRepo,
  });

  final Notificacion noti;
  final Usuario familiar;
  final Usuario? emisor;
  final String fechaFormateada;
  final NotificacionRepository notiService;
  final TareaRepository tareaRepo;

  @override
  State<_DetalleAvisoFamiliar> createState() => _DetalleAvisoFamiliarState();
}

class _DetalleAvisoFamiliarState extends State<_DetalleAvisoFamiliar> {
  late EstadoAutorizacion _estado;
  Tarea? _tarea;
  bool _procesando = false;

  String get _alumnoId =>
      widget.noti.alumnoObjetivoId ?? widget.noti.idAlumnos.firstOrNull ?? '';

  @override
  void initState() {
    super.initState();
    _estado = _parseEstado(widget.noti.estadoAutorizacion);
    if (widget.noti.esSolicitudAutorizacion && widget.noti.idTarea.isNotEmpty) {
      _cargarTarea();
    }
  }

  static EstadoAutorizacion _parseEstado(String? raw) =>
      EstadoAutorizacion.values.asNameMap()[raw] ??
      EstadoAutorizacion.pendiente;

  Future<void> _cargarTarea() async {
    try {
      final t = await widget.tareaRepo.obtenerTareaPorId(widget.noti.idTarea);
      if (!mounted || t == null) return;
      final estadoEnTarea = t.estadoAutorizacionPara(_alumnoId);
      setState(() {
        _tarea = t;
        if (estadoEnTarea != null) {
          _estado = estadoEnTarea;
        }
      });
    } catch (_) {}
  }

  Future<void> _responder(EstadoAutorizacion decision) async {
    final alumnoId = _alumnoId;
    if (alumnoId.isEmpty || widget.noti.idTarea.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo identificar la actividad o el alumno.'),
        ),
      );
      return;
    }

    setState(() => _procesando = true);
    try {
      await widget.tareaRepo.responderAutorizacion(
        tareaId: widget.noti.idTarea,
        alumnoId: alumnoId,
        familiarId: widget.familiar.id,
        decision: decision,
      );

      await widget.notiService.actualizarEstadoAutorizacion(
        idNotificacion: widget.noti.idNotificacion,
        familiarId: widget.familiar.id,
        estadoAutorizacion: decision.name,
      );

      if (decision == EstadoAutorizacion.permitido) {
        final nombreActividad =
            _tarea?.nombre ??
            widget.noti.titulo.replaceFirst('Autorización: ', '');
        final detalleHorario = _tarea != null
            ? ' (${_tarea!.tramoHorario})'
            : '';

        await widget.notiService.guardarNotificacionEnBD(
          Notificacion(
            idNotificacion: '',
            idTarea: widget.noti.idTarea,
            idAlumnos: [alumnoId],
            idFamiliares: const [],
            fecha: DateTime.now(),
            hora: DateTime.now(),
            titulo: 'Actividad autorizada: $nombreActividad',
            mensaje:
                'Tu familiar (${widget.familiar.nombre}) ha autorizado tu participación en "$nombreActividad"$detalleHorario. Estado: Permitido.',
            emisorId: widget.familiar.id,
            emisorNombre: widget.familiar.nombre,
            urgente: true,
            tipo: Notificacion.tipoAutorizacionPermitida,
            alumnoObjetivoId: alumnoId,
            alumnoObjetivoNombre: widget.noti.alumnoObjetivoNombre,
            estadoAutorizacion: EstadoAutorizacion.permitido.name,
            autorizadoPorId: widget.familiar.id,
            fechaAutorizacion: DateTime.now(),
          ),
        );
      }

      if (!mounted) return;
      setState(() {
        _estado = decision;
        _procesando = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            decision == EstadoAutorizacion.permitido
                ? 'Autorización registrada: estado Permitido. Se ha notificado al alumno.'
                : 'Se ha registrado que el alumno no participará en la actividad.',
          ),
          backgroundColor: decision == EstadoAutorizacion.permitido
              ? context.palette.greenDark
              : context.palette.orange,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _procesando = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo registrar la respuesta: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final esAutorizacion = widget.noti.esSolicitudAutorizacion;
    final puedeAutorizar =
        esAutorizacion &&
        _estado == EstadoAutorizacion.pendiente &&
        widget.familiar.tienePermiso(PermisoUsuario.autorizarActividades);

    final Color colorEstadoBg;
    final Color colorEstadoText;
    final IconData iconoEstado;
    switch (_estado) {
      case EstadoAutorizacion.permitido:
        colorEstadoBg = p.greenSoft;
        colorEstadoText = p.greenDark;
        iconoEstado = Icons.check_circle;
      case EstadoAutorizacion.denegado:
        colorEstadoBg = Colors.red.shade50;
        colorEstadoText = Colors.red.shade700;
        iconoEstado = Icons.cancel;
      case EstadoAutorizacion.pendiente:
        colorEstadoBg = p.orangeSoft;
        colorEstadoText = p.orange;
        iconoEstado = Icons.pending_actions;
    }

    return AlertDialog(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Row(
        children: [
          Icon(
            esAutorizacion
                ? Icons.verified_user_outlined
                : Icons.notifications_outlined,
            color: p.primary,
            size: 28,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              widget.noti.titulo,
              style: TextStyle(
                fontSize: context.letra(Letra.normal),
                fontWeight: FontWeight.w800,
                color: p.textDark,
              ),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AvatarUsuario(
                    nombre:
                        widget.emisor?.nombre ??
                        widget.noti.emisorNombre ??
                        'Administración',
                    fotoUrl: widget.emisor?.fotoUrl,
                    size: 40,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.emisor?.nombre ??
                              widget.noti.emisorNombre ??
                              'Administración',
                          style: TextStyle(
                            fontSize: context.letra(Letra.detalle),
                            fontWeight: FontWeight.w700,
                            color: p.textDark,
                          ),
                        ),
                        Text(
                          widget.fechaFormateada,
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
              if (widget.noti.tipo == Notificacion.tipoMenuMensual) ...[
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: () {
                    final familiar = context.read<AuthViewModel>().usuario;
                    if (familiar != null) abrirMenuFamilia(context, familiar);
                  },
                  icon: const Icon(Icons.restaurant_menu),
                  label: const Text('Ver el menú'),
                ),
              ],
              if (esAutorizacion) ...[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colorEstadoBg,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Icon(iconoEstado, color: colorEstadoText, size: 26),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Estado de la actividad: ${_estado.etiqueta}',
                              style: TextStyle(
                                fontSize: context.letra(Letra.detalle),
                                fontWeight: FontWeight.w800,
                                color: colorEstadoText,
                              ),
                            ),
                            if (widget.noti.alumnoObjetivoNombre != null)
                              Text(
                                'Alumno: ${widget.noti.alumnoObjetivoNombre}',
                                style: TextStyle(
                                  fontSize: context.letra(Letra.detalle),
                                  fontWeight: FontWeight.w600,
                                  color: p.textDark,
                                ),
                              ),
                            if (_tarea != null)
                              Text(
                                'Horario: ${_tarea!.tramoHorario}${_tarea!.aulaId.isNotEmpty ? ' · ${_tarea!.aulaId}' : ''}',
                                style: TextStyle(
                                  fontSize: context.letra(Letra.detalle),
                                  color: p.textDark,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: p.background,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  widget.noti.mensaje.isEmpty
                      ? 'Sin contenido adicional.'
                      : widget.noti.mensaje,
                  style: TextStyle(
                    fontSize: context.letra(Letra.detalle),
                    height: 1.4,
                    color: p.textDark,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        if (puedeAutorizar) ...[
          TextButton(
            onPressed: _procesando ? null : () => Navigator.of(context).pop(),
            child: Text(
              'Cerrar',
              style: TextStyle(fontSize: context.letra(Letra.detalle)),
            ),
          ),
          OutlinedButton.icon(
            onPressed: _procesando
                ? null
                : () => _responder(EstadoAutorizacion.denegado),
            icon: const Icon(Icons.close),
            label: Text(
              'No autorizar',
              style: TextStyle(
                fontSize: context.letra(Letra.detalle),
                fontWeight: FontWeight.w700,
              ),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.red.shade700,
              minimumSize: const Size(0, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          FilledButton.icon(
            onPressed: _procesando
                ? null
                : () => _responder(EstadoAutorizacion.permitido),
            icon: _procesando
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.check_circle_outline),
            label: Text(
              'Autorizar',
              style: TextStyle(
                fontSize: context.letra(Letra.detalle),
                fontWeight: FontWeight.w800,
              ),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: p.greenDark,
              minimumSize: const Size(130, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ] else
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            style: FilledButton.styleFrom(
              backgroundColor: p.primary,
              minimumSize: const Size(120, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              'Cerrar',
              style: TextStyle(
                fontSize: context.letra(Letra.detalle),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
      ],
    );
  }
}
