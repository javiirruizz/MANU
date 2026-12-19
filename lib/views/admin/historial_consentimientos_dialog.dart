import 'package:material_ui/material_ui.dart';

import '../../data/consentimiento_repository.dart';
import '../../models/cambio_consentimiento.dart';

/// HU 46: últimos cambios de consentimientos (quién, qué y cuándo).
class HistorialConsentimientosDialog extends StatelessWidget {
  const HistorialConsentimientosDialog({
    super.key,
    required this.repositorio,
    this.nombres = const {},
  });

  final ConsentimientoRepository repositorio;

  /// Nombre de cada alumno por id, para no enseñar ids.
  final Map<String, String> nombres;

  static String _fecha(DateTime f) {
    String dos(int n) => n.toString().padLeft(2, '0');
    return '${dos(f.day)}/${dos(f.month)}/${f.year} ${dos(f.hour)}:${dos(f.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Historial de consentimientos'),
      content: SizedBox(
        width: 560,
        height: 420,
        child: StreamBuilder<List<CambioConsentimiento>>(
          stream: repositorio.streamHistorial(),
          builder: (context, snap) {
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final cambios = snap.data!;
            if (cambios.isEmpty) {
              return const Center(child: Text('Todavía no hay cambios.'));
            }
            return ListView.separated(
              itemCount: cambios.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final c = cambios[i];
                return ListTile(
                  leading: Icon(c.concedido ? Icons.check_circle : Icons.block),
                  title: Text(
                    '${c.tipo.nombre}: ${c.concedido ? 'concedido' : 'revocado'}',
                  ),
                  subtitle: Text(
                    '${nombres[c.alumnoId] ?? c.alumnoId} · por ${c.porNombre} · ${_fecha(c.fecha)}',
                  ),
                );
              },
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cerrar'),
        ),
      ],
    );
  }
}
