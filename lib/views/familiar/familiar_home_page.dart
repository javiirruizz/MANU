import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/tamanos.dart';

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
        titulo: 'Agenda',
        seccion: 'Mi hijo o hija',
        icono: Icons.calendar_today_outlined,
        onTap: () => abrir(const AgendaFamiliarPage()),
      ),
      AccesoPanel(
        titulo: 'Progreso',
        seccion: 'Mi hijo o hija',
        icono: Icons.insights_outlined,
        onTap: () => abrir(ProgresoFamiliarPage(alumnoIds: familiar.alumnoIds)),
      ),
      AccesoPanel(
        titulo: 'Tiempo libre',
        seccion: 'Mi hijo o hija',
        icono: Icons.diversity_3_outlined,
        onTap: () => abrir(const SupervisionOcioPage()),
      ),
      AccesoPanel(
        titulo: 'Privacidad',
        seccion: 'Ajustes',
        icono: Icons.privacy_tip_outlined,
        onTap: () => abrir(const PrivacidadFamiliarPage()),
      ),
      AccesoPanel(
        titulo: 'Menú',
        seccion: 'Comunicación',
        icono: Icons.restaurant_menu,
        onTap: () => abrirMenuFamilia(context, familiar),
      ),
      AccesoPanel(
        titulo: 'Mensajes',
        seccion: 'Comunicación',
        icono: Icons.chat_bubble_outline,
        insignia: () => ChatRepository().streamNoLeidos(familiar.id),
        onTap: () => abrir(const ConversacionesPage()),
      ),
      AccesoPanel(
        titulo: 'Avisos',
        seccion: 'Comunicación',
        icono: Icons.notifications_none,
        envolver: (tarjeta) =>
            _InsigniaAvisos(familiarId: familiar.id, child: tarjeta),
        onTap: () => abrir(BuzonFamiliarPage(familiar: familiar)),
      ),
      AccesoPanel(
        titulo: 'Mi perfil',
        seccion: 'Ajustes',
        icono: Icons.account_circle_outlined,
        onTap: () => mostrarPerfil(context),
      ),
    ];

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        title: Text('Panel familiar', style: null),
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
                ListaAccesos(accesos: accesos),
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
            style: TextStyle(
              fontSize: context.letra(Letra.detalle),
              fontWeight: FontWeight.w800,
            ),
          ),
          child: widget.child,
        );
      },
    );
  }
}
