import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../data/amistad_repository.dart';
import '../../data/tarea_repository.dart';
import '../../models/invitacion_plan.dart';
import '../../models/solicitud_amistad.dart';
import '../../models/usuario.dart';
import '../alumno/mi_tiempo_libre_page.dart';

/// Botón "Mi tiempo libre" de la barra superior (HU 37.2). Solo lo ven los
/// alumnos con acceso a la red. Lleva un número con las peticiones de
/// amistad, invitaciones y alternativas de sus amigos (HU 39) que aún no ha
/// contestado.
class BotonTiempoLibre extends StatefulWidget {
  const BotonTiempoLibre({
    super.key,
    required this.usuario,
    this.amistades,
    this.tareaRepository,
  });

  final Usuario usuario;

  /// Solo para pruebas: repositorios alternativos.
  final AmistadRepository? amistades;
  final TareaRepository? tareaRepository;

  @override
  State<BotonTiempoLibre> createState() => _BotonTiempoLibreState();
}

class _BotonTiempoLibreState extends State<BotonTiempoLibre> {
  late final AmistadRepository _repo = widget.amistades ?? AmistadRepository();
  late final Stream<List<SolicitudAmistad>> _solicitudes = _repo
      .streamSolicitudes(widget.usuario.id);
  late final Stream<List<InvitacionPlan>> _invitaciones = _repo
      .streamInvitacionesRecibidas(widget.usuario.id);
  late final Stream<List<InvitacionPlan>> _enviadas = _repo
      .streamInvitacionesEnviadas(widget.usuario.id);

  void _abrir() {
    final soloPicto = context.soloPictogramas;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SoloPictogramasScope(
          activo: soloPicto,
          child: MiTiempoLibrePage(
            yo: widget.usuario,
            amistades: widget.amistades,
            tareas: widget.tareaRepository,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<SolicitudAmistad>>(
      stream: _solicitudes,
      builder: (context, s1) => StreamBuilder<List<InvitacionPlan>>(
        stream: _invitaciones,
        builder: (context, s2) => StreamBuilder<List<InvitacionPlan>>(
          stream: _enviadas,
          builder: (context, s3) {
            final ahora = DateTime.now();
            final pendientes =
                (s1.data ?? const <SolicitudAmistad>[])
                    .where(
                      (s) =>
                          s.estaPendiente &&
                          s.destinatarioId == widget.usuario.id,
                    )
                    .length +
                (s2.data ?? const <InvitacionPlan>[])
                    .where((i) => i.estaPendiente && !i.haCaducado(ahora))
                    .length +
                (s3.data ?? const <InvitacionPlan>[])
                    .where((i) => i.estaContrapropuesta && !i.haCaducado(ahora))
                    .length;
            return _dibujar(context, pendientes);
          },
        ),
      ),
    );
  }

  Widget _dibujar(BuildContext context, int pendientes) {
    final p = context.palette;
    return Semantics(
      container: true,
      onTap: _abrir,
      button: true,
      label: pendientes > 0
          ? 'Mi tiempo libre. Tienes $pendientes pendientes de contestar'
          : 'Mi tiempo libre',
      excludeSemantics: true,
      child: Material(
        color: pendientes > 0 ? p.orangeSoft : p.tabTrack,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _abrir,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: context.medida(16),
              vertical: context.medida(14),
            ),
            child: Badge(
              isLabelVisible: pendientes > 0,
              label: Text('$pendientes'),
              child: Icon(
                Icons.groups_rounded,
                color: pendientes > 0 ? p.orange : p.textDark,
                size: context.medida(34),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
