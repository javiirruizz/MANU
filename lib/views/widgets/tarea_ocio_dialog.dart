import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../data/arasaac_service.dart';
import '../../data/audio_service.dart';
import '../../data/tarea_repository.dart';
import '../../models/franja_dia.dart';
import '../../models/paso.dart';
import '../../models/tarea.dart';
import '../../models/usuario.dart';
import '../../viewmodels/agenda_view_model.dart';
import 'formulario_tarea.dart';
import 'pictograma_imagen.dart';

/// Opciones visuales predefinidas de ocio compartidas entre creación y
/// propuestas alternativas en modo «Solo pictogramas».
const planesOcioVisuales = <(String nombre, IconData icono)>[
  ('Parque', Icons.park_rounded),
  ('Cine', Icons.movie_rounded),
  ('Piscina', Icons.pool_rounded),
  ('Casa', Icons.home_rounded),
  ('Playa', Icons.beach_access_rounded),
  ('Biblioteca', Icons.local_library_rounded),
  ('Jugar', Icons.toys_rounded),
  ('Pintar', Icons.palette_rounded),
  ('Leer', Icons.menu_book_rounded),
  ('Pasear', Icons.directions_walk_rounded),
  ('Deporte', Icons.sports_soccer_rounded),
  ('Música', Icons.music_note_rounded),
];

/// Ventana, igual que Nueva tarea, para que el alumno cree o edite
/// actividades en "Mi tiempo libre".
Future<bool?> mostrarTareaOcio(
  BuildContext context, {
  AgendaViewModel? vm,
  Usuario? alumno,
  TareaRepository? tareaRepository,
  List<Tarea> tareasExistentes = const [],
  DateTime? diaInicial,
  Tarea? tareaExistente,
  AudioService? audioService,
}) {
  assert(
    vm != null || (alumno != null && tareaRepository != null),
    'Indica vm o alumno + tareaRepository para guardar la actividad.',
  );
  // Sale encima de la agenda, como Nueva tarea, sin abrir otra pantalla
  final soloPicto = context.soloPictogramas;
  return showDialog<bool>(
    context: context,
    builder: (ctx) => SoloPictogramasScope(
      activo: soloPicto,
      child: TareaOcioPage(
        vm: vm,
        alumno: alumno,
        tareaRepository: tareaRepository,
        tareasExistentes: tareasExistentes,
        diaInicial: diaInicial,
        tareaExistente: tareaExistente,
        audioService: audioService,
      ),
    ),
  );
}

class TareaOcioPage extends StatefulWidget {
  const TareaOcioPage({
    super.key,
    this.vm,
    this.alumno,
    this.tareaRepository,
    this.tareasExistentes = const [],
    this.diaInicial,
    this.tareaExistente,
    this.audioService,
  });

  final AgendaViewModel? vm;
  final Usuario? alumno;
  final TareaRepository? tareaRepository;
  final List<Tarea> tareasExistentes;
  final DateTime? diaInicial;
  final Tarea? tareaExistente;
  final AudioService? audioService;

  @override
  State<TareaOcioPage> createState() => _TareaOcioPageState();
}

class _TareaOcioPageState extends State<TareaOcioPage> {
  late final TextEditingController _nombreCtrl;
  late final TextEditingController _lugarCtrl;
  late DateTime _fecha;
  late TimeOfDay _horaInicio;
  late TimeOfDay _horaFinal;
  String _consulta = '';
  Timer? _espera;
  bool _guardando = false;
  String? _errorFormulario;
  AudioService? _audioOwned;

  AudioService get _audio =>
      widget.audioService ?? (_audioOwned ??= AudioService());

  void _leer(String texto) {
    if (widget.audioService != null) {
      widget.audioService!.leerTexto(texto);
    } else if (widget.vm != null) {
      widget.vm!.readAloud(texto);
    } else {
      _audio.leerTexto(texto);
    }
  }

  bool get _esEdicion => widget.tareaExistente != null;

  DateTime get _hoyBase {
    if (widget.vm != null) return widget.vm!.hoy;
    final ref = widget.diaInicial ?? DateTime.now();
    return DateTime(ref.year, ref.month, ref.day);
  }

  @override
  void initState() {
    super.initState();
    final existente = widget.tareaExistente;
    _nombreCtrl = TextEditingController(text: existente?.nombre ?? '');
    _lugarCtrl = TextEditingController(text: existente?.ubicacion ?? '');
    final base = existente?.fecha ?? widget.diaInicial ?? _hoyBase;
    _fecha = DateTime(base.year, base.month, base.day);

    if (existente != null) {
      _horaInicio = TimeOfDay.fromDateTime(existente.horaInicio);
      _horaFinal = TimeOfDay.fromDateTime(existente.horaFinal);
      _consulta = existente.nombre;
    } else {
      _horaInicio = const TimeOfDay(hour: 16, minute: 0);
      _horaFinal = const TimeOfDay(hour: 17, minute: 0);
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
    _audioOwned?.detenerTodo();
    _espera?.cancel();
    _nombreCtrl.dispose();
    _lugarCtrl.dispose();
    super.dispose();
  }

  static int _minutos(TimeOfDay t) => t.hour * 60 + t.minute;

  static TimeOfDay _deMinutos(int minutos) {
    final m = minutos.clamp(0, 23 * 60 + 59);
    return TimeOfDay(hour: m ~/ 60, minute: m % 60);
  }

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

  String? get _errorHorarioActual {
    if (widget.vm != null) {
      return widget.vm!.validarHorarioOcio(
        horaInicio: _combinar(_horaInicio),
        horaFinal: _combinar(_horaFinal),
        ignorarTareaId: widget.tareaExistente?.id,
      );
    }
    return AgendaViewModel.validarHorarioOcioEnLista(
      tareas: widget.tareasExistentes,
      alumnoId: widget.alumno!.id,
      horaInicio: _combinar(_horaInicio),
      horaFinal: _combinar(_horaFinal),
      ignorarTareaId: widget.tareaExistente?.id,
    );
  }

  void _cambiarDia(int delta) {
    final primera = _hoyBase;
    final nueva = DateTime(_fecha.year, _fecha.month, _fecha.day + delta);
    if (nueva.isBefore(primera)) return;
    setState(() {
      _fecha = nueva;
      _errorFormulario = null;
    });
  }

  /// Al elegir la hora de inicio, la de fin se pone sola a continuación
  /// (con la misma duración que había). La de fin nunca puede ser anterior.
  Future<void> _elegirHora({required bool inicio}) async {
    final elegida = await elegirHora(
      context,
      inicial: inicio ? _horaInicio : _horaFinal,
      esInicio: inicio,
    );
    if (elegida == null || !mounted) {
      return;
    }
    setState(() {
      if (inicio) {
        final duracion = math.max(
          30,
          _minutos(_horaFinal) - _minutos(_horaInicio),
        );
        _horaInicio = elegida;
        _horaFinal = _deMinutos(_minutos(_horaInicio) + duracion);
        _errorFormulario = null;
      } else if (_minutos(elegida) <= _minutos(_horaInicio)) {
        _errorFormulario =
            'Tiene que terminar después de las ${textoHora(_horaInicio)}.';
      } else {
        _horaFinal = elegida;
        _errorFormulario = null;
      }
    });
  }

  void _ponerTardeSegura() {
    setState(() {
      _horaInicio = const TimeOfDay(hour: 16, minute: 0);
      _horaFinal = const TimeOfDay(hour: 17, minute: 0);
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
      Paso(id: '1', descripcion: nombre, orden: 1, pictogramaId: pictoId),
    ];
  }

  Future<void> _guardar() async {
    final nombre = _nombreCtrl.text.trim();
    final ubicacion = _lugarCtrl.text.trim();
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
    final inicioDt = _combinar(_horaInicio);
    final finDt = _combinar(_horaFinal);

    final String? errorGuardado;
    if (widget.vm != null) {
      if (_esEdicion) {
        final actualizada = widget.tareaExistente!.copyWith(
          nombre: nombre,
          fecha: _fecha,
          horaInicio: inicioDt,
          horaFinal: finDt,
          pasos: pasos,
          ubicacion: ubicacion,
        );
        errorGuardado = await widget.vm!.actualizarTareaOcio(actualizada);
      } else {
        errorGuardado = await widget.vm!.crearTareaOcio(
          nombre: nombre,
          ubicacion: ubicacion,
          fecha: _fecha,
          horaInicio: inicioDt,
          horaFinal: finDt,
          pasos: pasos,
        );
      }
    } else {
      errorGuardado = await _guardarEnRepositorio(
        nombre: nombre,
        ubicacion: ubicacion,
        inicioDt: inicioDt,
        finDt: finDt,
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

    final messenger = ScaffoldMessenger.of(context);
    final greenDark = context.palette.greenDark;
    final detalleSize = context.letra(Letra.detalle);
    Navigator.of(context).pop(true);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          _esEdicion
              ? '¡Actividad de tiempo libre actualizada!'
              : '¡Actividad añadida a Mi tiempo libre!',
          style: TextStyle(fontSize: detalleSize),
        ),
        backgroundColor: greenDark,
      ),
    );
  }

  Future<String?> _guardarEnRepositorio({
    required String nombre,
    required String ubicacion,
    required DateTime inicioDt,
    required DateTime finDt,
    required List<Paso> pasos,
  }) async {
    final alumno = widget.alumno!;
    final repo = widget.tareaRepository!;
    if (!alumno.puedeUsarTiempoLibre) {
      return 'No tienes acceso al módulo Mi tiempo libre.';
    }
    try {
      final horario = inicioDt.hour < FranjaDia.horaInicioTarde
          ? 'mañana'
          : 'tarde';
      if (_esEdicion) {
        final actualizada = widget.tareaExistente!.copyWith(
          nombre: nombre,
          fecha: _fecha,
          horario: horario,
          horaInicio: inicioDt,
          horaFinal: finDt,
          pasos: pasos,
          ubicacion: ubicacion,
        );
        await repo.actualizarTarea(actualizada);
      } else {
        final nueva = Tarea(
          id: '',
          nombre: nombre,
          descripcion: '',
          fecha: _fecha,
          horario: horario,
          horaInicio: inicioDt,
          horaFinal: finDt,
          aulaId: Tarea.aulaTiempoLibre,
          creadaPor: alumno.id,
          alumnoIds: [alumno.id],
          pasos: pasos,
          ubicacion: ubicacion,
        );
        await repo.guardarTarea(nueva);
      }
      return null;
    } catch (_) {
      return _esEdicion
          ? 'No se ha podido actualizar la actividad. Inténtalo otra vez.'
          : 'No se ha podido guardar la actividad. Inténtalo otra vez.';
    }
  }

  Widget _construirSoloPictogramas(
    BuildContext context,
    AppPalette p,
    String? errorVisible,
  ) {
    final seleccionado = _nombreCtrl.text.trim();
    Widget tile(String nombre, IconData icono) {
      final elegida = seleccionado == nombre;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Semantics(
            container: true,
            button: true,
            selected: elegida,
            onTap: _guardando
                ? null
                : () {
                    _espera?.cancel();
                    setState(() {
                      _nombreCtrl.text = nombre;
                      _consulta = nombre;
                      _errorFormulario = null;
                    });
                    _leer(nombre);
                  },
            label: nombre,
            excludeSemantics: true,
            child: Material(
              color: elegida ? p.selectedBg : p.cardTint,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: elegida ? p.primary : p.divider,
                  width: elegida ? 3.5 : 1.5,
                ),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: _guardando
                    ? null
                    : () {
                        _espera?.cancel();
                        setState(() {
                          _nombreCtrl.text = nombre;
                          _consulta = nombre;
                          _errorFormulario = null;
                        });
                        _leer(nombre);
                      },
                child: LayoutBuilder(
                  builder: (context, c) {
                    final lado = math
                        .min(c.maxWidth - 12, c.maxHeight - 12)
                        .clamp(36.0, 88.0);
                    return Center(
                      child: PictogramaImagen(
                        consulta: nombre,
                        size: lado,
                        iconoReserva: icono,
                        decorativa: true,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: p.surface,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  PictogramaImagen(
                    consulta: 'tiempo libre',
                    size: 46,
                    iconoReserva: Icons.celebration_outlined,
                    decorativa: true,
                  ),
                  const SizedBox(width: 12),
                  Semantics(
                    container: true,
                    button: true,
                    onTap: () => _leer('Elige un plan y la hora'),
                    label: 'Elige un plan y la hora',
                    excludeSemantics: true,
                    child: Material(
                      color: p.green,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => _leer('Elige un plan y la hora'),
                        child: const SizedBox(
                          width: 48,
                          height: 48,
                          child: Icon(
                            Icons.volume_up_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (errorVisible != null)
                    Semantics(
                      label: errorVisible,
                      child: Icon(
                        Icons.warning_amber_rounded,
                        color: p.orange,
                        size: 32,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: Column(
                  children: [
                    for (var fila = 0; fila < 3; fila++)
                      Expanded(
                        child: Row(
                          children: [
                            for (var col = 0; col < 4; col++)
                              tile(
                                planesOcioVisuales[fila * 4 + col].$1,
                                planesOcioVisuales[fila * 4 + col].$2,
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(Icons.schedule, color: p.primary, size: 28),
                  const SizedBox(width: 8),
                  for (final h in const [16, 17, 18, 19]) ...[
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Semantics(
                          container: true,
                          button: true,
                          selected:
                              _horaInicio.hour == h && _horaInicio.minute == 0,
                          onTap: _guardando
                              ? null
                              : () {
                                  setState(() {
                                    _horaInicio = TimeOfDay(hour: h, minute: 0);
                                    _horaFinal = TimeOfDay(
                                      hour: h + 1,
                                      minute: 0,
                                    );
                                    _errorFormulario = null;
                                  });
                                  _leer('A las $h');
                                },
                          label: '$h:00',
                          excludeSemantics: true,
                          child: ChoiceChip(
                            label: Center(
                              child: Text(
                                '$h:00',
                                style: TextStyle(
                                  fontSize: context.letra(Letra.detalle),
                                  fontWeight: FontWeight.w800,
                                  color:
                                      _horaInicio.hour == h &&
                                          _horaInicio.minute == 0
                                      ? Colors.white
                                      : p.textDark,
                                ),
                              ),
                            ),
                            selected:
                                _horaInicio.hour == h &&
                                _horaInicio.minute == 0,
                            selectedColor: p.primary,
                            onSelected: _guardando
                                ? null
                                : (_) {
                                    setState(() {
                                      _horaInicio = TimeOfDay(
                                        hour: h,
                                        minute: 0,
                                      );
                                      _horaFinal = TimeOfDay(
                                        hour: h + 1,
                                        minute: 0,
                                      );
                                      _errorFormulario = null;
                                    });
                                    _leer('A las $h');
                                  },
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      container: true,
                      button: true,
                      onTap: _guardando
                          ? null
                          : () => Navigator.of(context).pop(false),
                      label: 'Cancelar',
                      excludeSemantics: true,
                      child: OutlinedButton(
                        onPressed: _guardando
                            ? null
                            : () => Navigator.of(context).pop(false),
                        style: OutlinedButton.styleFrom(
                          minimumSize: Size.fromHeight(context.medida(60)),
                        ),
                        child: const Icon(Icons.close, size: 32),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: Semantics(
                      container: true,
                      button: true,
                      enabled:
                          !_guardando &&
                          seleccionado.isNotEmpty &&
                          errorVisible == null,
                      onTap:
                          (_guardando ||
                              seleccionado.isEmpty ||
                              errorVisible != null)
                          ? null
                          : _guardar,
                      label: 'Guardar',
                      excludeSemantics: true,
                      child: FilledButton(
                        onPressed:
                            (_guardando ||
                                seleccionado.isEmpty ||
                                errorVisible != null)
                            ? null
                            : _guardar,
                        style: FilledButton.styleFrom(
                          backgroundColor: p.greenDark,
                          minimumSize: Size.fromHeight(context.medida(60)),
                        ),
                        child: _guardando
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 3,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.check, size: 34),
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

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final errorHorario = _errorHorarioActual;
    final errorVisible = errorHorario ?? _errorFormulario;
    if (context.soloPictogramas && !_esEdicion) {
      final pantalla = MediaQuery.sizeOf(context);
      return Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: math.min(pantalla.width * 0.92, context.medida(720)),
          height: math.min(pantalla.height * 0.9, context.medida(820)),
          child: _construirSoloPictogramas(context, p, errorVisible),
        ),
      );
    }

    final esHoy = !_fecha.isAfter(_hoyBase);
    return VentanaFormulario(
      titulo: _esEdicion ? 'Cambiar actividad' : 'Nueva actividad',
      icono: _esEdicion ? Icons.edit_outlined : Icons.add_circle_outline,
      children: [
        const SizedBox(height: 18),
        CampoNombreConDibujo(
          controller: _nombreCtrl,
          consulta: _consulta,
          hint: 'Por ejemplo: Ir al parque',
          enabled: !_guardando,
          autofocus: !_esEdicion,
          onSubmitted: _guardar,
        ),
        const SizedBox(height: 16),
        CampoLugar(
          controller: _lugarCtrl,
          hint: 'Por ejemplo: En el parque de mi barrio',
          enabled: !_guardando,
        ),
        const SizedBox(height: 16),
        _selectorDia(context, p, esHoy),
        const SizedBox(height: 16),
        BotonesHora(
          inicio: _horaInicio,
          fin: _horaFinal,
          enabled: !_guardando,
          onElegir: (esInicio) => _elegirHora(inicio: esInicio),
        ),
        if (errorVisible != null) ...[
          const SizedBox(height: 14),
          ErrorFormulario(errorVisible),
          if (errorHorario != null) ...[
            const SizedBox(height: 8),
            Center(
              child: TextButton.icon(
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
            ),
          ],
        ],
        const SizedBox(height: 22),
        BotonesGuardar(
          guardando: _guardando,
          texto: _esEdicion ? 'GUARDAR' : 'AÑADIR',
          onCancelar: () => Navigator.of(context).pop(false),
          onGuardar: errorHorario != null ? null : _guardar,
        ),
      ],
    );
  }

  /// Día de la actividad: hoy o uno de los siguientes.
  Widget _selectorDia(BuildContext context, AppPalette p, bool esHoy) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: p.tabTrack,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Día anterior',
            iconSize: context.medida(30),
            onPressed: (_guardando || esHoy) ? null : () => _cambiarDia(-1),
            icon: const Icon(Icons.chevron_left),
          ),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.calendar_today,
                  size: context.medida(22),
                  color: p.primary,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    _textoFecha(_fecha),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: context.letra(Letra.normal),
                      fontWeight: FontWeight.w700,
                      color: p.textDark,
                    ),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Día siguiente',
            iconSize: context.medida(30),
            onPressed: _guardando ? null : () => _cambiarDia(1),
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }
}
