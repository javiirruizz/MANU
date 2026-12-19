import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../data/consentimiento_repository.dart';
import '../../data/usuario_repository.dart';
import '../../models/consentimientos_alumno.dart';
import '../../models/tipo_consentimiento.dart';
import '../../models/usuario.dart';
import 'historial_consentimientos_dialog.dart';

/// HU 46: la administración ve qué consentimientos tiene cada alumno y los
/// revoca, de uno en uno o a varios a la vez. Los exalumnos no aparecen
/// porque deciden por sí mismos.
class ConsentimientosPage extends StatefulWidget {
  const ConsentimientosPage({
    super.key,
    required this.solicitante,
    this.consentimientos,
    this.usuarios,
  });

  final Usuario solicitante;

  /// Solo para pruebas: repositorios alternativos.
  final ConsentimientoRepository? consentimientos;
  final UsuarioRepository? usuarios;

  @override
  State<ConsentimientosPage> createState() => _ConsentimientosPageState();
}

class _ConsentimientosPageState extends State<ConsentimientosPage> {
  late final UsuarioRepository _usuariosRepo =
      widget.usuarios ?? UsuarioRepository();
  late final ConsentimientoRepository _repo =
      widget.consentimientos ??
      ConsentimientoRepository(usuarios: _usuariosRepo);
  late final Stream<List<Usuario>> _alumnos = _usuariosRepo
      .streamUsuariosConAgenda();
  late final Stream<Map<String, ConsentimientosAlumno>> _consentimientos = _repo
      .streamTodos();

  final Set<String> _seleccionados = {};
  Map<String, String> _nombres = const {};
  bool _soloSinImagen = false;
  TipoConsentimiento _tipoARevocar = TipoConsentimiento.subirImagenes;

  Future<void> _revocar(List<Usuario> alumnos, TipoConsentimiento tipo) async {
    final messenger = ScaffoldMessenger.of(context);
    final nombres = alumnos.map((a) => a.nombre).join(', ');
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Revocar "${tipo.nombre}"'),
        content: Text(
          'Se quitará este permiso a: $nombres.\nLa restricción se aplica al momento y queda registrada en el historial.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Revocar'),
          ),
        ],
      ),
    );
    if (confirmado != true) {
      return;
    }

    try {
      await _repo.revocar(
        solicitante: widget.solicitante,
        alumnoIds: alumnos.map((a) => a.id).toList(),
        tipo: tipo,
      );
      setState(_seleccionados.clear);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Permiso "${tipo.nombre}" revocado a ${alumnos.length} alumno(s).',
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('No se ha podido revocar: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        title: Text('Privacidad y consentimientos'),
        actions: [
          TextButton.icon(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => HistorialConsentimientosDialog(
                repositorio: _repo,
                nombres: _nombres,
              ),
            ),
            icon: const Icon(Icons.history),
            label: const Text('Historial'),
          ),
        ],
      ),
      body: StreamBuilder<List<Usuario>>(
        stream: _alumnos,
        builder: (context, snapAlumnos) {
          return StreamBuilder<Map<String, ConsentimientosAlumno>>(
            stream: _consentimientos,
            builder: (context, snapConsentimientos) {
              if (snapAlumnos.hasError || snapConsentimientos.hasError) {
                return const Center(
                  child: Text('No se han podido cargar los consentimientos.'),
                );
              }
              if (!snapAlumnos.hasData || !snapConsentimientos.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              return _contenido(
                context,
                snapAlumnos.data!,
                snapConsentimientos.data!,
              );
            },
          );
        },
      ),
    );
  }

  Widget _contenido(
    BuildContext context,
    List<Usuario> usuarios,
    Map<String, ConsentimientosAlumno> consentimientos,
  ) {
    ConsentimientosAlumno de(Usuario u) {
      return consentimientos[u.id] ?? ConsentimientosAlumno(alumnoId: u.id);
    }

    final alumnos =
        usuarios.where((u) => u.necesitaConsentimientoFamiliar).toList()
          ..sort((a, b) => a.nombre.compareTo(b.nombre));
    _nombres = {for (final u in usuarios) u.id: u.nombre};
    final visibles = _soloSinImagen
        ? alumnos
              .where((u) => !de(u).concedido(TipoConsentimiento.subirImagenes))
              .toList()
        : alumnos;
    final conImagen = alumnos
        .where((u) => de(u).concedido(TipoConsentimiento.subirImagenes))
        .length;
    final seleccionados = visibles
        .where((u) => _seleccionados.contains(u.id))
        .toList();

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Consentimiento de imagen: $conImagen de ${alumnos.length} alumnos lo tienen aprobado. Los consentimientos los da la familia; aquí solo se pueden revocar.',
          style: TextStyle(color: context.palette.textSoft),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilterChip(
              label: const Text('Solo sin consentimiento de imagen'),
              selected: _soloSinImagen,
              onSelected: (v) => setState(() => _soloSinImagen = v),
            ),
            // Las 4 opciones a la vista en lugar de un desplegable: se ven
            // todas de un vistazo y el lector de pantalla las anuncia bien
            Text(
              'Qué revocar:',
              style: TextStyle(color: context.palette.textSoft),
            ),
            for (final t in TipoConsentimiento.values)
              ChoiceChip(
                label: Text(t.nombre),
                tooltip: t.descripcion,
                selected: _tipoARevocar == t,
                selectedColor: AppTheme.colorLegible(context.palette.primary, [
                  Colors.white,
                ]),
                labelStyle: TextStyle(
                  color: _tipoARevocar == t
                      ? Colors.white
                      : context.palette.textDark,
                ),
                checkmarkColor: Colors.white,
                onSelected: (_) => setState(() => _tipoARevocar = t),
              ),
            FilledButton.icon(
              onPressed: seleccionados.isEmpty
                  ? null
                  : () => _revocar(seleccionados, _tipoARevocar),
              icon: const Icon(Icons.block),
              label: Text('Revocar a ${seleccionados.length} seleccionado(s)'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            // Casillas propias para que cada una diga a quién selecciona
            showCheckboxColumn: false,
            columns: [
              DataColumn(
                label: Checkbox(
                  semanticLabel: 'Seleccionar a todos',
                  value:
                      visibles.isNotEmpty &&
                      seleccionados.length == visibles.length,
                  onChanged: (v) => setState(() {
                    if (v == true) {
                      _seleccionados.addAll(visibles.map((u) => u.id));
                    } else {
                      _seleccionados.removeAll(visibles.map((u) => u.id));
                    }
                  }),
                ),
              ),
              const DataColumn(label: Text('Alumno')),
              for (final t in TipoConsentimiento.values)
                DataColumn(
                  label: Tooltip(message: t.descripcion, child: Text(t.nombre)),
                ),
            ],
            rows: [
              for (final u in visibles)
                DataRow(
                  selected: _seleccionados.contains(u.id),
                  cells: [
                    DataCell(
                      Checkbox(
                        semanticLabel: 'Seleccionar a ${u.nombre}',
                        value: _seleccionados.contains(u.id),
                        onChanged: (v) => setState(
                          () => v == true
                              ? _seleccionados.add(u.id)
                              : _seleccionados.remove(u.id),
                        ),
                      ),
                    ),
                    DataCell(Text(u.nombre)),
                    for (final t in TipoConsentimiento.values)
                      DataCell(_celda(context, u, t, de(u).concedido(t))),
                  ],
                ),
            ],
          ),
        ),
        if (visibles.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('No hay alumnos que mostrar.'),
          ),
      ],
    );
  }

  Widget _celda(
    BuildContext context,
    Usuario alumno,
    TipoConsentimiento tipo,
    bool concedido,
  ) {
    final p = context.palette;
    if (!concedido) {
      return Tooltip(
        message: 'Sin consentimiento',
        child: Icon(Icons.cancel_outlined, color: Colors.red.shade400),
      );
    }
    return Tooltip(
      message: 'Concedido. Pulsa para revocar',
      child: InkWell(
        onTap: () => _revocar([alumno], tipo),
        child: Icon(
          Icons.check_circle,
          color: p.greenDark,
          semanticLabel: '${tipo.nombre} concedido a ${alumno.nombre}',
        ),
      ),
    );
  }
}
