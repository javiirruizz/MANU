import 'package:material_ui/material_ui.dart';

import '../../data/agenda_pdf_service.dart';
import '../../data/menu_mensual_pdf.dart';
import '../../data/usuario_repository.dart';
import '../../models/usuario.dart';

/// Qué se quiere hacer con el menú del mes.
enum AccionMenuMensual { guardarPdf, imprimir, avisarFamilias }

/// Mes elegido y qué hacer con su menú.
class EleccionMenuMensual {
  const EleccionMenuMensual(this.mes, this.accion);

  final DateTime mes;
  final AccionMenuMensual accion;
}

/// Ventana "Menú del mes": se elige este mes o el que viene y si se guarda
/// en PDF o se imprime. Con [conAvisoFamilias] sale también el botón para
/// avisar a las familias (solo el profesorado).
Future<EleccionMenuMensual?> elegirMenuMensual(
  BuildContext context, {
  bool conAvisoFamilias = false,
}) {
  final hoy = DateTime.now();
  final meses = [
    DateTime(hoy.year, hoy.month),
    DateTime(hoy.year, hoy.month + 1),
  ];
  var mes = meses.first;
  return showDialog<EleccionMenuMensual>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialog) {
        void elegir(AccionMenuMensual accion) =>
            Navigator.pop(ctx, EleccionMenuMensual(mes, accion));
        return AlertDialog(
          title: const Text('Menú del mes'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('¿De qué mes quieres el menú?'),
              const SizedBox(height: 12),
              SegmentedButton<DateTime>(
                segments: [
                  for (final m in meses)
                    ButtonSegment(
                      value: m,
                      label: Text(
                        m.month == hoy.month ? 'Este mes' : 'El mes que viene',
                      ),
                    ),
                ],
                selected: {mes},
                onSelectionChanged: (v) => setDialog(() => mes = v.first),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            if (conAvisoFamilias)
              OutlinedButton.icon(
                onPressed: () => elegir(AccionMenuMensual.avisarFamilias),
                icon: const Icon(Icons.campaign_outlined),
                label: const Text('Avisar a las familias'),
              ),
            OutlinedButton.icon(
              onPressed: () => elegir(AccionMenuMensual.guardarPdf),
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text('Guardar PDF'),
            ),
            FilledButton.icon(
              onPressed: () => elegir(AccionMenuMensual.imprimir),
              icon: const Icon(Icons.print_outlined),
              label: const Text('Imprimir'),
            ),
          ],
        );
      },
    ),
  );
}

/// Menú del mes para las familias: lo eligen, se prepara el PDF y lo
/// guardan o lo imprimen.
Future<void> mostrarMenuMensualFamilia(
  BuildContext context, {
  required String comedorId,
}) async {
  final eleccion = await elegirMenuMensual(context);
  if (eleccion == null || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  messenger.showSnackBar(
    const SnackBar(content: Text('Preparando el menú...')),
  );
  try {
    final bytes = await MenuMensualPdf().generar(
      mes: eleccion.mes,
      comedorId: comedorId,
    );
    final servicio = AgendaPdfService();
    final archivo = MenuMensualPdf.nombreArchivo(eleccion.mes);
    if (eleccion.accion == AccionMenuMensual.imprimir) {
      await servicio.imprimir(bytes, archivo);
    } else {
      await servicio.compartir(bytes, archivo);
    }
  } catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text('No se pudo preparar el menú: $e')),
    );
  }
}

/// Menú del comedor para un familiar: el del comedor de su primer hijo
/// (o el principal si no tiene).
Future<void> abrirMenuFamilia(BuildContext context, Usuario familiar) async {
  var comedorId = 'comedor_principal';
  if (familiar.alumnoIds.isNotEmpty) {
    final hijo = await UsuarioRepository().obtenerUsuarioPorId(
      familiar.alumnoIds.first,
    );
    final id = hijo?.comedorId;
    if (id != null && id.isNotEmpty) comedorId = id;
  }
  if (!context.mounted) return;
  await mostrarMenuMensualFamilia(context, comedorId: comedorId);
}
