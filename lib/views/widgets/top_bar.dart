import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../viewmodels/agenda_view_model.dart';
import '../../viewmodels/auth_view_model.dart';
import 'menu_perfil.dart';
import 'boton_avisos.dart';
import 'boton_tiempo_libre.dart';
import '../../core/app_theme.dart'; // Importante para context.palette
import '../../core/tamanos.dart';
import '../../data/tarea_repository.dart';

/// Barra superior: pestañas Hoy / Semana, el botón de avisos y el de "Mi espacio".
class TopBar extends StatelessWidget {
  const TopBar({super.key, this.tareaRepository});

  final TareaRepository? tareaRepository;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final usuario = auth.usuario;
    final agenda = context.watch<AgendaViewModel>();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: context.palette.surface, // Cambio dinámico
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: context
                    .palette
                    .tabTrack, // Cambio dinámico (usa el color base de la paleta)
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _TabItem(
                      label: 'Hoy',
                      selected: agenda.vista == VistaAgenda.diaria,
                      onTap: () => agenda.setVista(VistaAgenda.diaria),
                    ),
                  ),
                  // Solo si el alumno la tiene activada en "Mi espacio"
                  if (agenda.vistaSemanalHabilitada)
                    Expanded(
                      child: _TabItem(
                        label: 'Semana',
                        selected: agenda.vista == VistaAgenda.semanal,
                        onTap: () => agenda.setVista(VistaAgenda.semanal),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 20),

          // Avisos del alumno (HU 35 y 36): parpadean al llegar, sin ventana emergente
          if (usuario != null && usuario.tieneAgenda) ...[
            BotonAvisos(usuario: usuario),
            const SizedBox(width: 12),
          ],

          // Amigos e invitaciones de Mi tiempo libre (HU 37.2): solo con acceso a la red
          if (usuario != null &&
              usuario.tieneAgenda &&
              agenda.tiempoLibreHabilitado) ...[
            BotonTiempoLibre(
              usuario: usuario,
              tareaRepository: tareaRepository,
            ),
            const SizedBox(width: 12),
          ],

          // Un único botón: avatar y nombre. Dentro están el avatar, los
          // avisos, los colores, mis datos y salir.
          if (usuario != null) BotonPerfil(usuario: usuario),
        ],
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      onTap: onTap,
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      // InkWell y no GestureDetector: así también se llega con el pulsador
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: Container(
          height: context.medida(56),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? context.palette.primary
                : Colors.transparent, // Cambio dinámico
            borderRadius: BorderRadius.circular(11),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: TextStyle(
                fontSize: context.letra(Letra.detalle),
                fontWeight: FontWeight.w700,
                color: selected
                    ? Colors.white
                    : context.palette.textDark, // Cambio dinámico
              ),
            ),
          ),
        ),
      ),
    );
  }
}
