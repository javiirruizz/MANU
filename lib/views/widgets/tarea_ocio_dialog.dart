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

/// Pantalla accesible (sin popups ni scroll) para que el alumno cree o edite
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
  final pantalla = MediaQuery.sizeOf(context);
  final soloPicto = context.soloPictogramas;
  return showDialog<bool>(
    context: context,
    builder: (ctx) => SoloPictogramasScope(
      activo: soloPicto,
      child: Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: math.min(pantalla.width * 0.92, ctx.medida(720)),
          height: math.min(pantalla.height * 0.9, ctx.medida(820)),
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
  late DateTime _fecha;
  late TimeOfDay _inicio;
  late TimeOfDay _fin;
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
    final base = existente?.fecha ?? widget.diaInicial ?? _hoyBase;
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
    _audioOwned?.detenerTodo();
    _espera?.cancel();
    _nombreCtrl.dispose();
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

  String? get _errorHorarioActual {
    if (widget.vm != null) {
      return widget.vm!.validarHorarioOcio(
        horaInicio: _combinar(_inicio),
        horaFinal: _combinar(_fin),
        ignorarTareaId: widget.tareaExistente?.id,
      );
    }
    return AgendaViewModel.validarHorarioOcioEnLista(
      tareas: widget.tareasExistentes,
      alumnoId: widget.alumno!.id,
      horaInicio: _combinar(_inicio),
      horaFinal: _combinar(_fin),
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

  void _cambiarHora({required bool inicio, required int deltaMinutos}) {
    setState(() {
      if (inicio) {
        final duracion = math.max(30, _minutos(_fin) - _minutos(_inicio));
        final nuevoInicio = (_minutos(_inicio) + deltaMinutos).clamp(
          0,
          23 * 60 + 30,
        );
        _inicio = _deMinutos(nuevoInicio);
        _fin = _deMinutos(math.min(23 * 60 + 45, nuevoInicio + duracion));
        _errorFormulario = null;
      } else {
        final minFin = _minutos(_inicio) + 15;
        final nuevoFin = (_minutos(_fin) + deltaMinutos).clamp(
          minFin,
          23 * 60 + 45,
        );
        _fin = _deMinutos(nuevoFin);
        _errorFormulario = null;
      }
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
      Paso(id: '1', descripcion: nombre, orden: 1, pictogramaId: pictoId),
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
    if (widget.vm != null) {
      if (_esEdicion) {
        final actualizada = widget.tareaExistente!.copyWith(
          nombre: nombre,
          fecha: _fecha,
          horaInicio: inicioDt,
          horaFinal: finDt,
          pasos: pasos,
        );
        errorGuardado = await widget.vm!.actualizarTareaOcio(actualizada);
      } else {
        errorGuardado = await widget.vm!.crearTareaOcio(
          nombre: nombre,
          fecha: _fecha,
          horaInicio: inicioDt,
          horaFinal: finDt,
          pasos: pasos,
        );
      }
    } else {
      errorGuardado = await _guardarEnRepositorio(
        nombre: nombre,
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
                    final lado = math.min(c.maxWidth - 12, c.maxHeight - 12)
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
                          selected: _inicio.hour == h && _inicio.minute == 0,
                          onTap: _guardando
                              ? null
                              : () {
                                  setState(() {
                                    _inicio = TimeOfDay(hour: h, minute: 0);
                                    _fin = TimeOfDay(hour: h + 1, minute: 0);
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
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: _inicio.hour == h && _inicio.minute == 0
                                      ? Colors.white
                                      : p.textDark,
                                ),
                              ),
                            ),
                            selected: _inicio.hour == h && _inicio.minute == 0,
                            selectedColor: p.primary,
                            onSelected: _guardando
                                ? null
                                : (_) {
                                    setState(() {
                                      _inicio = TimeOfDay(hour: h, minute: 0);
                                      _fin = TimeOfDay(hour: h + 1, minute: 0);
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
                      enabled: !_guardando &&
                          seleccionado.isNotEmpty &&
                          errorVisible == null,
                      onTap: (_guardando ||
                              seleccionado.isEmpty ||
                              errorVisible != null)
                          ? null
                          : _guardar,
                      label: 'Guardar',
                      excludeSemantics: true,
                      child: FilledButton(
                        onPressed: (_guardando ||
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
      return _construirSoloPictogramas(context, p, errorVisible);
    }

    final estiloEtiqueta = TextStyle(
      fontSize: context.letra(Letra.normal),
      fontWeight: FontWeight.w800,
      color: p.textDark,
    );

    Widget botonHora(String etiqueta, TimeOfDay hora, bool inicio) {
      final minActual = _minutos(hora);
      final puedeQuitar = inicio
          ? minActual > 0
          : minActual > _minutos(_inicio) + 15;
      final puedeSumar = inicio
          ? minActual < 23 * 60 + 30
          : minActual < 23 * 60 + 45;
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(etiqueta, style: estiloEtiqueta, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              decoration: BoxDecoration(
                color: p.tabTrack,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: inicio
                        ? 'Quitar 15 minutos al inicio'
                        : 'Quitar 15 minutos al final',
                    iconSize: context.medida(28),
                    onPressed: (_guardando || !puedeQuitar)
                        ? null
                        : () => _cambiarHora(inicio: inicio, deltaMinutos: -15),
                    icon: const Icon(Icons.remove_rounded),
                  ),
                  Expanded(
                    child: Text(
                      _textoHora(hora),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: context.letra(Letra.destacado),
                        fontWeight: FontWeight.w800,
                        color: p.textDark,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: inicio
                        ? 'Sumar 15 minutos al inicio'
                        : 'Sumar 15 minutos al final',
                    iconSize: context.medida(28),
                    onPressed: (_guardando || !puedeSumar)
                        ? null
                        : () => _cambiarHora(inicio: inicio, deltaMinutos: 15),
                    icon: const Icon(Icons.add_rounded),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final esHoy = !_fecha.isAfter(_hoyBase);

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        // Es una ventana: se cierra con Cancelar
        automaticallyImplyLeading: false,
        title: Text(
          _esEdicion
              ? 'Editar actividad de ocio'
              : 'Nueva actividad de tiempo libre',
          style: TextStyle(
            color: p.primary,
            fontWeight: FontWeight.w800,
            fontSize: 26,
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: context.medida(680)),
            child: LayoutBuilder(
              builder: (context, c) => Padding(
                padding: const EdgeInsets.all(20),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: math.max(0.0, c.maxWidth - 40),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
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
                                  Text(
                                    '¿Qué vas a hacer?',
                                    style: estiloEtiqueta,
                                  ),
                                  const SizedBox(height: 6),
                                  TextField(
                                    controller: _nombreCtrl,
                                    autofocus: !_esEdicion,
                                    enabled: !_guardando,
                                    textCapitalization:
                                        TextCapitalization.sentences,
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
                        const SizedBox(height: 16),
                        Text('Día:', style: estiloEtiqueta),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: p.tabTrack,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              IconButton(
                                tooltip: 'Día anterior',
                                iconSize: context.medida(30),
                                onPressed: (_guardando || esHoy)
                                    ? null
                                    : () => _cambiarDia(-1),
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
                                onPressed: _guardando
                                    ? null
                                    : () => _cambiarDia(1),
                                icon: const Icon(Icons.chevron_right),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            botonHora('Empieza', _inicio, true),
                            const SizedBox(width: 14),
                            botonHora('Termina', _fin, false),
                          ],
                        ),
                        if (errorVisible != null) ...[
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.red.shade50,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: Colors.red.shade700,
                                width: 2,
                              ),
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
                                          fontSize: context.letra(
                                            Letra.detalle,
                                          ),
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
                                    onPressed: _guardando
                                        ? null
                                        : _ponerTardeSegura,
                                    icon: const Icon(
                                      Icons.nights_stay_outlined,
                                    ),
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
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: _guardando
                                    ? null
                                    : () => Navigator.of(context).pop(false),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: Size.fromHeight(
                                    context.medida(60),
                                  ),
                                ),
                                child: Text(
                                  'Cancelar',
                                  style: TextStyle(
                                    fontSize: context.letra(Letra.normal),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: FilledButton.icon(
                                onPressed: (_guardando || errorHorario != null)
                                    ? null
                                    : _guardar,
                                icon: _guardando
                                    ? SizedBox(
                                        width: context.medida(24),
                                        height: context.medida(24),
                                        child: const CircularProgressIndicator(
                                          strokeWidth: 3,
                                          color: Colors.white,
                                        ),
                                      )
                                    : Icon(
                                        Icons.check,
                                        size: context.medida(30),
                                      ),
                                label: Text(
                                  _esEdicion ? 'GUARDAR' : 'AÑADIR',
                                  style: TextStyle(
                                    fontSize: context.letra(Letra.normal),
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: p.greenDark,
                                  minimumSize: Size.fromHeight(
                                    context.medida(60),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
