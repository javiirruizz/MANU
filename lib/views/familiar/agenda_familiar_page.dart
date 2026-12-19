import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../widgets/formulario_tarea.dart';
import '../../core/tamanos.dart';

import '../../core/app_theme.dart';
import '../../data/tarea_repository.dart';
import '../../data/usuario_repository.dart';
import '../../models/tarea.dart';
import '../../models/usuario.dart';
import '../../viewmodels/auth_view_model.dart';
import '../widgets/pictograma_imagen.dart';

/// Agenda del hijo/a para el familiar: tareas del colegio (solo lectura)
/// y tareas de casa, que puede añadir, editar y borrar.
class AgendaFamiliarPage extends StatefulWidget {
  const AgendaFamiliarPage({super.key});

  @override
  State<AgendaFamiliarPage> createState() => _AgendaFamiliarPageState();
}

class _AgendaFamiliarPageState extends State<AgendaFamiliarPage> {
  final _tareaRepo = TareaRepository();
  final _usuarioRepo = UsuarioRepository();

  List<Usuario> _alumnosAsignados = [];
  String? _alumnoSeleccionadoId;
  bool _cargandoAlumnos = true;
  DateTime _fechaSeleccionada = DateTime.now();

  @override
  void initState() {
    super.initState();
    _cargarAlumnosAsignados();
  }

  Future<void> _cargarAlumnosAsignados() async {
    final familiar = context.read<AuthViewModel>().usuario!;
    if (familiar.alumnoIds.isEmpty) {
      if (mounted) {
        setState(() {
          _alumnosAsignados = [];
          _cargandoAlumnos = false;
        });
      }
      return;
    }

    final todos = await _usuarioRepo.getAlumnos();
    final filtrados = todos
        .where((a) => familiar.alumnoIds.contains(a.id))
        .toList();

    if (!mounted) return;
    setState(() {
      _alumnosAsignados = filtrados;
      if (filtrados.isNotEmpty) {
        _alumnoSeleccionadoId = filtrados.first.id;
      }
      _cargandoAlumnos = false;
    });
  }

  void _cambiarDia(int dias) {
    setState(() {
      _fechaSeleccionada = _fechaSeleccionada.add(Duration(days: dias));
    });
  }

  Future<void> _seleccionarFecha() async {
    final pick = await elegirFecha(
      context,
      inicial: _fechaSeleccionada,
      primera: DateTime.now().subtract(const Duration(days: 60)),
      ultima: DateTime.now().add(const Duration(days: 365)),
    );
    if (pick != null && mounted) {
      setState(() => _fechaSeleccionada = pick);
    }
  }

  InputDecoration _deco(AppPalette p, String etiqueta, {String? hint}) =>
      InputDecoration(
        labelText: etiqueta,
        labelStyle: TextStyle(fontSize: context.letra(Letra.detalle)),
        hintText: hint,
        filled: true,
        fillColor: p.background,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 18,
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      );

  Future<void> _abrirFormularioTarea({
    required Usuario familiar,
    required String alumnoId,
    Tarea? tareaExistente,
  }) async {
    final esEdicion = tareaExistente != null;

    if (esEdicion && tareaExistente.creadaPor != familiar.id) {
      return;
    }

    final nombreCtrl = TextEditingController(
      text: tareaExistente?.nombre ?? '',
    );
    final descCtrl = TextEditingController(
      text: tareaExistente?.descripcion ?? '',
    );

    TimeOfDay horaInicio = tareaExistente != null
        ? TimeOfDay.fromDateTime(tareaExistente.horaInicio)
        : const TimeOfDay(hour: 17, minute: 0);
    TimeOfDay horaFinal = tareaExistente != null
        ? TimeOfDay.fromDateTime(tareaExistente.horaFinal)
        : const TimeOfDay(hour: 17, minute: 30);

    const sugerenciasCasa = [
      'Hacer la cama',
      'Lavarse los dientes',
      'Preparar la mochila',
      'Recoger la habitación',
    ];

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final p = ctx.palette;

          Future<void> elegirHoraDialogo(bool esInicio) async {
            final pick = await elegirHora(
              ctx,
              inicial: esInicio ? horaInicio : horaFinal,
              esInicio: esInicio,
            );
            if (pick != null) {
              setDialogState(() {
                if (esInicio) {
                  horaInicio = pick;
                } else {
                  horaFinal = pick;
                }
              });
            }
          }

          return AlertDialog(
            backgroundColor: p.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            title: Text(
              esEdicion
                  ? 'Editar tarea familiar'
                  : 'Nueva tarea doméstica / en casa',
              style: TextStyle(
                fontSize: context.letra(Letra.normal),
                fontWeight: FontWeight.w800,
                color: p.textDark,
              ),
            ),
            content: SizedBox(
              width: 480,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!esEdicion) ...[
                      Text(
                        'Sugerencias rápidas:',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: context.letra(Letra.detalle),
                          color: p.textDark,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: sugerenciasCasa
                            .map(
                              (s) => ActionChip(
                                label: Text(s),
                                labelStyle: TextStyle(
                                  fontSize: context.letra(Letra.detalle),
                                  fontWeight: FontWeight.w600,
                                ),
                                backgroundColor: p.cardTint,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 8,
                                ),
                                onPressed: () =>
                                    setDialogState(() => nombreCtrl.text = s),
                              ),
                            )
                            .toList(),
                      ),
                      const SizedBox(height: 14),
                    ],
                    TextField(
                      controller: nombreCtrl,
                      style: TextStyle(fontSize: context.letra(Letra.detalle)),
                      decoration: _deco(
                        p,
                        'Nombre de la tarea *',
                        hint: 'Ej. Hacer la cama',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: descCtrl,
                      maxLines: 2,
                      style: TextStyle(fontSize: context.letra(Letra.detalle)),
                      decoration: _deco(p, 'Indicaciones (opcional)'),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Horario:',
                      style: TextStyle(
                        fontSize: context.letra(Letra.detalle),
                        fontWeight: FontWeight.w800,
                        color: p.textDark,
                      ),
                    ),
                    const SizedBox(height: 8),
                    BotonesHora(
                      inicio: horaInicio,
                      fin: horaFinal,
                      onElegir: elegirHoraDialogo,
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(
                  'Cancelar',
                  style: TextStyle(fontSize: context.letra(Letra.detalle)),
                ),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: p.primary,
                  minimumSize: const Size(0, 52),
                  textStyle: TextStyle(
                    fontSize: context.letra(Letra.detalle),
                    fontWeight: FontWeight.w800,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                icon: const Icon(Icons.save),
                label: Text(esEdicion ? 'Guardar cambios' : 'Crear tarea'),
                onPressed: () async {
                  final nombre = nombreCtrl.text.trim();
                  if (nombre.isEmpty) return;

                  final fechaBase = esEdicion
                      ? tareaExistente.fecha
                      : _fechaSeleccionada;
                  final inicio = DateTime(
                    fechaBase.year,
                    fechaBase.month,
                    fechaBase.day,
                    horaInicio.hour,
                    horaInicio.minute,
                  );
                  final fin = DateTime(
                    fechaBase.year,
                    fechaBase.month,
                    fechaBase.day,
                    horaFinal.hour,
                    horaFinal.minute,
                  );

                  if (!fin.isAfter(inicio)) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'La hora de fin debe ser posterior a la de inicio.',
                        ),
                      ),
                    );
                    return;
                  }

                  final horarioStr = inicio.hour < 14 ? 'mañana' : 'tarde';

                  if (esEdicion) {
                    final actualizada = tareaExistente.copyWith(
                      nombre: nombre,
                      descripcion: descCtrl.text.trim(),
                      horario: horarioStr,
                      horaInicio: inicio,
                      horaFinal: fin,
                    );
                    await _tareaRepo.actualizarTarea(actualizada);
                  } else {
                    final nueva = Tarea(
                      id: '',
                      nombre: nombre,
                      descripcion: descCtrl.text.trim(),
                      fecha: fechaBase,
                      horario: horarioStr,
                      horaInicio: inicio,
                      horaFinal: fin,
                      aulaId: 'Casa',
                      creadaPor: familiar.id,
                      alumnoIds: [alumnoId],
                    );
                    await _tareaRepo.guardarTarea(nueva);
                  }

                  if (ctx.mounted) Navigator.of(ctx).pop();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          esEdicion
                              ? 'Tarea actualizada en la agenda del estudiante.'
                              : 'Tarea doméstica añadida a la agenda.',
                        ),
                      ),
                    );
                  }
                },
              ),
            ],
          );
        },
      ),
    );

    nombreCtrl.dispose();
    descCtrl.dispose();
  }

  Future<void> _confirmarBorrado(Usuario familiar, Tarea tarea) async {
    if (tarea.creadaPor != familiar.id) return;

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final p = ctx.palette;
        return AlertDialog(
          backgroundColor: p.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            'Eliminar tarea familiar',
            style: TextStyle(fontWeight: FontWeight.w800, color: p.textDark),
          ),
          content: Text(
            '¿Seguro que deseas eliminar "${tarea.nombre}" de la agenda?',
            style: TextStyle(
              fontSize: context.letra(Letra.detalle),
              color: p.textDark,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(
                'Cancelar',
                style: TextStyle(fontSize: context.letra(Letra.detalle)),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(
                'Eliminar',
                style: TextStyle(
                  color: Colors.red,
                  fontSize: context.letra(Letra.detalle),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (confirmar == true) {
      await _tareaRepo.eliminarTarea(tarea.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tarea familiar eliminada.')),
        );
      }
    }
  }

  // ------------------------------------------------------------ interfaz

  Widget _selectorAgenda(AppPalette p) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.child_care, color: p.primary, size: 30),
              const SizedBox(width: 10),
              Text(
                'Agenda de:',
                style: TextStyle(
                  fontSize: context.letra(Letra.detalle),
                  fontWeight: FontWeight.w800,
                  color: p.textDark,
                ),
              ),
              const SizedBox(width: 10),
              // Si solo tiene 1 hijo asignado, muestra su nombre fijo;
              // si tiene varios, muestra el desplegable solo con ellos.
              Expanded(
                child: _alumnosAsignados.length == 1
                    ? Text(
                        _alumnosAsignados.first.nombre,
                        style: TextStyle(
                          fontSize: context.letra(Letra.normal),
                          fontWeight: FontWeight.w800,
                          color: p.primary,
                        ),
                      )
                    : DropdownButton<String>(
                        value: _alumnoSeleccionadoId,
                        isExpanded: true,
                        underline: const SizedBox(),
                        style: TextStyle(
                          fontSize: context.letra(Letra.normal),
                          fontWeight: FontWeight.w800,
                          color: p.primary,
                        ),
                        items: _alumnosAsignados
                            .map(
                              (a) => DropdownMenuItem(
                                value: a.id,
                                child: Text(a.nombre),
                              ),
                            )
                            .toList(),
                        onChanged: (val) =>
                            setState(() => _alumnoSeleccionadoId = val),
                      ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            decoration: BoxDecoration(
              color: p.background,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                IconButton(
                  icon: Icon(Icons.chevron_left, color: p.primary, size: 30),
                  tooltip: 'Día anterior',
                  onPressed: () => _cambiarDia(-1),
                ),
                Expanded(
                  child: InkWell(
                    onTap: _seleccionarFecha,
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.calendar_month,
                            color: p.primary,
                            size: 24,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${_fechaSeleccionada.day.toString().padLeft(2, '0')}/${_fechaSeleccionada.month.toString().padLeft(2, '0')}/${_fechaSeleccionada.year}',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: context.letra(Letra.normal),
                              color: p.textDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.chevron_right, color: p.primary, size: 30),
                  tooltip: 'Día siguiente',
                  onPressed: () => _cambiarDia(1),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tarjetaTarea(Tarea t, Usuario familiar, AppPalette p) {
    final esPropia = t.creadaPor == familiar.id;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: esPropia ? p.greenSoft : p.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          PictogramaImagen(
            id: t.pictogramaId,
            consulta: t.nombre,
            size: 60,
            iconoReserva: Icons.event_note_outlined,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: esPropia ? p.greenDark : p.primary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${Tarea.hhmm(t.horaInicio)} - ${Tarea.hhmm(t.horaFinal)}',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: context.letra(Letra.detalle),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  t.nombre,
                  style: TextStyle(
                    fontSize: context.letra(Letra.normal),
                    fontWeight: FontWeight.w800,
                    color: p.textDark,
                  ),
                ),
                if (t.descripcion.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      t.descripcion,
                      style: TextStyle(
                        fontSize: context.letra(Letra.detalle),
                        color: p.textSoft,
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: esPropia ? p.surface : p.cardTint,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    esPropia ? 'Casa (Editable)' : 'Colegio (Solo lectura)',
                    style: TextStyle(
                      fontSize: context.letra(Letra.detalle),
                      fontWeight: FontWeight.w800,
                      color: esPropia ? p.greenDark : p.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (esPropia) ...[
            IconButton(
              icon: Icon(Icons.edit_outlined, color: p.primary, size: 28),
              tooltip: 'Editar tarea familiar',
              onPressed: () => _abrirFormularioTarea(
                familiar: familiar,
                alumnoId: _alumnoSeleccionadoId!,
                tareaExistente: t,
              ),
            ),
            IconButton(
              icon: const Icon(
                Icons.delete_outline,
                color: Colors.redAccent,
                size: 28,
              ),
              tooltip: 'Eliminar tarea familiar',
              onPressed: () => _confirmarBorrado(familiar, t),
            ),
          ] else
            Tooltip(
              message: 'Tarea escolar gestionada por el profesorado',
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Icon(Icons.lock_outline, color: p.textSoft, size: 28),
              ),
            ),
        ],
      ),
    );
  }

  Widget _sinAlumnos(AppPalette p) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.family_restroom, size: 64, color: p.primary),
                const SizedBox(height: 16),
                Text(
                  'No tienes ningún alumno asignado a tu cuenta.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: context.letra(Letra.normal),
                    fontWeight: FontWeight.w800,
                    color: p.textDark,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Contacta con la administración del colegio para que vinculen tu cuenta con el estudiante.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: context.letra(Letra.detalle),
                    color: p.textSoft,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final auth = context.watch<AuthViewModel>();
    final familiar = auth.usuario!;

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(title: Text('Agenda', style: null)),
      floatingActionButton: _alumnoSeleccionadoId == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _abrirFormularioTarea(
                familiar: familiar,
                alumnoId: _alumnoSeleccionadoId!,
              ),
              backgroundColor: p.primary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add, size: 28),
              label: Text(
                'Añadir tarea en casa',
                style: TextStyle(
                  fontSize: context.letra(Letra.detalle),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
      body: SafeArea(
        child: _cargandoAlumnos
            ? Center(child: CircularProgressIndicator(color: p.primary))
            : _alumnosAsignados.isEmpty
            ? _sinAlumnos(p)
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 860),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _selectorAgenda(p),
                        const SizedBox(height: 12),
                        Expanded(
                          child: StreamBuilder<List<Tarea>>(
                            stream: _tareaRepo.streamTareasAlumno(
                              _alumnoSeleccionadoId!,
                              _fechaSeleccionada,
                            ),
                            builder: (context, snapshot) {
                              if (snapshot.connectionState ==
                                  ConnectionState.waiting) {
                                return Center(
                                  child: CircularProgressIndicator(
                                    color: p.primary,
                                  ),
                                );
                              }
                              final tareas = (snapshot.data ?? [])
                                  .where(
                                    (t) => t.puedeParticipar(
                                      _alumnoSeleccionadoId!,
                                    ),
                                  )
                                  .toList();
                              if (tareas.isEmpty) {
                                return Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.event_available,
                                        size: 64,
                                        color: p.textSoft,
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        'No hay actividades programadas para este día.',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: context.letra(
                                            Letra.detalle,
                                          ),
                                          color: p.textSoft,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }

                              return ListView.separated(
                                padding: const EdgeInsets.only(bottom: 100),
                                itemCount: tareas.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, index) =>
                                    _tarjetaTarea(tareas[index], familiar, p),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
