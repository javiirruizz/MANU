import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../data/chat_repository.dart';
import '../../data/notificacion_repository.dart';
import '../../models/notificacion.dart';
import '../../viewmodels/auth_view_model.dart';
import '../widgets/confirmar_salida.dart';
import '../widgets/menu_mensual_dialog.dart';
import '../widgets/panel_inicio.dart';
import '../widgets/perfil_dialog.dart';
import 'agenda_familiar_page.dart';
import 'buzon_familiar_page.dart';
import 'conversaciones_page.dart';
import 'privacidad_familiar_page.dart';
import 'progreso_familiar_page.dart';
import 'supervision_ocio_page.dart';

/// Panel de inicio del familiar, con el mismo aspecto que el del profesorado.
class FamiliarHomePage extends StatelessWidget {
  const FamiliarHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final familiar = context.watch<AuthViewModel>().usuario!;

    void abrir(Widget pagina) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => pagina));

    final accesos = <AccesoPanel>[
      AccesoPanel(
        icono: Icons.calendar_today,
        titulo: 'Agenda',
        detalle: 'Tareas del colegio y de casa',
        fondo: p.primary,
        color: Colors.white,
        destacada: true,
        onTap: () => abrir(const AgendaFamiliarPage()),
      ),
      AccesoPanel(
        icono: Icons.insights_outlined,
        titulo: 'Progreso / Historial',
        detalle: 'Cómo va la semana',
        fondo: p.greenSoft,
        color: p.greenDark,
        onTap: () => abrir(ProgresoFamiliarPage(alumnoIds: familiar.alumnoIds)),
      ),
      AccesoPanel(
        icono: Icons.diversity_3_outlined,
        titulo: 'Supervisión de Ocio',
        detalle: 'Amigos y bienestar en su tiempo libre',
        fondo: p.cardTint,
        color: p.primary,
        onTap: () => abrir(const SupervisionOcioPage()),
      ),
      AccesoPanel(
        icono: Icons.privacy_tip_outlined,
        titulo: 'Privacidad y permisos',
        detalle: 'Consentimientos LOPDGDD del alumno',
        fondo: p.badge,
        color: p.primary,
        onTap: () => abrir(const PrivacidadFamiliarPage()),
      ),
      AccesoPanel(
        icono: Icons.restaurant_menu,
        titulo: 'Menú del comedor',
        detalle: 'Ver o descargar el menú del mes',
        fondo: p.cardTint,
        color: p.primary,
        onTap: () => abrirMenuFamilia(context, familiar),
      ),
      AccesoPanel(
        icono: Icons.chat_bubble_outline,
        titulo: 'Mensajes',
        detalle: 'Hablar con el tutor',
        fondo: p.cardTint,
        color: p.primary,
        insignia: () => ChatRepository().streamNoLeidos(familiar.id),
        onTap: () => abrir(const ConversacionesPage()),
      ),
      AccesoPanel(
        icono: Icons.notifications_outlined,
        titulo: 'Avisos',
        detalle: 'Avisos del colegio',
        fondo: p.orangeSoft,
        color: p.orange,
        envolver: (tarjeta) =>
            _InsigniaAvisos(familiarId: familiar.id, child: tarjeta),
        onTap: () => abrir(BuzonFamiliarPage(familiar: familiar)),
      ),
      AccesoPanel(
        icono: Icons.account_circle_outlined,
        titulo: 'Mi perfil y foto',
        detalle: 'Tus datos y tu imagen',
        fondo: p.badge,
        color: p.primary,
        onTap: () => mostrarPerfil(context),
      ),
    ];

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        title: Text(
          'Panel familiar',
          style: TextStyle(color: p.primary, fontWeight: FontWeight.w800),
        ),
        actions: [
          TextButton.icon(
            onPressed: () => confirmarCerrarSesion(context),
            icon: const Icon(Icons.logout),
            label: const Text('Cerrar sesión'),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                CabeceraPanel(user: familiar, etiqueta: 'Familia'),
                const SizedBox(height: 20),
                CuadriculaAccesos(accesos: accesos),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Número de avisos sin leer encima de la tarjeta de avisos.
class _InsigniaAvisos extends StatefulWidget {
  const _InsigniaAvisos({required this.familiarId, required this.child});

  final String familiarId;
  final Widget child;

  @override
  State<_InsigniaAvisos> createState() => _InsigniaAvisosState();
}

class _InsigniaAvisosState extends State<_InsigniaAvisos> {
  late final Stream<List<Notificacion>> _stream = NotificacionRepository()
      .watchNotificacionesFamiliar(widget.familiarId);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Notificacion>>(
      stream: _stream,
      builder: (context, snap) {
        final sinLeer = (snap.data ?? [])
            .where(
              (n) =>
                  !n.estaLeidaPor(widget.familiarId) ||
                  n.estaPendienteAutorizacion,
            )
            .length;
        return Badge(
          isLabelVisible: sinLeer > 0,
          offset: const Offset(-8, 8),
          label: Text(
            sinLeer > 99 ? '99+' : '$sinLeer',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
          ),
          child: widget.child,
        );
      },
    );
  }
}
