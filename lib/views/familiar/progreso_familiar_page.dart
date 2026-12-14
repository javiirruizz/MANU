import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../profesor/seguimiento_page.dart';

/// Progreso e historial de los hijos del familiar, solo para consultar.
class ProgresoFamiliarPage extends StatelessWidget {
  const ProgresoFamiliarPage({super.key, required this.alumnoIds});

  final List<String> alumnoIds;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        title: Text(
          'Progreso / Historial',
          style: TextStyle(color: p.primary, fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: p.cardTint,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(Icons.visibility_outlined, color: p.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Solo lectura: las tareas del colegio las gestiona el '
                      'profesorado.',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.colorLegible(p.primary, [p.cardTint]),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SeguimientoPage(alumnoIds: alumnoIds, incrustado: true),
            ),
          ],
        ),
      ),
    );
  }
}
