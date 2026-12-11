import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../data/arasaac_service.dart';
import '../../models/paso.dart';
import '../../models/tarea.dart';
import '../../viewmodels/agenda_view_model.dart';
import 'pictograma_imagen.dart';

/// Diálogo accesible para que el alumno cree o edite actividades en "Mi tiempo libre".
Future<bool?> mostrarTareaOcio(
  BuildContext context, {
  required AgendaViewModel vm,
  DateTime? diaInicial,
  Tarea? tareaExistente,
}) {
  return showDialog<bool>(
    context: context,
    builder: (_) => _TareaOcioDialog(
      vm: vm,
      diaInicial: diaInicial,
      tareaExistente: tareaExistente,
    ),
  );
}

class _TareaOcioDialog extends StatefulWidget {
  const _TareaOcioDialog({
    required this.vm,
    this.diaInicial,
    this.tareaExistente,
  });

  final AgendaViewModel vm;
  final DateTime? diaInicial;
  final Tarea? tareaExistente;

  @override
  State<_TareaOcioDialog> createState() => _TareaOcioDialogState();
}

class _TareaOcioDialogState extends State<_TareaOcioDialog> {
  static const _sugerencias = [
    'Ir al parque',
    'Jugar',
    'Deporte',
    'Leer un cuento',
    'Música',
    'Pintar',
  ];

  late final TextEditingController _nombreCtrl;
  late final TextEditingController _descCtrl;
  late DateTime _fecha;
  late TimeOfDay _inicio;
  late TimeOfDay _fin;
  String _consulta = '';
  Timer? _espera;
  bool _guardando = false;
  String? _errorFormulario;

  bool get _esEdicion => widget.tareaExistente != null;

  @override
  void initState() {
    super.initState();
    final existente = widget.tareaExistente;
    _nombreCtrl = TextEditingController(text: existente?.nombre ?? '');
    _descCtrl = TextEditingController(text: existente?.descripcion ?? '');
    final base = existente?.fecha ?? widget.diaInicial ?? widget.vm.hoy;
    _fecha = DateTime(base.year, base.month, base.day);

    if (existente != null) {
      _inicio = TimeOfDay.fromDateTime(existente.horaInicio);
      _fin = TimeOfDay.fromDateTime(existente.horaFinal);
      _consulta = existente.nombre;
    } else {
      _inicio = const TimeOfDay(hour: 16, minute: 0);
      _fin = const TimeOfDay(hour: 17, minute: 0);
    }

    _nombreCtrl.addListener(() {
      _espera?.cancel();
      _espera = Timer(const Duration(milliseconds: 600), () {
        if (mounted) {
          setState(() => _consulta = _nombreCtrl.text.trim());
        }
      });
    });
  }

  @override
  void dispose() {
    _espera?.cancel();
    _nombreCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  static int _minutos(TimeOfDay t) => t.hour * 60 + t.minute;

  static TimeOfDay _deMinutos(int minutos) {
    final m = minutos.clamp(0, 23 * 60 + 59);
    return TimeOfDay(hour: m ~/ 60, minute: m % 60);
  }

  static String _textoHora(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  String _textoFecha(DateTime d) {
    const dias = [
      'Lunes',
      'Martes',
      'Miércoles',
      'Jueves',
      'Viernes',
      'Sábado',
      'Domingo',
    ];
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '${dias[d.weekday - 1]} $dd/$mm/${d.year}';
  }

  DateTime _combinar(TimeOfDay t) =>
      DateTime(_fecha.year, _fecha.month, _fecha.day, t.hour, t.minute);

  String? get _errorHorarioActual => widget.vm.validarHorarioOcio(
    horaInicio: _combinar(_inicio),
    horaFinal: _combinar(_fin),
    ignorarTareaId: widget.tareaExistente?.id,
  );

  Future<void> _elegirFecha() async {
    final primera = widget.vm.hoy;
    final inicial = _fecha.isBefore(primera) ? primera : _fecha;
    final elegida = await showDatePicker(
      context: context,
      initialDate: inicial,
      firstDate: primera,
      lastDate: primera.add(const Duration(days: 365)),
    );
    if (elegida == null || !mounted) return;
    setState(() {
      _fecha = DateTime(elegida.year, elegida.month, elegida.day);
      _errorFormulario = null;
    });
  }

  Future<void> _elegirHora({required bool inicio}) async {
    final elegida = await showTimePicker(
      context: context,
      initialTime: inicio ? _inicio : _fin,
      helpText: inicio ? '¿A qué hora empieza?' : '¿A qué hora termina?',
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (elegida == null || !mounted) return;
    setState(() {
      if (inicio) {
        final duracion = math.max(30, _minutos(_fin) - _minutos(_inicio));
        _inicio = elegida;
        _fin = _deMinutos(_minutos(_inicio) + duracion);
        _errorFormulario = null;
      } else if (_minutos(elegida) <= _minutos(_inicio)) {
        _errorFormulario =
            'Tiene que terminar después de las ${_textoHora(_inicio)}.';
      } else {
        _fin = elegida;
        _errorFormulario = null;
      }
    });
  }

  void _usarSugerencia(String nombre) {
    _espera?.cancel();
    setState(() {
      _nombreCtrl.text = nombre;
      _consulta = nombre;
      _errorFormulario = null;
    });
  }

  void _ponerTardeSegura() {
    setState(() {
      _inicio = const TimeOfDay(hour: 16, minute: 0);
      _fin = const TimeOfDay(hour: 17, minute: 0);
      _errorFormulario = null;
    });
  }

  Future<List<Paso>> _pasosParaGuardar(String nombre) async {
    final existente = widget.tareaExistente;
    if (existente != null && existente.tienePasos) {
      return existente.pasos;
    }
    String? pictoId = existente?.pictogramaId;
    if (pictoId == null || existente?.nombre != nombre) {
      try {
        pictoId = (await ArasaacService.instance.buscarId(nombre))?.toString();
      } catch (_) {}
    }
    return [
      Paso(
        id: '1',
        descripcion: nombre,
        orden: 1,
        pictogramaId: pictoId,
      ),
    ];
  }

  Future<void> _guardar() async {
    final nombre = _nombreCtrl.text.trim();
    if (nombre.isEmpty) {
      setState(() => _errorFormulario = 'Escribe qué vas a hacer.');
      return;
    }

    final errorHorario = _errorHorarioActual;
    if (errorHorario != null) {
      setState(() => _errorFormulario = errorHorario);
      return;
    }

    setState(() {
      _guardando = true;
      _errorFormulario = null;
    });

    final pasos = await _pasosParaGuardar(nombre);
    final inicioDt = _combinar(_inicio);
    final finDt = _combinar(_fin);

    final String? errorGuardado;
    if (_esEdicion) {
      final actualizada = widget.tareaExistente!.copyWith(
        nombre: nombre,
        descripcion: _descCtrl.text.trim(),
        fecha: _fecha,
        horaInicio: inicioDt,
        horaFinal: finDt,
        pasos: pasos,
      );
      errorGuardado = await widget.vm.actualizarTareaOcio(actualizada);
    } else {
      errorGuardado = await widget.vm.crearTareaOcio(
        nombre: nombre,
        descripcion: _descCtrl.text.trim(),
        fecha: _fecha,
        horaInicio: inicioDt,
        horaFinal: finDt,
        pasos: pasos,
      );
    }

    if (!mounted) return;
    if (errorGuardado != null) {
      setState(() {
        _guardando = false;
        _errorFormulario = errorGuardado;
      });
      return;
    }

    Navigator.of(context).pop(true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _esEdicion
              ? '¡Actividad de tiempo libre actualizada!'
              : '¡Actividad añadida a Mi tiempo libre!',
          style: TextStyle(fontSize: context.letra(Letra.detalle)),
        ),
        backgroundColor: context.palette.greenDark,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final errorHorario = _errorHorarioActual;
    final errorVisible = errorHorario ?? _errorFormulario;

    final estiloEtiqueta = TextStyle(
      fontSize: context.letra(Letra.normal),
      fontWeight: FontWeight.w800,
      color: p.textDark,
    );

    Widget botonHora(String etiqueta, TimeOfDay hora, bool inicio) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(etiqueta, style: estiloEtiqueta, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          OutlinedButton.icon(
            onPressed: _guardando ? null : () => _elegirHora(inicio: inicio),
            icon: Icon(Icons.schedule, size: context.medida(28)),
            label: Text(
              _textoHora(hora),
              style: TextStyle(
                fontSize: context.letra(Letra.destacado),
                fontWeight: FontWeight.w800,
              ),
            ),
            style: OutlinedButton.styleFrom(
              minimumSize: Size.fromHeight(context.medida(64)),
            ),
          ),
        ],
      ),
    );

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: context.medida(650),
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
              Row(
                children: [
                  Icon(
                    _esEdicion ? Icons.edit_calendar : Icons.park_outlined,
                    color: p.primary,
                    size: context.medida(38),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _esEdicion
                          ? 'Editar actividad de ocio'
                          : 'Nueva actividad de tiempo libre',
                      style: TextStyle(
                        fontSize: context.letra(Letra.destacado),
                        fontWeight: FontWeight.w800,
                        color: p.textDark,
                      ),
                    ),
                  ),
                ],
              ),
              if (!_esEdicion) ...[
                const SizedBox(height: 14),
                Text(
                  'Ideas rápidas:',
                  style: TextStyle(
                    fontSize: context.letra(Letra.detalle),
                    fontWeight: FontWeight.w700,
                    color: p.textSoft,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final s in _sugerencias)
                      ActionChip(
                        label: Text(
                          s,
                          style: TextStyle(
                            fontSize: context.letra(Letra.detalle),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onPressed:
                            _guardando ? null : () => _usarSugerencia(s),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    width: context.medida(110),
                    height: context.medida(110),
                    decoration: BoxDecoration(
                      color: p.cardTint,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    alignment: Alignment.center,
                    child: _consulta.isEmpty
                        ? Icon(
                            Icons.image_outlined,
                            size: context.medida(48),
                            color: p.textSoft,
                          )
                        : PictogramaImagen(
                            key: ValueKey(_consulta),
                            consulta: _consulta,
                            size: context.medida(96),
                          ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('¿Qué vas a hacer?', style: estiloEtiqueta),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _nombreCtrl,
                          autofocus: !_esEdicion,
                          enabled: !_guardando,
                          textCapitalization: TextCapitalization.sentences,
                          style: TextStyle(
                            fontSize: context.letra(Letra.normal),
                          ),
                          decoration: InputDecoration(
                            hintText: 'Por ejemplo: Ir al parque',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onSubmitted: (_) => _guardar(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _descCtrl,
                enabled: !_guardando,
                textCapitalization: TextCapitalization.sentences,
                style: TextStyle(fontSize: context.letra(Letra.detalle)),
                decoration: InputDecoration(
                  labelText: 'Detalles (opcional)',
                  hintText: 'Por ejemplo: Merienda y pelota',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text('Día:', style: estiloEtiqueta),
              const SizedBox(height: 6),
              OutlinedButton.icon(
                onPressed: _guardando ? null : _elegirFecha,
                icon: Icon(Icons.calendar_today, size: context.medida(26)),
                label: Text(
                  _textoFecha(_fecha),
                  style: TextStyle(
                    fontSize: context.letra(Letra.normal),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: Size.fromHeight(context.medida(60)),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  botonHora('Empieza', _inicio, true),
                  const SizedBox(width: 14),
                  botonHora('Termina', _fin, false),
                ],
              ),
              if (errorVisible != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.red.shade700, width: 2),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            color: Colors.red.shade800,
                            size: context.medida(30),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              errorVisible,
                              style: TextStyle(
                                fontSize: context.letra(Letra.detalle),
                                fontWeight: FontWeight.w800,
                                color: Colors.red.shade900,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (errorHorario != null) ...[
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: _guardando ? null : _ponerTardeSegura,
                          icon: const Icon(Icons.nights_stay_outlined),
                          label: Text(
                            'Poner a las 16:00',
                            style: TextStyle(
                              fontSize: context.letra(Letra.detalle),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _guardando
                          ? null
                          : () => Navigator.of(context).pop(false),
                      style: OutlinedButton.styleFrom(
                        minimumSize: Size.fromHeight(context.medida(60)),
                      ),
                      child: Text(
                        'Cancelar',
                        style: TextStyle(fontSize: context.letra(Letra.normal)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed:
                          (_guardando || errorHorario != null) ? null : _guardar,
                      icon: _guardando
                          ? SizedBox(
                              width: context.medida(24),
                              height: context.medida(24),
                              child: const CircularProgressIndicator(
                                strokeWidth: 3,
                                color: Colors.white,
                              ),
                            )
                          : Icon(Icons.check, size: context.medida(30)),
                      label: Text(
                        _esEdicion ? 'GUARDAR' : 'AÑADIR',
                        style: TextStyle(
                          fontSize: context.letra(Letra.normal),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: p.greenDark,
                        minimumSize: Size.fromHeight(context.medida(60)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
