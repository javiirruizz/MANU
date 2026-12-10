import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/app_colors.dart';
import '../../data/clase_repository.dart';
import '../../data/incidencia_repository.dart';
import '../../data/pictograma_repository.dart';
import '../../models/clase.dart';
import '../../models/paso.dart';
import '../../models/pictograma.dart';
import '../../models/plan_b.dart';
import '../../models/usuario.dart';
import '../../viewmodels/auth_view_model.dart';
import '../widgets/pictograma_imagen.dart';
import '../widgets/pictograma_selector_dialog.dart';

/// Panel de registro de incidencias logísticas y activación automática de Plan B (HU 26).
class IncidenciasPage extends StatefulWidget {
  const IncidenciasPage({super.key});

  @override
  State<IncidenciasPage> createState() => _IncidenciasPageState();
}

class _IncidenciasPageState extends State<IncidenciasPage> {
  final _repo = IncidenciaRepository();
  final _tituloCtrl = TextEditingController();
  final _motivoCtrl = TextEditingController();
  final _planBNombreCtrl = TextEditingController();
  final _planBDescCtrl = TextEditingController();
  final _paso1Ctrl = TextEditingController();
  final _paso2Ctrl = TextEditingController();

  AmbitoIncidencia _ambito = AmbitoIncidencia.global;
  String? _claseId;
  String _pictogramaMotivo = 'lluvia';
  String? _pictogramaMotivoId;
  String _pictogramaPlanB = 'juegos de mesa';

  DateTime _fecha = DateTime.now();
  TimeOfDay _horaInicio = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay _horaFinal = const TimeOfDay(hour: 18, minute: 0);

  bool _guardando = false;
  String? _error;

  late final StreamSubscription<List<Clase>> _clasesSub;
  List<Clase> _clases = [];

  static const _plantillasRapidas = [
    (
      titulo: 'Lluvia en el recreo',
      motivo: 'Hoy llueve y no podemos salir al patio',
      pictoMotivo: 'lluvia',
      planBNombre: 'Juegos de mesa tranquilos en clase',
      planBDesc: 'Elegimos un juego en el aula y jugamos en grupo.',
      pictoPlanB: 'juegos de mesa',
    ),
    (
      titulo: 'Cambio de aula por mantenimiento',
      motivo: 'Hoy hacemos la actividad en el aula de apoyo',
      pictoMotivo: 'aula',
      planBNombre: 'Taller de lectura y cuentos',
      planBDesc: 'Leemos cuentos tranquilos con pictogramas.',
      pictoPlanB: 'libro',
    ),
    (
      titulo: 'Ausencia de especialista',
      motivo: 'Hoy cambia la clase programada por una actividad tranquila',
      pictoMotivo: 'calma',
      planBNombre: 'Actividad creativa de dibujo',
      planBDesc: 'Dibujamos y coloreamos en nuestra mesa.',
      pictoPlanB: 'pintar',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _clasesSub = ClaseRepository().getClasesStream().listen((lista) {
      if (mounted) setState(() => _clases = lista);
    });
  }

  @override
  void dispose() {
    _clasesSub.cancel();
    _tituloCtrl.dispose();
    _motivoCtrl.dispose();
    _planBNombreCtrl.dispose();
    _planBDescCtrl.dispose();
    _paso1Ctrl.dispose();
    _paso2Ctrl.dispose();
    super.dispose();
  }

  void _aplicarPlantilla(({
    String titulo,
    String motivo,
    String pictoMotivo,
    String planBNombre,
    String planBDesc,
    String pictoPlanB,
  }) p) {
    setState(() {
      _tituloCtrl.text = p.titulo;
      _motivoCtrl.text = p.motivo;
      _pictogramaMotivo = p.pictoMotivo;
      _pictogramaMotivoId = null;
      _planBNombreCtrl.text = p.planBNombre;
      _planBDescCtrl.text = p.planBDesc;
      _pictogramaPlanB = p.pictoPlanB;
      _error = null;
    });
  }

  Future<void> _seleccionarPictogramaMotivo() async {
    final seleccionado = await showDialog<Pictograma>(
      context: context,
      builder: (_) =>
          PictogramaSelectorDialog(repository: PictogramaRepository()),
    );
    if (seleccionado != null && mounted) {
      setState(() {
        _pictogramaMotivoId = seleccionado.idPictograma;
        if (seleccionado.nombre.trim().isNotEmpty) {
          _pictogramaMotivo = seleccionado.nombre.trim();
        }
      });
    }
  }

  Future<void> _elegirFecha() async {
    final f = await showDatePicker(
      context: context,
      initialDate: _fecha,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 60)),
    );
    if (f != null) setState(() => _fecha = f);
  }

  Future<void> _elegirHora(bool esInicio) async {
    final h = await showTimePicker(
      context: context,
      initialTime: esInicio ? _horaInicio : _horaFinal,
    );
    if (h != null) {
      setState(() {
        if (esInicio) {
          _horaInicio = h;
        } else {
          _horaFinal = h;
        }
      });
    }
  }

  Future<void> _registrar(Usuario solicitante) async {
    if (_tituloCtrl.text.trim().isEmpty ||
        _motivoCtrl.text.trim().isEmpty ||
        _planBNombreCtrl.text.trim().isEmpty) {
      setState(
        () => _error =
            'Rellena el título de la incidencia, la explicación para el alumno y la actividad alternativa.',
      );
      return;
    }

    if (_ambito == AmbitoIncidencia.clase && _claseId == null) {
      setState(() => _error = 'Selecciona la clase afectada.');
      return;
    }

    final inicio = DateTime(
      _fecha.year,
      _fecha.month,
      _fecha.day,
      _horaInicio.hour,
      _horaInicio.minute,
    );
    final fin = DateTime(
      _fecha.year,
      _fecha.month,
      _fecha.day,
      _horaFinal.hour,
      _horaFinal.minute,
    );

    if (!fin.isAfter(inicio)) {
      setState(
        () => _error = 'La hora final debe ser posterior a la hora de inicio.',
      );
      return;
    }

    setState(() {
      _error = null;
      _guardando = true;
    });

    try {
      final pasos = <Paso>[];
      if (_paso1Ctrl.text.trim().isNotEmpty) {
        pasos.add(
          Paso(
            id: 'planb_p1_${DateTime.now().microsecondsSinceEpoch}',
            descripcion: _paso1Ctrl.text.trim(),
            orden: 1,
          ),
        );
      }
      if (_paso2Ctrl.text.trim().isNotEmpty) {
        pasos.add(
          Paso(
            id: 'planb_p2_${DateTime.now().microsecondsSinceEpoch}',
            descripcion: _paso2Ctrl.text.trim(),
            orden: pasos.length + 1,
          ),
        );
      }

      final claseNombre = _clases
          .where((c) => c.id == _claseId)
          .firstOrNull
          ?.nombre;

      final creada = await _repo.registrarIncidencia(
        solicitante: solicitante,
        titulo: _tituloCtrl.text,
        motivoExplicacion: _motivoCtrl.text,
        pictogramaMotivo: _pictogramaMotivo,
        pictogramaMotivoId: _pictogramaMotivoId,
        ambito: _ambito,
        claseId: _claseId,
        claseNombre: claseNombre,
        fecha: _fecha,
        horaInicio: inicio,
        horaFinal: fin,
        planBRespaldo: PlanB(
          id: 'planb_${DateTime.now().millisecondsSinceEpoch}',
          nombre: _planBNombreCtrl.text.trim(),
          descripcion: _planBDescCtrl.text.trim(),
          pictogramaConsulta: _pictogramaPlanB,
          pasos: pasos,
        ),
      );

      if (!mounted) return;

      _tituloCtrl.clear();
      _motivoCtrl.clear();
      _planBNombreCtrl.clear();
      _planBDescCtrl.clear();
      _paso1Ctrl.clear();
      _paso2Ctrl.clear();
      setState(() {
        _guardando = false;
        _pictogramaMotivoId = null;
      });

      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.check_circle, color: AppColors.greenDark),
              SizedBox(width: 8),
              Text('Plan B activado automáticamente'),
            ],
          ),
          content: Text(
            'Incidencia registrada: "${creada.titulo}".\n\n'
            '• Alumnos afectados detectados: ${creada.alumnosAfectadosIds.length}\n'
            '• Tareas actualizadas con Plan B: ${creada.tareasAfectadasIds.length}\n'
            '• Tutores y familias notificados: ${creada.tutoresNotificadosCount}',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Entendido'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _error = 'No se pudo registrar la incidencia: $e';
      });
    }
  }

  String _fmtHora(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthViewModel>().usuario;
    if (user == null || !user.tienePermiso(PermisoUsuario.gestionarPlanesB)) {
      return Scaffold(
        appBar: AppBar(title: const Text('Incidencias y Planes B')),
        body: const Center(
          child: Text('Acceso denegado: no tienes permiso para gestionar Planes B.'),
        ),
      );
    }

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Incidencias logísticas y Planes B'),
          bottom: const TabBar(
            tabs: [
              Tab(
                icon: Icon(Icons.warning_amber_rounded),
                text: 'Registrar incidencia',
              ),
              Tab(
                icon: Icon(Icons.history_rounded),
                text: 'Incidencias activadas',
              ),
            ],
          ),
        ),
        body: TabBarView(
          children: [_buildFormulario(user), _buildHistorial()],
        ),
      ),
    );
  }

  Widget _buildFormulario(Usuario user) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Card(
            color: AppColors.surface,
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Plantillas rápidas del centro:',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final p in _plantillasRapidas)
                        ActionChip(
                          avatar: const Icon(Icons.bolt, size: 18),
                          label: Text(p.titulo),
                          onPressed: () => _aplicarPlantilla(p),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _tituloCtrl,
                    onChanged: (v) {
                      if (_pictogramaMotivoId == null && v.trim().isNotEmpty) {
                        setState(() => _pictogramaMotivo = v.trim());
                      }
                    },
                    decoration: const InputDecoration(
                      labelText: 'Título de la incidencia *',
                      hintText: 'Ej. Lluvia en el patio',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _motivoCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Explicación tranquilizadora para el alumno *',
                      hintText: 'Ej. Hoy llueve y no podemos salir al patio',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Vista previa y selector del pictograma del motivo
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.black12),
                    ),
                    child: Row(
                      children: [
                        PictogramaImagen(
                          id: _pictogramaMotivoId,
                          consulta: _pictogramaMotivo,
                          size: 56,
                          iconoReserva: Icons.warning_amber_rounded,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Pictograma del motivo',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              Text(
                                _pictogramaMotivo,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textSoft,
                                ),
                              ),
                            ],
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: _seleccionarPictogramaMotivo,
                          icon: const Icon(Icons.photo_library_outlined),
                          label: const Text('Cambiar'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<AmbitoIncidencia>(
                    value: _ambito,
                    decoration: const InputDecoration(
                      labelText: 'Ámbito afectado *',
                      prefixIcon: Icon(Icons.apartment_outlined),
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final a in AmbitoIncidencia.values)
                        DropdownMenuItem(value: a, child: Text(a.etiqueta)),
                    ],
                    onChanged: (v) => setState(() {
                      _ambito = v ?? AmbitoIncidencia.global;
                      if (_ambito != AmbitoIncidencia.clase) _claseId = null;
                    }),
                  ),
                  if (_ambito == AmbitoIncidencia.clase) ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String?>(
                      value: _claseId,
                      decoration: const InputDecoration(
                        labelText: 'Clase afectada *',
                        prefixIcon: Icon(Icons.school_outlined),
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        for (final c in _clases)
                          DropdownMenuItem(value: c.id, child: Text(c.nombre)),
                      ],
                      onChanged: (v) => setState(() => _claseId = v),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _elegirFecha,
                          icon: const Icon(Icons.calendar_today, size: 18),
                          label: Text(
                            '${_fecha.day}/${_fecha.month}/${_fecha.year}',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _elegirHora(true),
                          icon: const Icon(Icons.schedule, size: 18),
                          label: Text('Desde ${_fmtHora(_horaInicio)}'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _elegirHora(false),
                          icon: const Icon(Icons.schedule, size: 18),
                          label: Text('Hasta ${_fmtHora(_horaFinal)}'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.cardBlue,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.primary.withAlpha(70),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Actividad alternativa (Plan B de respaldo)',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Si una tarea afectada ya tiene su propio Plan B preventivo (HU 25), se usará ese; para el resto se aplicará este.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSoft,
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _planBNombreCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Nombre de la actividad alternativa *',
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _planBDescCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Instrucciones breves (opcional)',
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _paso1Ctrl,
                                decoration: const InputDecoration(
                                  labelText: 'Paso 1 (opcional)',
                                  filled: true,
                                  fillColor: Colors.white,
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _paso2Ctrl,
                                decoration: const InputDecoration(
                                  labelText: 'Paso 2 (opcional)',
                                  filled: true,
                                  fillColor: Colors.white,
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: const TextStyle(
                        color: Colors.red,
                        fontWeight: FontWeight.w600,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _guardando ? null : () => _registrar(user),
                    icon: const Icon(Icons.campaign_rounded),
                    label: Text(
                      _guardando
                          ? 'Activando Plan B...'
                          : 'Activar Plan B y notificar tutores',
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(vertical: 16),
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

  Widget _buildHistorial() {
    return StreamBuilder<List<IncidenciaLogistica>>(
      stream: _repo.streamIncidencias(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final lista = snap.data ?? const [];
        if (lista.isEmpty) {
          return const Center(
            child: Text(
              'Aún no se han registrado incidencias logísticas.',
              style: TextStyle(color: AppColors.textSoft),
            ),
          );
        }

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: lista.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final inc = lista[i];
                return Card(
                  color: AppColors.surface,
                  elevation: 0,
                  child: ListTile(
                    leading: PictogramaImagen(
                      consulta: inc.pictogramaMotivo,
                      size: 48,
                      iconoReserva: Icons.warning_amber_rounded,
                    ),
                    title: Text(
                      inc.titulo,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(
                      '${inc.ambito.etiqueta}${inc.claseNombre != null ? ' (${inc.claseNombre})' : ''}\n'
                      'Plan B: ${inc.planBRespaldo.tituloVisible} · '
                      '${inc.alumnosAfectadosIds.length} alumno(s) · '
                      '${inc.tutoresNotificadosCount} tutor(es) notificado(s)',
                    ),
                    isThreeLine: true,
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}