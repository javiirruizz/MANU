import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../data/amistad_repository.dart';
import '../../data/audio_service.dart';
import '../../data/notificacion_repository.dart';
import '../../models/notificacion.dart';
import '../../models/usuario.dart';
import '../notificaciones_page.dart';
import 'foco_aviso.dart';

/// Naranja clarito con el que parpadea el botón cuando hay avisos sin leer.
const colorAvisoPendiente = Color(0xFFFFD3A3);

/// Botón "Avisos" de la barra superior (HU 35 y 36). Con avisos sin leer
/// parpadea muy despacio en naranja clarito; al pulsarlo se abre la bandeja.
/// Sustituye a la ventana emergente que saltaba con cada aviso.
class BotonAvisos extends StatefulWidget {
  const BotonAvisos({
    super.key,
    required this.usuario,
    this.servicio,
    this.audio,
    this.amistades,
  });

  final Usuario usuario;

  /// Solo para pruebas: servicios alternativos.
  final NotificacionRepository? servicio;
  final AudioService? audio;
  final AmistadRepository? amistades;

  /// Ida y vuelta lenta: unos 5 segundos por parpadeo completo.
  static const duracionParpadeo = Duration(milliseconds: 2500);

  @override
  State<BotonAvisos> createState() => _BotonAvisosState();
}

class _BotonAvisosState extends State<BotonAvisos>
    with SingleTickerProviderStateMixin {
  late final NotificacionRepository _servicio =
      widget.servicio ?? NotificacionRepository();
  late final AudioService _audio = widget.audio ?? AudioService();
  late final Stream<List<Notificacion>> _avisos = _servicio
      .watchNotificacionesAlumno(widget.usuario.id);
  late final AnimationController _parpadeo = AnimationController(
    vsync: this,
    duration: BotonAvisos.duracionParpadeo,
  );

  /// Avisos ya leídos en voz alta en esta sesión, para no repetirlos.
  final Set<String> _anunciados = {};

  @override
  void dispose() {
    _quitarFoco();
    _parpadeo.dispose();
    super.dispose();
  }

  void _actualizar(List<Notificacion> sinLeer) {
    final quietas = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (sinLeer.isNotEmpty && !quietas && !_parpadeo.isAnimating) {
      _parpadeo.repeat(reverse: true);
    }
    if (sinLeer.isEmpty && _parpadeo.isAnimating) {
      _parpadeo.stop();
      _parpadeo.value = 0;
    }

    // Aviso nuevo: se lee en voz alta una vez y se señala la campana
    final nuevos = sinLeer
        .where((n) => !_anunciados.contains(n.idNotificacion))
        .toList();
    _anunciados.addAll(nuevos.map((n) => n.idNotificacion));
    if (nuevos.isNotEmpty) {
      final primero = nuevos.first;
      if (primero.esInvitacionPlan) {
        _audio.leerTexto(
          'Tienes una invitación nueva de ${primero.emisorNombre ?? 'un amigo'}: ${primero.titulo}',
        );
      } else if (primero.esSolicitudAmistad) {
        _audio.leerTexto(
          'Tienes una petición de amistad nueva de ${primero.emisorNombre ?? 'un compañero'}',
        );
      } else if (primero.esContrapropuestaPlan) {
        _audio.leerTexto(
          'Tienes una propuesta nueva de ${primero.emisorNombre ?? 'un amigo'}: ${primero.titulo}',
        );
      } else if (primero.esRespuestaInvitacionOcio) {
        _audio.leerTexto('Tienes una respuesta a tu plan: ${primero.titulo}');
      } else {
        _audio.leerTexto('Tienes un aviso nuevo: ${primero.titulo}');
      }
      _mostrarFoco();
    }
  }

  // ---- Foco sobre la campana ----

  final GlobalKey _campana = GlobalKey();
  OverlayEntry? _foco;

  void _mostrarFoco() {
    final caja = _campana.currentContext?.findRenderObject() as RenderBox?;
    final overlay = Overlay.maybeOf(context);
    if (_foco != null || caja == null || overlay == null || !caja.hasSize) {
      return;
    }
    final origen = caja.localToGlobal(
      Offset.zero,
      ancestor: overlay.context.findRenderObject(),
    );
    _foco = OverlayEntry(
      builder: (_) => FocoAviso(
        objetivo: origen & caja.size,
        onCerrar: _quitarFoco,
        onAbrir: _abrirBandeja,
      ),
    );
    overlay.insert(_foco!);
  }

  void _quitarFoco() {
    _foco?.remove();
    _foco = null;
  }

  void _abrirBandeja() {
    _quitarFoco();
    final soloPicto = context.soloPictogramas;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SoloPictogramasScope(
          activo: soloPicto,
          child: NotificacionesPage(
            alumno: widget.usuario,
            servicio: widget.servicio,
            amistades: widget.amistades,
            audio: widget.audio,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Notificacion>>(
      stream: _avisos,
      builder: (context, snap) {
        final sinLeer = (snap.data ?? const <Notificacion>[])
            .where((n) => !n.estaLeidaPor(widget.usuario.id))
            .toList();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _actualizar(sinLeer);
          }
        });
        return _dibujar(context, sinLeer.length);
      },
    );
  }

  Widget _dibujar(BuildContext context, int sinLeer) {
    final p = context.palette;
    final quietas = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return Semantics(
      container: true,
      onTap: _abrirBandeja,
      button: true,
      label: sinLeer > 0 ? 'Avisos. Tienes $sinLeer sin leer' : 'Avisos',
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _parpadeo,
        builder: (context, _) {
          // Sin animaciones (accesibilidad) se queda fijo en naranja clarito
          final t = sinLeer == 0
              ? 0.0
              : (quietas ? 1.0 : Curves.easeInOut.transform(_parpadeo.value));
          return Material(
            key: _campana,
            color: Color.lerp(p.tabTrack, colorAvisoPendiente, t),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _abrirBandeja,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: context.medida(16),
                  vertical: context.medida(14),
                ),
                child: Icon(
                  sinLeer > 0
                      ? Icons.notifications_active
                      : Icons.notifications_none,
                  color: sinLeer > 0 ? p.orange : p.textDark,
                  size: context.medida(34),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
