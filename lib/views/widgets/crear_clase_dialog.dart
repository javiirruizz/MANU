import 'package:material_ui/material_ui.dart';

import '../../core/app_colors.dart';
import '../../core/app_theme.dart';
import '../../data/clase_repository.dart';
import '../../models/clase.dart';

class CrearClaseDialog extends StatefulWidget {
  const CrearClaseDialog({super.key, this.repository});

  final ClaseRepository? repository;

  @override
  State<CrearClaseDialog> createState() => _CrearClaseDialogState();
}

class _CrearClaseDialogState extends State<CrearClaseDialog> {
  late final ClaseRepository _repo;
  final _formKey = GlobalKey<FormState>();
  final _nombreCtrl = TextEditingController();
  final _descripcionCtrl = TextEditingController();

  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    _repo = widget.repository ?? ClaseRepository();
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _descripcionCtrl.dispose();
    super.dispose();
  }

  Future<void> _crearClase() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _guardando = true);
    try {
      await _repo.crearClase(
        nombre: _nombreCtrl.text,
        descripcion: _descripcionCtrl.text,
      );

      _nombreCtrl.clear();
      _descripcionCtrl.clear();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('¡Clase creada correctamente en Firestore!'),
            backgroundColor: AppColors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al crear la clase: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _guardando = false);
      }
    }
  }

  Future<void> _confirmarEliminar(Clase clase) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Eliminar clase?'),
        content: Text('¿Seguro que deseas eliminar la clase "${clase.nombre}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmar == true) {
      try {
        await _repo.eliminarClase(clase.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Clase eliminada')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error al eliminar: $e')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: p.cardTint,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              Icons.school_outlined,
              color: p.primary,
              size: 26,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Crear y Gestionar Clases',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textDark,
                  ),
                ),
                Text(
                  'Crea nuevas clases o aulas y consulta las existentes',
                  style: TextStyle(fontSize: 13, color: AppColors.textSoft),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 720,
        height: 480,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final esAncho = constraints.maxWidth >= 550;

            final formulario = Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Nueva Clase',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _nombreCtrl,
                    decoration: InputDecoration(
                      labelText: 'Nombre de la clase *',
                      hintText: 'Ej. 1º Primaria A, Aula Arcoíris...',
                      prefixIcon: const Icon(Icons.meeting_room_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      filled: true,
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'El nombre de la clase es obligatorio';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _descripcionCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'Descripción / Observaciones (opcional)',
                      hintText: 'Ej. Grupo de mañana, tutoría de primaria...',
                      prefixIcon: const Icon(Icons.description_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      filled: true,
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: p.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: _guardando ? null : _crearClase,
                      icon: _guardando
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.add_circle_outline),
                      label: Text(_guardando ? 'Guardando...' : 'Crear clase'),
                    ),
                  ),
                ],
              ),
            );

            final listaClases = StreamBuilder<List<Clase>>(
              stream: _repo.getClasesStream(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final clases = snapshot.data ?? [];

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Clases registradas',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textDark,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: p.badge,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${clases.length} clase(s)',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: p.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: clases.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.school_outlined,
                                    size: 40,
                                    color: p.primary.withValues(alpha: 0.4),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'No hay clases creadas todavía.',
                                    style: TextStyle(
                                      color: AppColors.textSoft,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : Container(
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.grey.shade300),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: ListView.separated(
                                padding: const EdgeInsets.all(4),
                                itemCount: clases.length,
                                separatorBuilder: (_, _) =>
                                    const Divider(height: 1),
                                itemBuilder: (context, index) {
                                  final clase = clases[index];
                                  return ListTile(
                                    dense: true,
                                    leading: CircleAvatar(
                                      backgroundColor: p.cardTint,
                                      child: Icon(
                                        Icons.class_outlined,
                                        color: p.primary,
                                        size: 18,
                                      ),
                                    ),
                                    title: Text(
                                      clase.nombre,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: clase.descripcion.isNotEmpty
                                        ? Text(
                                            clase.descripcion,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          )
                                        : null,
                                    trailing: IconButton(
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        color: Colors.red,
                                        size: 20,
                                      ),
                                      tooltip: 'Eliminar clase',
                                      onPressed: () => _confirmarEliminar(clase),
                                    ),
                                  );
                                },
                              ),
                            ),
                    ),
                  ],
                );
              },
            );

            if (esAncho) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 5, child: formulario),
                  const SizedBox(width: 24),
                  const VerticalDivider(width: 1),
                  const SizedBox(width: 24),
                  Expanded(flex: 5, child: listaClases),
                ],
              );
            } else {
              return SingleChildScrollView(
                child: Column(
                  children: [
                    formulario,
                    const SizedBox(height: 20),
                    const Divider(),
                    const SizedBox(height: 12),
                    SizedBox(height: 220, child: listaClases),
                  ],
                ),
              );
            }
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
