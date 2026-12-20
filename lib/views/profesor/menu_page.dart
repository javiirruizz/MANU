import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../data/agenda_pdf_service.dart';
import '../../data/aviso_menu_familias.dart';
import '../../data/menu_mensual_pdf.dart';
import '../../data/menu_repository.dart';
import '../../viewmodels/auth_view_model.dart';
import '../widgets/gestion_menu_dialog.dart';
import '../widgets/panel_inicio.dart';

/// Menú del comedor: el administrador lo escribe para el mes entero y avisa
/// a las familias; todos pueden guardarlo en PDF o imprimirlo.
class MenuPage extends StatefulWidget {
  const MenuPage({super.key, this.comedorId = 'comedor_principal'});

  final String comedorId;

  @override
  State<MenuPage> createState() => _MenuPageState();
}

class _MenuPageState extends State<MenuPage> {
  final _repo = MenuRepository();
  late final List<DateTime> _meses;
  late DateTime _mes;
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    final hoy = DateTime.now();
    _meses = [DateTime(hoy.year, hoy.month), DateTime(hoy.year, hoy.month + 1)];
    _mes = _meses.first;
  }

  Future<void> _pdf({required bool imprimir}) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _ocupado = true);
    try {
      final bytes = await MenuMensualPdf(
        repository: _repo,
      ).generar(mes: _mes, comedorId: widget.comedorId);
      final servicio = AgendaPdfService();
      final archivo = MenuMensualPdf.nombreArchivo(_mes);
      if (imprimir) {
        await servicio.imprimir(bytes, archivo);
      } else {
        await servicio.compartir(bytes, archivo);
      }
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('No se pudo preparar el menú: $e')),
      );
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _avisar() async {
    final yo = context.read<AuthViewModel>().usuario;
    if (yo == null) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _ocupado = true);
    try {
      final n = await AvisoMenuFamilias().enviar(mes: _mes, emisor: yo);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            n == 0
                ? 'No hay familias a las que avisar.'
                : 'Avisadas $n familias del menú de '
                      '${MenuMensualPdf.nombreMes(_mes)}.',
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('No se pudo avisar a las familias: $e')),
      );
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final hoy = DateTime.now();
    final esAdmin =
        context.watch<AuthViewModel>().usuario?.esAdministrador ?? false;
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(title: const Text('Menú')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (_ocupado) const LinearProgressIndicator(),
                // Solo el administrador escribe el menú, y del mes entero;
                // el profesorado lo ve, lo guarda en PDF o lo imprime
                if (esAdmin)
                  ListaAccesos(
                    accesos: [
                      AccesoPanel(
                        titulo: 'Escribir el menú del mes',
                        seccion: 'Menú',
                        icono: Icons.edit_note,
                        onTap: () => showDialog<void>(
                          context: context,
                          builder: (_) => GestionMenuDialog(
                            repository: _repo,
                            comedorId: widget.comedorId,
                          ),
                        ),
                      ),
                    ],
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 20, 12, 0),
                  child: SegmentedButton<DateTime>(
                    segments: [
                      for (final m in _meses)
                        ButtonSegment(
                          value: m,
                          label: Text(
                            m.month == hoy.month
                                ? 'Este mes'
                                : 'El mes que viene',
                          ),
                        ),
                    ],
                    selected: {_mes},
                    onSelectionChanged: (v) => setState(() => _mes = v.first),
                  ),
                ),
                ListaAccesos(
                  accesos: [
                    AccesoPanel(
                      titulo: 'Guardar PDF',
                      seccion: MenuMensualPdf.nombreMes(_mes),
                      icono: Icons.picture_as_pdf_outlined,
                      onTap: () => _ocupado ? null : _pdf(imprimir: false),
                    ),
                    AccesoPanel(
                      titulo: 'Imprimir',
                      seccion: MenuMensualPdf.nombreMes(_mes),
                      icono: Icons.print_outlined,
                      onTap: () => _ocupado ? null : _pdf(imprimir: true),
                    ),
                    if (esAdmin)
                      AccesoPanel(
                        titulo: 'Avisar a las familias',
                        seccion: MenuMensualPdf.nombreMes(_mes),
                        icono: Icons.campaign_outlined,
                        onTap: () => _ocupado ? null : _avisar(),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
