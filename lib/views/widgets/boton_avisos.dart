import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../data/audio_service.dart';
import '../../data/notificacion_repository.dart';
import '../../models/notificacion.dart';
import '../../models/usuario.dart';
import '../notificaciones_page.dart';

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
  });

  final Usuario usuario;

  /// Solo para pruebas: servicios alternativos.
  final NotificacionService? servicio;
  final AudioService? audio;

  /// Ida y vuelta lenta: unos 5 segundos por parpadeo completo.
  static const duracionParpadeo = Duration(milliseconds: 2500);

  @override
  State<BotonAvisos> createState() => _BotonAvisosState();
}

class _BotonAvisosState extends State<BotonAvisos>
    with SingleTickerProviderStateMixin {
  late final NotificacionService _servicio =
      widget.servicio ?? NotificacionService();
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

    // Aviso nuevo: se lee en voz alta una vez, sin ventana que tape la agenda
    final nuevos = sinLeer
        .where((n) => !_anunciados.contains(n.idNotificacion))
        .toList();
    _anunciados.addAll(nuevos.map((n) => n.idNotificacion));
    if (nuevos.isNotEmpty) {
      _audio.leerTexto('Tienes un aviso nuevo: ${nuevos.first.titulo}');
    }
  }

  void _abrirBandeja() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => NotificacionesPage(alumno: widget.usuario),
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
            color: Color.lerp(p.tabTrack, colorAvisoPendiente, t),
            borderRadius: BorderRadius.circular(40),
            child: InkWell(
              borderRadius: BorderRadius.circular(40),
              onTap: _abrirBandeja,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: context.medida(16),
                  vertical: context.medida(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      sinLeer > 0
                          ? Icons.notifications_active
                          : Icons.notifications_none,
                      color: sinLeer > 0 ? p.orange : p.textDark,
                      size: context.medida(34),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Avisos',
                      style: TextStyle(
                        fontSize: context.letra(Letra.normal),
                        fontWeight: FontWeight.w800,
                        color: p.textDark,
                      ),
                    ),
                    if (sinLeer > 0) ...[
                      const SizedBox(width: 8),
                      _Contador(numero: sinLeer),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Contador extends StatelessWidget {
  const _Contador({required this.numero});

  final int numero;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
      decoration: BoxDecoration(
        color: context.palette.orange,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        '$numero',
        style: TextStyle(
          color: Colors.white,
          fontSize: context.letra(Letra.detalle),
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
