import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../data/agenda_repository.dart';
import '../data/avisos_tareas_service.dart';
import '../data/tarea_repository.dart';
import '../data/usuario_repository.dart';
import '../models/usuario.dart';
import '../viewmodels/agenda_view_model.dart';
import '../viewmodels/auth_view_model.dart';
import '../core/tamanos.dart';
import 'widgets/barra_fecha.dart';
import 'widgets/pictograma_imagen.dart';
import 'widgets/seccion_rutina.dart';
import 'widgets/barra_superior.dart';
import 'widgets/vista_semanal.dart';
import '../models/franja_dia.dart';
import 'alumno/galeria_page.dart';

/// Pantalla "Día a día" para tablet en horizontal.
/// El cuerpo es solo el horario; el menú y el fin de día están en su cabecera.
/// Todo se ajusta al alto de la pantalla, sin scroll.
class AgendaPage extends StatelessWidget {
  const AgendaPage({super.key, this.tareaRepository});

  /// Solo para pruebas: fuente de tareas alternativa.
  final TareaRepository? tareaRepository;

  @override
  Widget build(BuildContext context) {
    final usuario = context.watch<AuthViewModel>().usuario;
    final esVistaPreviaGestion =
        usuario != null &&
        (usuario.esAdministrador || usuario.rol == RolUsuario.profesor);

    return ChangeNotifierProvider(
      create: (ctx) => AgendaViewModel(
        alumnoId: ctx.read<AuthViewModel>().usuario?.id ?? '',
        repository: AgendaRepository(),
        tareaRepository: tareaRepository ?? TareaRepository(),
        notificaciones: AvisosTareasService(),
        usuarioRepository: UsuarioRepository(),
        vistaSemanalHabilitada:
            ctx.read<AuthViewModel>().usuario?.vistaSemanalHabilitada ?? false,
        tiempoLibreHabilitado:
            ctx.read<AuthViewModel>().usuario?.puedeUsarTiempoLibre ?? false,
      ),
      child: Builder(
        builder: (context) {
          final agenda = context.watch<AgendaViewModel>();
          final semanal = agenda.vista == VistaAgenda.semanal;
          // La tarde del alumno con acceso es su tiempo libre
          final tardeLibre =
              usuario != null &&
              agenda.tiempoLibreHabilitado &&
              agenda.franja == FranjaDia.tarde;
          return Scaffold(
            body: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    if (esVistaPreviaGestion) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: context.palette.badge,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.visibility_outlined,
                              color: context.palette.primary,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Vista previa de la agenda del alumno · Tus acciones de gestión están aisladas en tu panel',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: context.palette.primary,
                                ),
                              ),
                            ),
                            if (Navigator.of(context).canPop())
                              TextButton.icon(
                                onPressed: () => Navigator.of(context).pop(),
                                icon: Icon(
                                  Icons.arrow_back,
                                  color: context.palette.primary,
                                ),
                                label: Text(
                                  'Volver al panel',
                                  style: TextStyle(
                                    color: context.palette.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    BarraSuperior(tareaRepository: tareaRepository),
                    const SizedBox(height: 10),

                    if (semanal)
                      const Expanded(child: VistaSemanal())
                    else ...[
                      Row(
                        children: [
                          const Expanded(child: BarraFecha()),
                          // Por la tarde, su galería. Pasar lista ya no va
                          // aquí: sale dentro de la tarea "Pasar lista".
                          if (tardeLibre) ...[
                            // Mismo ancho y separación que la columna de
                            // botones de abajo, para que quede alineado
                            const SizedBox(width: 12),
                            SizedBox(
                              width: context.medida(190),
                              child: _BotonCabecera(
                                icono: Icons.photo_library_outlined,
                                pictograma: 'fotos',
                                texto: 'Mi galería',
                                destino: (_) => GaleriaPage(yo: usuario),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 12),
                      const Expanded(child: SeccionRutina()),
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

/// Botón de la cabecera, a la derecha de la fecha (Pasar lista o Mi galería).
class _BotonCabecera extends StatelessWidget {
  const _BotonCabecera({
    required this.icono,
    this.pictograma,
    required this.texto,
    required this.destino,
  });

  final IconData icono;
  final String? pictograma;
  final String texto;
  final WidgetBuilder destino;

  @override
  Widget build(BuildContext context) {
    final soloPicto = context.soloPictogramas;
    void abrir() => Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            SoloPictogramasScope(activo: soloPicto, child: destino(context)),
      ),
    );
    if (soloPicto) {
      return Tooltip(
        message: texto,
        child: Semantics(
          container: true,
          button: true,
          onTap: abrir,
          label: texto,
          excludeSemantics: true,
          child: FilledButton(
            onPressed: abrir,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              minimumSize: const Size(0, 64),
              tapTargetSize: MaterialTapTargetSize.padded,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: pictograma != null
                ? PictogramaImagen(
                    consulta: pictograma,
                    size: context.medida(52),
                    iconoReserva: icono,
                    decorativa: true,
                  )
                : Icon(icono, size: 30),
          ),
        ),
      );
    }

    return FilledButton(
      onPressed: abrir,
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        minimumSize: Size(0, context.medida(64)),
        tapTargetSize: MaterialTapTargetSize.padded,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (pictograma != null)
            PictogramaImagen(
              consulta: pictograma,
              size: context.medida(44),
              iconoReserva: icono,
              decorativa: true,
            )
          else
            Icon(icono, size: 25),
          const SizedBox(width: 8),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                texto,
                style: TextStyle(
                  fontSize: context.letra(Letra.detalle),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
