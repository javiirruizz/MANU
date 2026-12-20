import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../core/tamanos.dart';
import 'profesor/menu_page.dart';
import 'profesor/preferencias_alumnos_page.dart';

import '../core/app_theme.dart';
import '../data/tarea_repository.dart';
import '../data/usuario_repository.dart';
import '../models/usuario.dart';
import '../viewmodels/auth_view_model.dart';
import '../viewmodels/gestor_tareas_view_model.dart';
import '../viewmodels/usuario_view_model.dart';
import 'admin/comprobador_copia_automatica.dart';
import 'admin/consentimientos_page.dart';
import 'admin/copias_seguridad_page.dart';
import 'admin/incidencias_page.dart';
import 'agenda_page.dart';
import 'profesor/red_tiempo_libre_page.dart';
import 'profesor/seguimiento_page.dart';
import 'widgets/confirmar_salida.dart';
import 'widgets/perfil_dialog.dart';
import 'alta_usuario_page.dart';
import 'profesor/planificar_tareas_page.dart';
import 'widgets/enviar_notificacion_dialog.dart';
import 'widgets/crear_clase_dialog.dart';
import 'widgets/gestion_roles_dialog.dart';
import 'familiar/conversaciones_page.dart';
import 'widgets/panel_inicio.dart';
import '../data/asistencia_repository.dart';
import '../data/chat_repository.dart';
import 'profesor/asistencia_hoy_page.dart';
import 'profesor/encargado_lista_page.dart';
import 'widgets/escucha_ausencias.dart';

class AdminHomePage extends StatelessWidget {
  const AdminHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final user = auth.usuario;
    final p = context.palette;

    if (user == null ||
        (!user.esAdministrador && user.rol != RolUsuario.profesor)) {
      return Scaffold(
        appBar: AppBar(title: const Text('Panel de gestión')),
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Acceso denegado: este panel de gestión es exclusivo para profesorado y administración.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: context.letra(Letra.detalle)),
            ),
          ),
        ),
      );
    }

    final accesos = <AccesoPanel>[
      // --- Planificar Tareas (acceso principal) ---
      if (user.tienePermiso(PermisoUsuario.gestionarTareas))
        AccesoPanel(
          titulo: 'Planificar tareas',
          seccion: 'Día a día',
          icono: Icons.event_note_outlined,
          onTap: () {
            final vm = GestorTareasViewModel(
              tareaRepo: TareaRepository(),
              usuarioRepo: UsuarioRepository(),
            );
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) =>
                    PlanificarTareasPage(viewModel: vm, profesorId: user.id),
              ),
            );
          },
        ),

      // --- Incidencias logísticas y Planes B (HU 26) ---
      if (user.tienePermiso(PermisoUsuario.gestionarPlanesB))
        AccesoPanel(
          titulo: 'Incidencias',
          seccion: 'Día a día',
          icono: Icons.report_outlined,
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const IncidenciasPage())),
        ),

      // --- Gestión de Usuarios ---
      if (user.tienePermiso(PermisoUsuario.gestionarUsuarios))
        AccesoPanel(
          titulo: 'Usuarios',
          seccion: 'Centro',
          icono: Icons.people_outline,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ChangeNotifierProvider(
                create: (_) =>
                    UsuarioViewModel(UsuarioRepository(), solicitante: user),
                child: const AltaUsuarioPage(),
              ),
            ),
          ),
        ),

      // --- Crear y Gestionar Clases ---
      if (user.esAdministrador ||
          user.tienePermiso(PermisoUsuario.gestionarAulas))
        AccesoPanel(
          titulo: 'Crear clase',
          seccion: 'Centro',
          icono: Icons.meeting_room_outlined,
          onTap: () => showDialog<void>(
            context: context,
            builder: (_) => const CrearClaseDialog(),
          ),
        ),

      // --- Roles y Permisos ---
      if (user.tienePermiso(PermisoUsuario.gestionarRolesYPermisos))
        AccesoPanel(
          titulo: 'Roles y permisos',
          seccion: 'Centro',
          icono: Icons.admin_panel_settings_outlined,
          onTap: () => showDialog<void>(
            context: context,
            builder: (_) => GestionRolesDialog(
              repository: UsuarioRepository(),
              solicitante: user,
            ),
          ),
        ),

      // --- Gestión del Menú Semanal (HU 12) ---
      if (user.tienePermiso(PermisoUsuario.gestionarMenu))
        AccesoPanel(
          titulo: 'Menú',
          seccion: 'Día a día',
          icono: Icons.restaurant_menu,
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const MenuPage())),
        ),

      // --- Enviar Aviso Push Personalizado (HU 35) ---
      if (user.tienePermiso(PermisoUsuario.gestionarTareas))
        AccesoPanel(
          titulo: 'Enviar aviso',
          seccion: 'Alumnos',
          icono: Icons.campaign_outlined,
          onTap: () => showDialog<void>(
            context: context,
            builder: (_) => EnviarNotificacionDialog(
              tutorId: user.id,
              tutorNombre: user.nombre,
            ),
          ),
        ),

      // --- Panel de seguimiento (HU 29) ---
      if (user.tienePermiso(PermisoUsuario.verSeguimiento))
        AccesoPanel(
          titulo: 'Seguimiento',
          seccion: 'Alumnos',
          icono: Icons.insights_outlined,
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const SeguimientoPage())),
        ),

      // --- Preferencias de la agenda de cada alumno ---
      if (user.rol == RolUsuario.profesor || user.esAdministrador)
        AccesoPanel(
          titulo: 'Preferencias',
          seccion: 'Alumnos',
          icono: Icons.tune_rounded,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const PreferenciasAlumnosPage()),
          ),
        ),

      // --- Red Mi tiempo libre (HU 45) ---
      if (user.puedeGestionarRedTiempoLibre)
        AccesoPanel(
          titulo: 'Mi tiempo libre',
          seccion: 'Alumnos',
          icono: Icons.diversity_3_outlined,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => RedTiempoLibrePage(solicitante: user),
            ),
          ),
        ),

      // --- Privacidad y consentimientos (HU 46) ---
      if (user.esAdministrador)
        AccesoPanel(
          titulo: 'Privacidad',
          seccion: 'Familias',
          icono: Icons.privacy_tip_outlined,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ConsentimientosPage(solicitante: user),
            ),
          ),
        ),

      // --- Copias de seguridad (HU 47) ---
      if (user.esAdministrador)
        AccesoPanel(
          titulo: 'Copias de seguridad',
          seccion: 'Centro',
          icono: Icons.backup_outlined,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => CopiasSeguridadPage(solicitante: user),
            ),
          ),
        ),

      if (user.rol == RolUsuario.profesor)
        AccesoPanel(
          titulo: 'Mensajes',
          seccion: 'Familias',
          icono: Icons.chat_bubble_outline,
          insignia: () => ChatRepository().streamNoLeidos(user.id),
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const ConversacionesPage())),
        ),

      // --- Asistencia y ausencias (HU 33) ---
      if (user.rol == RolUsuario.profesor || user.esAdministrador)
        AccesoPanel(
          titulo: 'Asistencia',
          seccion: 'Día a día',
          icono: Icons.how_to_reg_outlined,
          insignia: () => AsistenciaRepository().streamAusentes(DateTime.now()),
          etiquetaInsignia: 'ausencias hoy',
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const AsistenciaHoyPage())),
        ),

      if (user.tienePermiso(PermisoUsuario.gestionarTareas))
        AccesoPanel(
          titulo: 'Pasar lista',
          seccion: 'Día a día',
          icono: Icons.fact_check_outlined,
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const EncargadoListaPage())),
        ),

      // --- Mi perfil (HU 06) ---
      AccesoPanel(
        titulo: 'Mi perfil',
        seccion: 'Mi cuenta',
        icono: Icons.account_circle_outlined,
        onTap: () => mostrarPerfil(context),
      ),

      // --- Ver la Agenda ---
      AccesoPanel(
        titulo: 'Ver agenda',
        seccion: 'Alumnos',
        icono: Icons.visibility_outlined,
        onTap: () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const AgendaPage())),
      ),
    ];

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        title: Text(
          user.esAdministrador
              ? 'Panel de administración'
              : 'Panel del profesor',
          style: null,
        ),
        actions: [
          TextButton.icon(
            onPressed: () => confirmarCerrarSesion(context),
            icon: const Icon(Icons.logout),
            label: const Text('Cerrar sesión'),
          ),
        ],
      ),
      body: ComprobadorCopiaAutomatica(
        usuario: user,
        child: EscuchaAusencias(
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    CabeceraPanel(
                      user: user,
                      etiqueta: user.esAdministrador
                          ? 'Administración'
                          : 'Profesorado',
                    ),
                    const SizedBox(height: 20),
                    ListaAccesos(
                      accesos: accesos,
                      orden: const [
                        'Día a día',
                        'Alumnos',
                        'Familias',
                        'Centro',
                        'Mi cuenta',
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
