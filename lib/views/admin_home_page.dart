import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../data/menu_repository.dart';
import '../data/pictograma_repository.dart';
import '../data/tarea_repository.dart';
import '../data/tareas_centro_prueba.dart';
import '../data/usuario_repository.dart';
import '../models/pictograma.dart';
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
import 'profesor/gestor_tareas_screen.dart';
import 'widgets/enviar_notificacion_dialog.dart';
import 'widgets/crear_clase_dialog.dart';
import 'widgets/gestion_menu_dialog.dart';
import 'widgets/gestion_roles_dialog.dart';
import 'widgets/pictograma_selector_dialog.dart';
import 'familiar/conversaciones_page.dart';
import 'widgets/panel_inicio.dart';
import '../data/asistencia_repository.dart';
import '../data/chat_repository.dart';
import 'profesor/asistencia_hoy_page.dart';
import 'profesor/encargado_lista_page.dart';
import 'widgets/escucha_ausencias.dart';

class AdminHomePage extends StatelessWidget {
  const AdminHomePage({super.key});

  /// Tareas del centro de prueba (reprografía, menú y visita) de esta semana,
  /// repartidas por turnos entre los alumnos.
  Future<void> _cargarTareasCentro(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      const SnackBar(content: Text('Creando las tareas del centro...')),
    );
    try {
      final alumnos = await UsuarioRepository().getAlumnos();
      if (alumnos.isEmpty) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Primero crea algún alumno en Gestión de usuarios.'),
          ),
        );
        return;
      }
      final n = await cargarTareasCentroPrueba(
        alumnoIds: alumnos.map((a) => a.id).toList(),
      );
      messenger.showSnackBar(
        SnackBar(content: Text('Tareas del centro creadas: $n esta semana.')),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final user = auth.usuario;
    final p = context.palette;

    if (user == null ||
        (!user.esAdministrador && user.rol != RolUsuario.profesor)) {
      return Scaffold(
        appBar: AppBar(title: const Text('Panel de gestión')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Acceso denegado: este panel de gestión es exclusivo para profesorado y administración.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18),
            ),
          ),
        ),
      );
    }

    final accesos = <AccesoPanel>[
      // --- Planificar Tareas (acceso principal) ---
      if (user.tienePermiso(PermisoUsuario.gestionarTareas))
        AccesoPanel(
          icono: Icons.add_task,
          titulo: 'Planificar tareas',
          detalle: 'Crear y asignar la agenda',
          fondo: p.primary,
          color: Colors.white,
          destacada: true,
          onTap: () {
            final vm = GestorTareasViewModel(
              tareaRepo: TareaRepository(),
              usuarioRepo: UsuarioRepository(),
            );
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) =>
                    GestorTareasScreen(viewModel: vm, profesorId: user.id),
              ),
            );
          },
        ),

      // --- Incidencias logísticas y Planes B (HU 26) ---
      if (user.tienePermiso(PermisoUsuario.gestionarPlanesB))
        AccesoPanel(
          icono: Icons.warning_amber_rounded,
          titulo: 'Incidencias y Plan B',
          detalle: 'Imprevistos y cambios automáticos',
          fondo: p.orangeSoft,
          color: p.orange,
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const IncidenciasPage())),
        ),

      // --- Gestión de Usuarios ---
      if (user.tienePermiso(PermisoUsuario.gestionarUsuarios))
        AccesoPanel(
          icono: Icons.person_add,
          titulo: 'Gestión de usuarios',
          detalle: 'Altas, ediciones y bajas',
          fondo: p.cardTint,
          color: p.primary,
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
          icono: Icons.school_outlined,
          titulo: 'Crear clase',
          detalle: 'Añadir y gestionar clases',
          fondo: p.greenSoft,
          color: p.greenDark,
          onTap: () => showDialog<void>(
            context: context,
            builder: (_) => const CrearClaseDialog(),
          ),
        ),

      // --- Roles y Permisos ---
      if (user.tienePermiso(PermisoUsuario.gestionarRolesYPermisos))
        AccesoPanel(
          icono: Icons.security,
          titulo: 'Roles y permisos',
          detalle: 'Quién puede hacer qué',
          fondo: p.badge,
          color: p.primary,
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
          icono: Icons.restaurant_menu,
          titulo: 'Menú semanal',
          detalle: 'Publicar el menú del comedor',
          fondo: p.orangeSoft,
          color: p.orange,
          onTap: () => showDialog<void>(
            context: context,
            builder: (_) => GestionMenuDialog(repository: MenuRepository()),
          ),
        ),

      // --- Biblioteca de Pictogramas (HU 05) ---
      if (user.tienePermiso(PermisoUsuario.gestionarPictogramas))
        AccesoPanel(
          icono: Icons.photo_library_outlined,
          titulo: 'Biblioteca de pictogramas',
          detalle: 'Buscar y subir imágenes',
          fondo: p.greenSoft,
          color: p.greenDark,
          onTap: () async {
            final seleccionado = await showDialog<Pictograma>(
              context: context,
              builder: (_) =>
                  PictogramaSelectorDialog(repository: PictogramaRepository()),
            );
            if (seleccionado != null && context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Pictograma seleccionado: ${seleccionado.nombre}',
                  ),
                ),
              );
            }
          },
        ),

      // --- Enviar Aviso Push Personalizado (HU 35) ---
      if (user.tienePermiso(PermisoUsuario.gestionarTareas))
        AccesoPanel(
          icono: Icons.notifications_active_outlined,
          titulo: 'Enviar aviso urgente',
          detalle: 'Notificación a las familias',
          fondo: p.orangeSoft,
          color: p.orange,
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
          icono: Icons.insights_outlined,
          titulo: 'Panel de seguimiento',
          detalle: 'Progreso y emociones',
          fondo: p.greenSoft,
          color: p.greenDark,
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const SeguimientoPage())),
        ),

      // --- Red Mi tiempo libre (HU 45) ---
      if (user.puedeGestionarRedTiempoLibre)
        AccesoPanel(
          icono: Icons.park_outlined,
          titulo: 'Red Mi tiempo libre',
          detalle: 'Quién puede usar la tarde',
          fondo: p.greenSoft,
          color: p.greenDark,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => RedTiempoLibrePage(solicitante: user),
            ),
          ),
        ),

      // --- Privacidad y consentimientos (HU 46) ---
      if (user.esAdministrador)
        AccesoPanel(
          icono: Icons.privacy_tip_outlined,
          titulo: 'Privacidad y consentimientos',
          detalle: 'Supervisar y revocar (RGPD)',
          fondo: p.badge,
          color: p.primary,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ConsentimientosPage(solicitante: user),
            ),
          ),
        ),

      // --- Copias de seguridad (HU 47) ---
      if (user.esAdministrador)
        AccesoPanel(
          icono: Icons.backup_outlined,
          titulo: 'Copias de seguridad',
          detalle: 'Hacer y restaurar copias',
          fondo: p.cardTint,
          color: p.primary,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => CopiasSeguridadPage(solicitante: user),
            ),
          ),
        ),

      if (user.rol == RolUsuario.profesor)
        AccesoPanel(
          icono: Icons.chat_bubble_outline,
          titulo: 'Mensajes',
          detalle: 'Hablar con las familias',
          fondo: p.cardTint,
          color: p.primary,
          insignia: () => ChatRepository().streamNoLeidos(user.id),
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const ConversacionesPage())),
        ),

      // --- Asistencia y ausencias (HU 33) ---
      if (user.rol == RolUsuario.profesor || user.esAdministrador)
        AccesoPanel(
          icono: Icons.fact_check_outlined,
          titulo: 'Asistencia de hoy',
          detalle: 'Ausencias y raciones del comedor',
          fondo: p.orangeSoft,
          color: p.orange,
          insignia: () => AsistenciaRepository().streamAusentes(DateTime.now()),
          etiquetaInsignia: 'ausencias hoy',
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const AsistenciaHoyPage())),
        ),

      if (user.tienePermiso(PermisoUsuario.gestionarTareas))
        AccesoPanel(
          icono: Icons.how_to_reg_outlined,
          titulo: 'Encargado de pasar lista',
          detalle: 'Elegir qué alumno pasa lista',
          fondo: p.cardTint,
          color: p.primary,
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const EncargadoListaPage())),
        ),

      // --- Mi perfil (HU 06) ---
      AccesoPanel(
        icono: Icons.account_circle_outlined,
        titulo: 'Mi perfil y foto',
        detalle: 'Tus datos y tu imagen',
        fondo: p.cardTint,
        color: p.primary,
        onTap: () => mostrarPerfil(context),
      ),

      // --- Ver la Agenda ---
      AccesoPanel(
        icono: Icons.calendar_today,
        titulo: 'Vista previa de la agenda',
        detalle: 'Así la ven los alumnos',
        fondo: p.badge,
        color: p.primary,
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
                    CuadriculaAccesos(accesos: accesos),
                    if (user.tienePermiso(PermisoUsuario.gestionarTareas)) ...[
                      const SizedBox(height: 16),
                      Center(
                        child: TextButton.icon(
                          onPressed: () => _cargarTareasCentro(context),
                          icon: const Icon(Icons.science_outlined),
                          label: const Text(
                            'Cargar tareas del centro de prueba (esta semana)',
                          ),
                        ),
                      ),
                    ],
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
