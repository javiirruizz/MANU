import 'package:material_ui/material_ui.dart';

import '../../core/app_colors.dart';
import '../../core/app_theme.dart';
import '../../data/clase_repository.dart';
import 'package:provider/provider.dart';

import '../../data/usuario_repository.dart';
import '../../models/animal_clase.dart';
import '../../models/clase.dart';
import '../../models/usuario.dart';
import '../../viewmodels/auth_view_model.dart';

class CrearClaseDialog extends StatefulWidget {
  const CrearClaseDialog({super.key, this.repository, this.usuarios});

  final ClaseRepository? repository;
  final UsuarioRepository? usuarios;

  @override
  State<CrearClaseDialog> createState() => _CrearClaseDialogState();
}

class _CrearClaseDialogState extends State<CrearClaseDialog> {
  late final ClaseRepository _repo;
  final _formKey = GlobalKey<FormState>();
  final _nombreCtrl = TextEditingController();
  final _descripcionCtrl = TextEditingController();

  bool _guardando = false;
  String? _animal;
  late final UsuarioRepository _usuarios =
      widget.usuarios ?? UsuarioRepository();
  late final Stream<List<Usuario>> _alumnos = _usuarios
      .streamUsuariosConAgenda();

  late final Stream<List<Clase>> _clases = _repo.getClasesStream();

  /// Las tres clases de prueba: Hormigas, Abejas y Tortugas.
  static final _clasesPrueba = AnimalClase.todos.take(3).toList();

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
    if (_animal == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Elige el animal de la clase.')),
      );
      return;
    }

    setState(() => _guardando = true);
    try {
      await _repo.crearClase(
        nombre: _nombreCtrl.text,
        descripcion: _descripcionCtrl.text,
        animal: _animal!,
      );

      _nombreCtrl.clear();
      _descripcionCtrl.clear();
      setState(() => _animal = null);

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

  /// Crea Hormigas, Abejas y Tortugas (las que falten) y reparte a los
  /// alumnos entre ellas por orden alfabético, para que tengan casi los
  /// mismos. Cambia la clase que tuvieran antes.
  Future<void> _crearClasesDePrueba(
    List<Clase> clases,
    List<Usuario> alumnos,
  ) async {
    final yo = context.read<AuthViewModel>().usuario;
    if (yo == null) return;
    final repartir =
        alumnos
            .where(
              (a) =>
                  a.rol == RolUsuario.alumno && a.estado == EstadoCuenta.activa,
            )
            .toList()
          ..sort((a, b) => a.nombre.compareTo(b.nombre));

    final seguro = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Crear las clases de prueba?'),
        content: Text(
          'Se crearán las clases '
          '${_clasesPrueba.map((a) => '${a.dibujo} ${a.nombre}').join(', ')} '
          'y se repartirán los ${repartir.length} alumnos entre ellas '
          '(unos ${(repartir.length / 3).ceil()} en cada una).\n\n'
          'Si un alumno ya tenía clase, se le cambia.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Sí, crearlas'),
          ),
        ],
      ),
    );
    if (seguro != true || !mounted) return;

    setState(() => _guardando = true);
    try {
      // Si ya existe una clase con ese animal se aprovecha
      final ids = <String>[];
      for (final animal in _clasesPrueba) {
        final existente = clases.where((c) => c.animal == animal.id);
        ids.add(
          existente.isNotEmpty
              ? existente.first.id
              : await _repo.crearClase(
                  nombre: animal.nombre,
                  descripcion: 'Clase de prueba',
                  animal: animal.id,
                ),
        );
      }
      for (var i = 0; i < repartir.length; i++) {
        await _usuarios.asignarClase(
          solicitante: yo,
          alumnoId: repartir[i].id,
          claseId: ids[i % ids.length],
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Clases de prueba listas: ${repartir.length} alumnos repartidos.',
            ),
            backgroundColor: AppColors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se han podido crear: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Future<void> _confirmarEliminar(Clase clase) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Eliminar clase?'),
        content: Text(
          '¿Seguro que deseas eliminar la clase "${clase.nombre}"?',
        ),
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
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Clase eliminada')));
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Error al eliminar: $e')));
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
            child: Icon(Icons.school_outlined, color: p.primary, size: 26),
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
        height: 560,
        child: StreamBuilder<List<Clase>>(
          stream: _clases,
          builder: (context, snapClases) => StreamBuilder<List<Usuario>>(
            stream: _alumnos,
            builder: (context, snapAlumnos) => LayoutBuilder(
              builder: (context, constraints) {
                final esAncho = constraints.maxWidth >= 550;
                final clases = snapClases.data ?? const <Clase>[];
                final alumnos = (snapAlumnos.data ?? const <Usuario>[])
                    .where((a) => a.rol == RolUsuario.alumno)
                    .toList();
                final usados = {for (final c in clases) c.animal};
                int alumnosDe(String? claseId) => alumnos
                    .where((a) => (a.claseId ?? '') == (claseId ?? ''))
                    .length;
                final sinClase = alumnos
                    .where(
                      (a) =>
                          (a.claseId ?? '').isEmpty ||
                          !clases.any((c) => c.id == a.claseId),
                    )
                    .length;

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
                          hintText:
                              'Ej. Grupo de mañana, tutoría de primaria...',
                          prefixIcon: const Icon(Icons.description_outlined),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          filled: true,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Animal de la clase *',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.textDark,
                        ),
                      ),
                      const Text(
                        'Solo para clases: los alumnos no pueden ponérselo de avatar.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSoft,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final a in AnimalClase.todos)
                            Tooltip(
                              message: usados.contains(a.id)
                                  ? '${a.nombre} (ya la tiene otra clase)'
                                  : a.nombre,
                              child: ChoiceChip(
                                label: Text(
                                  a.dibujo,
                                  style: const TextStyle(fontSize: 22),
                                ),
                                selected: _animal == a.id,
                                selectedColor: a.fondo,
                                onSelected: usados.contains(a.id)
                                    ? null
                                    : (_) {
                                        setState(() => _animal = a.id);
                                        if (_nombreCtrl.text.trim().isEmpty) {
                                          _nombreCtrl.text = a.nombre;
                                        }
                                      },
                              ),
                            ),
                        ],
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
                          label: Text(
                            _guardando ? 'Guardando...' : 'Crear clase',
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: OutlinedButton.icon(
                          onPressed: _guardando
                              ? null
                              : () => _crearClasesDePrueba(clases, alumnos),
                          icon: const Icon(Icons.science_outlined),
                          label: Text(
                            'Crear 3 clases de prueba '
                            '(${_clasesPrueba.map((a) => a.dibujo).join(' ')})',
                          ),
                        ),
                      ),
                    ],
                  ),
                );

                final listaClases = Builder(
                  builder: (context) {
                    if (snapClases.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Flexible(
                              child: Text(
                                'Clases registradas',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textDark,
                                ),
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
                        const SizedBox(height: 4),
                        // Para saber de un vistazo si los alumnos tienen clase
                        Text(
                          sinClase == 0
                              ? 'Todos los alumnos tienen clase.'
                              : 'Alumnos sin clase: $sinClase de ${alumnos.length}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: sinClase == 0
                                ? AppColors.green
                                : Colors.orange,
                          ),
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
                                    border: Border.all(
                                      color: Colors.grey.shade300,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: ListView.separated(
                                    padding: const EdgeInsets.all(4),
                                    itemCount: clases.length,
                                    separatorBuilder: (_, _) =>
                                        const Divider(height: 1),
                                    itemBuilder: (context, index) {
                                      final clase = clases[index];
                                      final animal = clase.animalClase;
                                      final n = alumnosDe(clase.id);
                                      return ListTile(
                                        dense: true,
                                        leading: CircleAvatar(
                                          backgroundColor:
                                              animal?.fondo ?? p.cardTint,
                                          child: animal != null
                                              ? Text(
                                                  animal.dibujo,
                                                  style: const TextStyle(
                                                    fontSize: 20,
                                                  ),
                                                )
                                              : Icon(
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
                                        subtitle: Text(
                                          [
                                            n == 1 ? '1 alumno' : '$n alumnos',
                                            if (animal == null) 'sin animal',
                                            if (clase.descripcion.isNotEmpty)
                                              clase.descripcion,
                                          ].join(' · '),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        trailing: IconButton(
                                          icon: const Icon(
                                            Icons.delete_outline,
                                            color: Colors.red,
                                            size: 20,
                                          ),
                                          tooltip: 'Eliminar clase',
                                          onPressed: () =>
                                              _confirmarEliminar(clase),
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
                      Expanded(
                        flex: 5,
                        child: SingleChildScrollView(child: formulario),
                      ),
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
