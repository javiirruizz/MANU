import 'dart:math' as math;
import '../../core/tamanos.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_colors.dart';
import '../../data/clase_repository.dart';
import '../../models/clase.dart';
import '../../models/paso.dart';
import '../../models/tarea.dart';
import '../../models/usuario.dart';
import '../../data/agenda_pdf_service.dart';
import '../../models/menu.dart';
import '../../core/app_theme.dart';
import '../widgets/pictograma_imagen.dart';
import '../widgets/activar_plan_b_dialog.dart';
import '../../models/plan_b.dart';
import '../../models/tarea_predefinida.dart';
import '../../data/menu_mensual_pdf.dart';
import '../widgets/formulario_tarea.dart';
import '../widgets/menu_mensual_dialog.dart';

enum TipoAsignacion { individual, grupal, clase, recurrente }

enum FrecuenciaRecurrencia { diario, semanal, diasLectivos, diasConcretos }

/// Cómo se repite una tarea recurrente. Con
/// [FrecuenciaRecurrencia.diasConcretos] solo los días de la semana de [dias]
/// (DateTime.monday, DateTime.wednesday...).
class Recurrencia {
  const Recurrencia(this.frecuencia, {this.dias = const {}});

  final FrecuenciaRecurrencia frecuencia;
  final Set<int> dias;
}

/// Pantalla del Gestor de Planificación y Asignación de Tareas (HU 07 & HU 08.2).
class GestorTareasPage extends StatefulWidget {
  const GestorTareasPage({
    super.key,
    this.alumnos = const [],
    this.tareas = const [],
    this.aulas = const [],
    this.profesorId = '',
    required this.fechaSeleccionada,
    this.onGuardarTarea,
    this.onActualizarTarea,
    this.onEliminarTarea,
    this.onCerrarTarea,
    this.onReabrirTarea,
    this.onActivarPlanB,
    this.onDesactivarPlanB,
    this.onFechaCambiada,
    this.subiendoMultimedia = false,
    this.onSubirVideo,
    this.onSubirAudio,
    this.onObtenerMenusSemana,
    this.onObtenerTareasSemana,
    this.onAvisarMenuFamilias,
  });

  final List<Usuario> alumnos;
  final List<Tarea> tareas;
  final List<String> aulas;
  final String profesorId;
  final bool subiendoMultimedia;
  final Future<String?> Function()? onSubirVideo;
  final Future<String?> Function()? onSubirAudio;
  final Future<List<Menu>> Function(String comedorId, DateTime lunes)?
  onObtenerMenusSemana;
  final Future<List<Tarea>> Function(DateTime lunes)? onObtenerTareasSemana;

  /// Avisa a las familias de que ya está el menú del mes. Devuelve a
  /// cuántas ha avisado.
  final Future<int> Function(DateTime mes)? onAvisarMenuFamilias;

  final FutureOr<dynamic> Function(
    Tarea nuevaTarea,
    TipoAsignacion tipo,
    Recurrencia? recurrencia,
  )?
  onGuardarTarea;
  final FutureOr<dynamic> Function(Tarea tareaActualizada)? onActualizarTarea;
  final FutureOr<dynamic> Function(String tareaId)? onEliminarTarea;
  final Future<bool> Function(Tarea tarea)? onCerrarTarea;
  final Future<bool> Function(Tarea tarea)? onReabrirTarea;

  /// HU 25: activar a mano el Plan B (tarea, motivo, palabra del pictograma).
  final Future<bool> Function(Tarea tarea, String motivo, String pictograma)?
  onActivarPlanB;
  final Future<bool> Function(Tarea tarea)? onDesactivarPlanB;
  final Future<void> Function(DateTime nuevaFecha)? onFechaCambiada;
  final DateTime fechaSeleccionada;

  @override
  State<GestorTareasPage> createState() => _GestorTareasPageState();
}

class _GestorTareasPageState extends State<GestorTareasPage> {
  // ---- Filtros del Cronograma ----
  late DateTime _fechaSeleccionada;
  List<Clase> _clases = [];

  @override
  void initState() {
    super.initState();
    _fechaSeleccionada = widget.fechaSeleccionada;
    _cargarClases();
  }

  Future<void> _cargarClases() async {
    try {
      final lista = await ClaseRepository().getClases();
      if (mounted) setState(() => _clases = lista);
    } catch (_) {}
  }

  String? _filtroAlumnoId;
  final _filtroAulaCtrl = TextEditingController();

  // ---- Tarea en Edición ----
  Tarea? _tareaEnEdicion;

  // ---- Formulario de Asignación ----
  final _formKey = GlobalKey<FormState>();
  final _nombreCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _aulaCtrl = TextEditingController();
  final _enlaceWebCtrl = TextEditingController();
  final _nuevoPasoCtrl = TextEditingController();
  final _planBNombreCtrl = TextEditingController();
  final _planBDescCtrl = TextEditingController();
  List<Paso> _pasos = [];
  String? _audioUrl;
  String? _videoUrl;

  TipoAsignacion _tipoAsignacion = TipoAsignacion.individual;
  FrecuenciaRecurrencia _frecuencia = FrecuenciaRecurrencia.semanal;
  final Set<int> _diasRepeticion = {};

  String? _alumnoSeleccionadoId;
  String? _claseSeleccionadaId;
  final Set<String> _alumnosGrupalesIds = {};

  TimeOfDay _horaInicio = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _horaFinal = const TimeOfDay(hour: 10, minute: 0);

  bool _cierreAutomatico = false;
  bool _guardando = false;

  DateTime _lunesDe(DateTime f) =>
      DateTime(f.year, f.month, f.day).subtract(Duration(days: f.weekday - 1));

  /// Pictograma de la tarea: el primero asociado o, si no, el del último paso.
  String? _urlPictograma(Tarea t) {
    if (t.pictogramas.isNotEmpty) {
      final u = t.pictogramas.first.urlResuelta;
      return u.startsWith('http') ? u : null;
    }
    final id = t.pictogramaId;
    if (id == null || id.isEmpty) return null;
    return 'https://static.arasaac.org/pictograms/$id/${id}_300.png';
  }

  /// Menú del comedor de un mes entero para imprimirlo o guardarlo en PDF
  /// y avisar a las familias de que ya pueden verlo.
  Future<void> _menuDelMes() async {
    final eleccion = await elegirMenuMensual(
      context,
      conAvisoFamilias: widget.onAvisarMenuFamilias != null,
    );
    if (eleccion == null || !mounted) return;
    final mes = eleccion.mes;
    if (eleccion.accion == AccionMenuMensual.avisarFamilias) {
      await _avisarMenuFamilias(mes);
      return;
    }
    final imprimir = eleccion.accion == AccionMenuMensual.imprimir;

    final messenger = ScaffoldMessenger.of(context);
    final comedorId =
        widget.alumnos
            .where((a) => a.id == _filtroAlumnoId)
            .map((a) => a.comedorId)
            .firstOrNull ??
        'comedor_principal';

    // Se piden los menús semana a semana, desde el lunes de la primera
    final platos = <DateTime, List<PlatoPdf>>{};
    final ultimo = DateTime(mes.year, mes.month + 1, 0);
    var lunes = _lunesDe(mes);
    while (!lunes.isAfter(ultimo) && widget.onObtenerMenusSemana != null) {
      try {
        for (final m in await widget.onObtenerMenusSemana!(comedorId, lunes)) {
          platos[DateTime(m.fecha.year, m.fecha.month, m.fecha.day)] =
              MenuMensualPdf.platosPdf(m);
        }
      } catch (e) {
        debugPrint('Menú de la semana $lunes no cargado: $e');
      }
      lunes = DateTime(lunes.year, lunes.month, lunes.day + 7);
    }

    messenger.showSnackBar(
      const SnackBar(content: Text('Preparando el menú...')),
    );

    // Platos sin pictograma: se buscan por su nombre, como en la pantalla,
    // para que lo entiendan también los que aún no leen
    final encontrados = await MenuMensualPdf.pictosPorNombre([
      for (final lista in platos.values) ...lista,
    ]);
    platos.updateAll(
      (_, lista) => [
        for (final p in lista) MenuMensualPdf.conPicto(p, encontrados),
      ],
    );
    try {
      final servicio = AgendaPdfService();
      final bytes = await servicio.generarMenuMensual(mes: mes, platos: platos);
      final archivo = MenuMensualPdf.nombreArchivo(mes);
      if (imprimir) {
        await servicio.imprimir(bytes, archivo);
      } else {
        await servicio.compartir(bytes, archivo);
      }
    } catch (e, st) {
      debugPrint('Error PDF menú: $e\n$st');
      messenger.showSnackBar(
        SnackBar(content: Text('No se pudo generar el menú: $e')),
      );
    }
  }

  /// Avisa a las familias de los alumnos de que ya está el menú de [mes].
  Future<void> _avisarMenuFamilias(DateTime mes) async {
    final messenger = ScaffoldMessenger.of(context);
    final avisadas = await widget.onAvisarMenuFamilias!(mes);
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          avisadas == 0
              ? 'No hay familias a las que avisar.'
              : 'Avisadas $avisadas familias del menú de ${MenuMensualPdf.nombreMes(mes)}.',
        ),
      ),
    );
  }

  Future<void> _exportar({required bool imprimir}) async {
    final messenger = ScaffoldMessenger.of(context);
    final lunes = _lunesDe(_fechaSeleccionada);
    final domingo = DateTime(lunes.year, lunes.month, lunes.day + 6);

    var fuente = widget.tareas;
    if (widget.onObtenerTareasSemana != null) {
      try {
        final remotas = await widget.onObtenerTareasSemana!(lunes);
        if (remotas.isNotEmpty) fuente = remotas;
      } catch (_) {}
    }

    // Tareas de la semana, de un alumno o de todos (grupo)
    final semana = fuente.where((t) {
      final f = DateTime(t.fecha.year, t.fecha.month, t.fecha.day);
      final enSemana = !f.isBefore(lunes) && !f.isAfter(domingo);
      final delAlumno =
          _filtroAlumnoId == null || t.alumnoIds.contains(_filtroAlumnoId);
      return enSemana && delAlumno;
    }).toList();

    if (semana.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('No hay tareas esta semana para exportar.'),
        ),
      );
      return;
    }

    // Comedor del alumno filtrado (o el principal en la vista de grupo)
    final comedorId =
        widget.alumnos
            .where((a) => a.id == _filtroAlumnoId)
            .map((a) => a.comedorId)
            .firstOrNull ??
        'comedor_principal';

    var menus = <Menu>[];
    if (widget.onObtenerMenusSemana != null) {
      try {
        menus = await widget.onObtenerMenusSemana!(comedorId, lunes);
      } catch (_) {
        // Sin menú: se imprime el bloque vacío
      }
    }

    // Pictogramas de los platos de toda la semana
    final encontrados = await MenuMensualPdf.pictosPorNombre([
      for (final m in menus) ...MenuMensualPdf.platosPdf(m),
    ]);

    Menu? menuDe(DateTime d) => menus
        .where(
          (m) =>
              m.fecha.year == d.year &&
              m.fecha.month == d.month &&
              m.fecha.day == d.day,
        )
        .firstOrNull;

    final dias = <DiaPdf>[];
    for (var i = 0; i < 7; i++) {
      final dia = DateTime(lunes.year, lunes.month, lunes.day + i);
      final delDia =
          semana
              .where(
                (t) =>
                    t.fecha.year == dia.year &&
                    t.fecha.month == dia.month &&
                    t.fecha.day == dia.day,
              )
              .toList()
            ..sort((a, b) => a.horaInicio.compareTo(b.horaInicio));
      if (i >= 5 && delDia.isEmpty) continue; // fin de semana vacío

      dias.add(
        DiaPdf(
          fecha: dia,
          menu: [
            for (final p in MenuMensualPdf.platosPdf(menuDe(dia)))
              MenuMensualPdf.conPicto(p, encontrados),
          ],
          tareas: [
            for (final t in delDia)
              TareaPdf(
                inicio: t.horaInicio,
                fin: t.horaFinal,
                nombre: t.nombre,
                pictogramaUrl: _urlPictograma(t),
              ),
          ],
        ),
      );
    }

    final nombreAlumno = _filtroAlumnoId == null
        ? 'Todos los alumnos'
        : widget.alumnos
              .firstWhere(
                (a) => a.id == _filtroAlumnoId,
                orElse: () => Usuario(
                  id: '',
                  nombreUsuario: '',
                  nombre: 'Alumno',
                  rol: RolUsuario.alumno,
                ),
              )
              .nombre;

    messenger.showSnackBar(
      const SnackBar(content: Text('Preparando el documento...')),
    );

    try {
      final servicio = AgendaPdfService();
      final bytes = await servicio.generar(
        titulo: 'Agenda · $nombreAlumno',
        dias: dias,
      );
      final archivo = 'agenda_${lunes.year}-${lunes.month}-${lunes.day}';
      if (imprimir) {
        await servicio.imprimir(bytes, archivo);
      } else {
        await servicio.compartir(bytes, archivo);
      }
    } catch (e, st) {
      debugPrint('Error PDF: $e\n$st');
      messenger.showSnackBar(
        SnackBar(content: Text('No se pudo generar el PDF: $e')),
      );
    }
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _descCtrl.dispose();
    _aulaCtrl.dispose();
    _filtroAulaCtrl.dispose();
    _enlaceWebCtrl.dispose();
    _nuevoPasoCtrl.dispose();
    _planBNombreCtrl.dispose();
    _planBDescCtrl.dispose();
    super.dispose();
  }

  void _cambiarDia(int dias) {
    final nuevaFecha = _fechaSeleccionada.add(Duration(days: dias));
    setState(() => _fechaSeleccionada = nuevaFecha);
    if (widget.onFechaCambiada != null) {
      widget.onFechaCambiada!(nuevaFecha);
    }
  }

  void _limpiarFormulario() {
    _formKey.currentState?.reset();
    _nombreCtrl.clear();
    _descCtrl.clear();
    _aulaCtrl.clear();
    _enlaceWebCtrl.clear();
    _nuevoPasoCtrl.clear();
    _planBNombreCtrl.clear();
    _planBDescCtrl.clear();
    setState(() {
      _tareaEnEdicion = null;
      _pasos = [];
      _alumnoSeleccionadoId = null;
      _claseSeleccionadaId = null;
      _audioUrl = null;
      _videoUrl = null;
      _alumnosGrupalesIds.clear();
      _tipoAsignacion = TipoAsignacion.individual;
      _frecuencia = FrecuenciaRecurrencia.semanal;
      _diasRepeticion.clear();
      _horaInicio = const TimeOfDay(hour: 9, minute: 0);
      _horaFinal = const TimeOfDay(hour: 10, minute: 0);
      _cierreAutomatico = false;
    });
  }

  void _cargarTareaParaEdicion(Tarea tarea) {
    setState(() {
      _tareaEnEdicion = tarea;
      _nombreCtrl.text = tarea.nombre;
      _descCtrl.text = tarea.descripcion;
      _aulaCtrl.text = tarea.aulaId;
      _enlaceWebCtrl.text = tarea.enlaceWeb ?? '';
      _nuevoPasoCtrl.clear();
      _pasos = List<Paso>.from(tarea.pasos)
        ..sort((a, b) => a.orden.compareTo(b.orden));
      _audioUrl = tarea.audioUrl;
      _videoUrl = tarea.videoUrl;
      _horaInicio = TimeOfDay.fromDateTime(tarea.horaInicio);
      _horaFinal = TimeOfDay.fromDateTime(tarea.horaFinal);
      _cierreAutomatico = tarea.cierreAutomatico;
      _planBNombreCtrl.text = tarea.planB?.nombre ?? '';
      _planBDescCtrl.text = tarea.planB?.descripcion ?? '';

      final invitados = tarea.alumnosInvitadosIds;
      if (invitados.length == 1 && !tarea.requiereAutorizacion) {
        _tipoAsignacion = TipoAsignacion.individual;
        _alumnoSeleccionadoId = invitados.first;
        _claseSeleccionadaId = null;
        _alumnosGrupalesIds.clear();
      } else {
        _tipoAsignacion = TipoAsignacion.grupal;
        _alumnoSeleccionadoId = null;
        _claseSeleccionadaId = null;
        _alumnosGrupalesIds.clear();
        _alumnosGrupalesIds.addAll(invitados);
      }
    });
  }

  List<Paso> _renumerarPasos(List<Paso> lista) => [
    for (var i = 0; i < lista.length; i++) lista[i].copyWith(orden: i + 1),
  ];

  /// Rellena el formulario con una tarea del centro ya hecha (reprografía,
  /// guía de la visita). Solo falta elegir alumnos y hora.
  /// Si la tarea que se está creando es "Pasar lista".
  bool get _esPasarLista =>
      TareaPredefinida.es(TareaPredefinida.pasarLista, _nombreCtrl.text);

  /// Alumnos a los que se puede asignar la tarea: para "Pasar lista", solo
  /// los que el profesor ha marcado que saben pasar lista.
  List<Usuario> get _alumnosElegibles => _esPasarLista
      ? widget.alumnos
            .where((a) => a.tienePermiso(PermisoUsuario.pasarLista))
            .toList()
      : widget.alumnos;

  void _usarPredefinida(TareaPredefinida t) {
    final base = DateTime.now().microsecondsSinceEpoch;
    setState(() {
      _nombreCtrl.text = t.nombre;
      _descCtrl.text = t.descripcion;
      _aulaCtrl.text = t.aula;
      _pasos = [
        for (var i = 0; i < t.pasos.length; i++)
          Paso(
            id: 'paso_${base}_${i + 1}',
            descripcion: t.pasos[i],
            orden: i + 1,
          ),
      ];
    });
  }

  void _agregarPaso() {
    final texto = _nuevoPasoCtrl.text.trim();
    if (texto.isEmpty) return;

    final nuevo = Paso(
      id: 'paso_${DateTime.now().microsecondsSinceEpoch}_${_pasos.length + 1}',
      descripcion: texto,
      orden: _pasos.length + 1,
    );
    _nuevoPasoCtrl.clear();
    setState(() => _pasos = [..._pasos, nuevo]);
  }

  void _reordenarPasos(int oldIndex, int newIndex) {
    final lista = List<Paso>.from(_pasos);
    final movido = lista.removeAt(oldIndex);
    lista.insert(newIndex, movido);
    setState(() => _pasos = _renumerarPasos(lista));
  }

  void _moverPaso(int index, int delta) {
    final destino = index + delta;
    if (destino < 0 || destino >= _pasos.length) return;
    final lista = List<Paso>.from(_pasos);
    final movido = lista.removeAt(index);
    lista.insert(destino, movido);
    setState(() => _pasos = _renumerarPasos(lista));
  }

  Future<void> _editarPaso(int index) async {
    final nuevoTexto = await showDialog<String>(
      context: context,
      builder: (_) =>
          _EditarPasoDialog(descripcionInicial: _pasos[index].descripcion),
    );
    if (nuevoTexto == null || !mounted) return;
    setState(() {
      final lista = List<Paso>.from(_pasos);
      lista[index] = lista[index].copyWith(descripcion: nuevoTexto);
      _pasos = lista;
    });
  }

  void _eliminarPaso(int index) {
    final lista = List<Paso>.from(_pasos)..removeAt(index);
    setState(() => _pasos = _renumerarPasos(lista));
  }

  DateTime _combinarFechaYHora(DateTime fecha, TimeOfDay hora) {
    return DateTime(fecha.year, fecha.month, fecha.day, hora.hour, hora.minute);
  }

  List<String> _obtenerAlumnosSeleccionados() {
    return switch (_tipoAsignacion) {
      TipoAsignacion.individual =>
        _alumnoSeleccionadoId != null ? [_alumnoSeleccionadoId!] : [],
      TipoAsignacion.grupal ||
      TipoAsignacion.recurrente => _alumnosGrupalesIds.toList(),
      TipoAsignacion.clase =>
        _claseSeleccionadaId == null
            ? []
            : widget.alumnos
                  .where((a) => a.claseId == _claseSeleccionadaId)
                  .map((a) => a.id)
                  .toList(),
    };
  }

  List<Tarea> _obtenerSolapamientos() {
    final nuevaInicio = _combinarFechaYHora(_fechaSeleccionada, _horaInicio);
    final nuevaFin = _combinarFechaYHora(_fechaSeleccionada, _horaFinal);

    if (!nuevaFin.isAfter(nuevaInicio)) return [];

    final List<String> alumnosAfectados = _obtenerAlumnosSeleccionados();

    if (alumnosAfectados.isEmpty) return [];

    final tareasDelDia = widget.tareas.where(
      (t) =>
          t.id != _tareaEnEdicion?.id &&
          t.fecha.year == _fechaSeleccionada.year &&
          t.fecha.month == _fechaSeleccionada.month &&
          t.fecha.day == _fechaSeleccionada.day,
    );

    final List<Tarea> enConflicto = [];

    for (final tarea in tareasDelDia) {
      final comparteAlumno = tarea.alumnosInvitadosIds.any(
        (id) => alumnosAfectados.contains(id),
      );
      if (!comparteAlumno) continue;

      final solapa =
          nuevaInicio.isBefore(tarea.horaFinal) &&
          nuevaFin.isAfter(tarea.horaInicio);
      if (solapa) {
        enConflicto.add(tarea);
      }
    }

    return enConflicto;
  }

  InputDecoration _deco(
    AppPalette p,
    String etiqueta, {
    String? hint,
    IconData? icono,
    bool compacto = false,
  }) => InputDecoration(
    labelText: etiqueta,
    labelStyle: TextStyle(fontSize: context.letra(Letra.detalle)),
    hintText: hint,
    prefixIcon: icono == null ? null : Icon(icono, size: 26),
    filled: true,
    fillColor: p.background,
    isDense: compacto,
    contentPadding: EdgeInsets.symmetric(
      horizontal: 16,
      vertical: compacto ? 12 : 18,
    ),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
  );

  ButtonStyle get _estiloSecundario => OutlinedButton.styleFrom(
    minimumSize: const Size(0, 54),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    textStyle: TextStyle(
      fontSize: context.letra(Letra.detalle),
      fontWeight: FontWeight.w700,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final solapamientos = _obtenerSolapamientos();

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        title: Text('Planificador y Asignación de Tareas', style: null),
        actions: [
          IconButton(
            icon: Icon(Icons.print_outlined, color: p.primary, size: 28),
            tooltip: 'Exportar/Imprimir',
            onPressed: () => _exportar(imprimir: true),
          ),
          IconButton(
            icon: Icon(
              Icons.picture_as_pdf_outlined,
              color: p.primary,
              size: 28,
            ),
            tooltip: 'Guardar PDF',
            onPressed: () => _exportar(imprimir: false),
          ),
          IconButton(
            icon: Icon(Icons.restaurant_menu, color: p.primary, size: 28),
            tooltip: 'Imprimir el menú del mes',
            onPressed: _menuDelMes,
          ),
          IconButton(
            icon: Icon(
              Icons.calendar_today_outlined,
              color: p.primary,
              size: 28,
            ),
            tooltip: 'Cambiar fecha',
            onPressed: _seleccionarFecha,
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Text(
                '${_fechaSeleccionada.day.toString().padLeft(2, '0')}/${_fechaSeleccionada.month.toString().padLeft(2, '0')}/${_fechaSeleccionada.year}',
                style: TextStyle(
                  fontSize: context.letra(Letra.detalle),
                  fontWeight: FontWeight.w800,
                  color: p.textDark,
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 5, child: _buildCronogramaPanel()),
              const SizedBox(width: 12),
              Expanded(
                flex: 6,
                child: _buildFormularioAsignacion(solapamientos),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCronogramaPanel() {
    final p = context.palette;
    final textoFiltroAula = _filtroAulaCtrl.text.trim().toLowerCase();

    final tareasDelDia = widget.tareas.where((t) {
      final mismaFecha =
          t.fecha.year == _fechaSeleccionada.year &&
          t.fecha.month == _fechaSeleccionada.month &&
          t.fecha.day == _fechaSeleccionada.day;
      if (!mismaFecha) return false;

      if (_filtroAlumnoId != null &&
          !t.alumnosInvitadosIds.contains(_filtroAlumnoId)) {
        return false;
      }

      if (textoFiltroAula.isNotEmpty) {
        final aulaTarea = t.aulaId.trim().toLowerCase();
        if (!aulaTarea.contains(textoFiltroAula)) {
          return false;
        }
      }

      return true;
    }).toList()..sort((a, b) => a.horaInicio.compareTo(b.horaInicio));

    final hoy = DateTime.now();
    final esHoy =
        _fechaSeleccionada.year == hoy.year &&
        _fechaSeleccionada.month == hoy.month &&
        _fechaSeleccionada.day == hoy.day;

    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Jornada Escolar',
            style: TextStyle(
              fontSize: context.letra(Letra.normal),
              fontWeight: FontWeight.w800,
              color: p.textDark,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 220,
                child: TextField(
                  controller: _filtroAulaCtrl,
                  style: TextStyle(fontSize: context.letra(Letra.detalle)),
                  decoration: InputDecoration(
                    hintText: 'Buscar aula...',
                    prefixIcon: Icon(Icons.search, color: p.textSoft),
                    suffixIcon: _filtroAulaCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 20),
                            onPressed: () {
                              setState(() {
                                _filtroAulaCtrl.clear();
                              });
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: p.background,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 14,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onChanged: (val) {
                    setState(() {});
                  },
                ),
              ),
              Container(
                height: 52,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: p.background,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: DropdownButton<String?>(
                  value: _filtroAlumnoId,
                  underline: const SizedBox(),
                  hint: Text(
                    'Todos los alumnos',
                    style: TextStyle(fontSize: context.letra(Letra.detalle)),
                  ),
                  style: TextStyle(
                    fontSize: context.letra(Letra.detalle),
                    fontWeight: FontWeight.w600,
                    color: p.textDark,
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Todos los alumnos'),
                    ),
                    ...widget.alumnos.map(
                      (a) => DropdownMenuItem<String?>(
                        value: a.id,
                        child: Text(a.nombre),
                      ),
                    ),
                  ],
                  onChanged: (val) => setState(() => _filtroAlumnoId = val),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // ---- Selector de día ----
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
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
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
                              color: p.textDark,
                              fontSize: context.letra(Letra.detalle),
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
                if (!esHoy)
                  TextButton(
                    onPressed: () {
                      final fechaActual = DateTime.now();
                      setState(() => _fechaSeleccionada = fechaActual);
                      if (widget.onFechaCambiada != null) {
                        widget.onFechaCambiada!(fechaActual);
                      }
                    },
                    child: Text(
                      'Hoy',
                      style: TextStyle(
                        fontSize: context.letra(Letra.detalle),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          Expanded(
            child: tareasDelDia.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.event_available,
                          size: 60,
                          color: p.textSoft,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'No hay tareas asignadas con estos filtros.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: context.letra(Letra.detalle),
                            color: p.textSoft,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    itemCount: tareasDelDia.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final tarea = tareasDelDia[index];
                      final esSeleccionada = _tareaEnEdicion?.id == tarea.id;
                      final horaStr =
                          '${tarea.horaInicio.hour.toString().padLeft(2, '0')}:${tarea.horaInicio.minute.toString().padLeft(2, '0')} - ${tarea.horaFinal.hour.toString().padLeft(2, '0')}:${tarea.horaFinal.minute.toString().padLeft(2, '0')}';

                      return InkWell(
                        onTap: () => _cargarTareaParaEdicion(tarea),
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: esSeleccionada ? p.cardTint : p.background,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: esSeleccionada
                                  ? p.primary
                                  : Colors.transparent,
                              width: 3,
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              PictogramaImagen(
                                id: tarea.pictogramaId,
                                consulta: tarea.nombre,
                                size: 56,
                                iconoReserva: Icons.event_note_outlined,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: p.primary,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            // Si no cabe, la hora se encoge
                                            child: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: Text(
                                                horaStr,
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: context.letra(
                                                    Letra.detalle,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        const Spacer(),
                                        // Iconos indicadores de recursos adjuntos
                                        if (tarea.audioUrl != null)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              left: 6,
                                            ),
                                            child: Icon(
                                              Icons.audiotrack,
                                              size: 20,
                                              color: p.primary,
                                            ),
                                          ),
                                        if (tarea.videoUrl != null)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              left: 6,
                                            ),
                                            child: Icon(
                                              Icons.videocam,
                                              size: 20,
                                              color: p.primary,
                                            ),
                                          ),
                                        if (tarea.enlaceWeb != null &&
                                            tarea.enlaceWeb!.isNotEmpty)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              left: 6,
                                            ),
                                            child: Icon(
                                              Icons.link,
                                              size: 20,
                                              color: p.primary,
                                            ),
                                          ),
                                        if (tarea.pasos.isNotEmpty)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              left: 6,
                                            ),
                                            child: Tooltip(
                                              message:
                                                  '${tarea.pasos.length} paso(s)',
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    Icons.checklist,
                                                    size: 20,
                                                    color: p.primary,
                                                  ),
                                                  Text(
                                                    '${tarea.pasos.length}',
                                                    style: TextStyle(
                                                      fontSize: context.letra(
                                                        Letra.detalle,
                                                      ),
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color: p.primary,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      tarea.nombre,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: context.letra(Letra.detalle),
                                        color: p.textDark,
                                      ),
                                    ),
                                    if (tarea.descripcion.isNotEmpty)
                                      Text(
                                        tarea.descripcion,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: p.textSoft,
                                          fontSize: context.letra(
                                            Letra.detalle,
                                          ),
                                        ),
                                      ),
                                    const SizedBox(height: 4),
                                    if (tarea.requiereAutorizacion) ...[
                                      Text(
                                        'Autorizados: ${tarea.totalAutorizados} de ${tarea.alumnosInvitadosIds.length} · Pendientes: ${tarea.totalPendientesAutorizacion} | Aula: ${tarea.aulaId.isEmpty ? 'Sin aula' : tarea.aulaId}',
                                        style: TextStyle(
                                          color: p.primary,
                                          fontSize: context.letra(
                                            Letra.detalle,
                                          ),
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: tarea.autorizaciones.entries.map((
                                          entry,
                                        ) {
                                          final nombreAlumno =
                                              widget.alumnos
                                                  .where(
                                                    (a) => a.id == entry.key,
                                                  )
                                                  .map((a) => a.nombre)
                                                  .firstOrNull ??
                                              entry.key;
                                          final auth = entry.value;
                                          final bg = auth.estaPermitida
                                              ? p.greenSoft
                                              : auth.estaDenegada
                                              ? Colors.red.shade50
                                              : p.orangeSoft;
                                          final fg = auth.estaPermitida
                                              ? p.greenDark
                                              : auth.estaDenegada
                                              ? Colors.red.shade700
                                              : p.orange;
                                          return Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: bg,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              '$nombreAlumno: ${auth.estado.etiqueta}',
                                              style: TextStyle(
                                                fontSize: context.letra(
                                                  Letra.detalle,
                                                ),
                                                fontWeight: FontWeight.w800,
                                                color: fg,
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    ] else
                                      Text(
                                        'Alumnos: ${tarea.alumnoIds.length} asignados | Aula: ${tarea.aulaId.isEmpty ? 'Sin aula' : tarea.aulaId}',
                                        style: TextStyle(
                                          color: p.textSoft,
                                          fontSize: context.letra(
                                            Letra.detalle,
                                          ),
                                        ),
                                      ),
                                    const SizedBox(height: 6),
                                    Builder(
                                      builder: (_) {
                                        final ids = _filtroAlumnoId != null
                                            ? [_filtroAlumnoId!]
                                            : tarea.alumnoIds;
                                        final cerradaSola = tarea
                                            .cerradaAutomaticamente(
                                              DateTime.now(),
                                            );
                                        final hechos = ids
                                            .where(tarea.estaCompletadaPor)
                                            .length;
                                        final todas =
                                            cerradaSola ||
                                            (ids.isNotEmpty &&
                                                hechos == ids.length);
                                        return Row(
                                          children: [
                                            Icon(
                                              todas
                                                  ? Icons.check_circle
                                                  : Icons
                                                        .radio_button_unchecked,
                                              size: 20,
                                              color: todas
                                                  ? p.greenDark
                                                  : p.textSoft,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              cerradaSola
                                                  ? 'Cerrada automáticamente'
                                                  : todas
                                                  ? 'Completada'
                                                  : hechos > 0
                                                  ? 'Completada por $hechos de ${ids.length}'
                                                  : 'Pendiente',
                                              style: TextStyle(
                                                fontSize: context.letra(
                                                  Letra.detalle,
                                                ),
                                                fontWeight: FontWeight.w800,
                                                color: todas
                                                    ? p.greenDark
                                                    : p.textSoft,
                                              ),
                                            ),
                                          ],
                                        );
                                      },
                                    ),
                                    if (tarea.planB != null)
                                      _resumenPlanB(tarea),
                                  ],
                                ),
                              ),
                              if (tarea.planB != null) _botonPlanB(tarea),
                              if (!tarea.cerradaAutomaticamente(DateTime.now()))
                                _botonCerrar(tarea),
                              IconButton(
                                icon: const Icon(
                                  Icons.delete_outline,
                                  color: Colors.redAccent,
                                  size: 28,
                                ),
                                tooltip: 'Eliminar tarea',
                                onPressed: () => _confirmarEliminacion(tarea),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  bool _esModalidadColectiva() {
    final seleccionados = _obtenerAlumnosSeleccionados();
    return _tipoAsignacion == TipoAsignacion.grupal ||
        _tipoAsignacion == TipoAsignacion.clase ||
        seleccionados.length > 1;
  }

  bool _esFueraHorarioEscolarSeleccionado() {
    final inicio = _combinarFechaYHora(_fechaSeleccionada, _horaInicio);
    final fin = _combinarFechaYHora(_fechaSeleccionada, _horaFinal);
    return Tarea.esFueraHorarioEscolar(inicio, fin);
  }

  Widget _buildFormularioAsignacion(List<Tarea> solapamientos) {
    final p = context.palette;
    final hayConflicto = solapamientos.isNotEmpty;
    final esEdicion = _tareaEnEdicion != null;
    final requiereAutorizacion =
        _esModalidadColectiva() && _esFueraHorarioEscolarSeleccionado();

    Widget etiqueta(String texto) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: context.letra(Letra.detalle),
          fontWeight: FontWeight.w800,
          color: p.textDark,
        ),
      ),
    );

    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      padding: const EdgeInsets.all(20),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    esEdicion ? 'Editar Tarea' : 'Planificar Nueva Tarea',
                    style: TextStyle(
                      fontSize: context.letra(Letra.normal),
                      fontWeight: FontWeight.w800,
                      color: p.textDark,
                    ),
                  ),
                  if (esEdicion)
                    TextButton.icon(
                      icon: const Icon(Icons.cancel_outlined, size: 22),
                      label: Text(
                        'Cancelar edición',
                        style: TextStyle(
                          fontSize: context.letra(Letra.detalle),
                        ),
                      ),
                      onPressed: _limpiarFormulario,
                    ),
                ],
              ),
              if (!esEdicion) ...[
                const SizedBox(height: 16),
                etiqueta('Tareas del centro (ya tienen sus pasos):'),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final t in TareaPredefinida.todas)
                      ActionChip(
                        avatar: Icon(Icons.auto_awesome, color: p.primary),
                        label: Text(
                          t.nombre,
                          style: TextStyle(
                            fontSize: context.letra(Letra.detalle),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onPressed: () => _usarPredefinida(t),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              etiqueta('Modalidad de Asignación:'),
              SegmentedButton<TipoAsignacion>(
                style: SegmentedButton.styleFrom(
                  // Oscurecido lo justo para que el texto blanco se lea (AA)
                  selectedBackgroundColor: AppTheme.colorLegible(p.primary, [
                    Colors.white,
                  ]),
                  selectedForegroundColor: Colors.white,
                ),
                segments: const [
                  ButtonSegment(
                    value: TipoAsignacion.individual,
                    label: Text('Individual'),
                    icon: Icon(Icons.person_outline),
                  ),
                  ButtonSegment(
                    value: TipoAsignacion.grupal,
                    label: Text('Grupal'),
                    icon: Icon(Icons.groups_outlined),
                  ),
                  ButtonSegment(
                    value: TipoAsignacion.clase,
                    label: Text('Clase'),
                    icon: Icon(Icons.class_outlined),
                  ),
                  ButtonSegment(
                    value: TipoAsignacion.recurrente,
                    label: Text('Recurrente'),
                    icon: Icon(Icons.repeat),
                  ),
                ],
                selected: {_tipoAsignacion},
                onSelectionChanged: (val) {
                  setState(() {
                    _tipoAsignacion = val.first;
                    _alumnoSeleccionadoId = null;
                    _claseSeleccionadaId = null;
                    _alumnosGrupalesIds.clear();
                  });
                },
              ),
              const SizedBox(height: 16),
              if (_esPasarLista)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Solo salen los alumnos que saben pasar lista (se eligen en '
                    '«Pasar lista» del panel).',
                    style: TextStyle(
                      fontSize: context.letra(Letra.detalle),
                      color: p.textSoft,
                    ),
                  ),
                ),
              _buildSelectorAlumnos(),
              const SizedBox(height: 16),
              if (_tipoAsignacion == TipoAsignacion.recurrente) ...[
                etiqueta('Frecuencia de repetición:'),
                DropdownButtonFormField<FrecuenciaRecurrencia>(
                  initialValue: _frecuencia,
                  style: TextStyle(
                    fontSize: context.letra(Letra.detalle),
                    color: p.textDark,
                  ),
                  decoration: _deco(p, '', compacto: true),
                  items: const [
                    DropdownMenuItem(
                      value: FrecuenciaRecurrencia.diario,
                      child: Text('Diario (Todos los días)'),
                    ),
                    DropdownMenuItem(
                      value: FrecuenciaRecurrencia.diasLectivos,
                      child: Text('Días lectivos (Lunes a Viernes)'),
                    ),
                    DropdownMenuItem(
                      value: FrecuenciaRecurrencia.semanal,
                      child: Text('Semanal (Mismo día cada semana)'),
                    ),
                    DropdownMenuItem(
                      value: FrecuenciaRecurrencia.diasConcretos,
                      child: Text('Días sueltos (Elegir qué días)'),
                    ),
                  ],
                  onChanged: (val) => setState(() => _frecuencia = val!),
                ),
                if (_frecuencia == FrecuenciaRecurrencia.diasConcretos) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (dia, letra) in const [
                        (DateTime.monday, 'Lunes'),
                        (DateTime.tuesday, 'Martes'),
                        (DateTime.wednesday, 'Miércoles'),
                        (DateTime.thursday, 'Jueves'),
                        (DateTime.friday, 'Viernes'),
                        (DateTime.saturday, 'Sábado'),
                        (DateTime.sunday, 'Domingo'),
                      ])
                        FilterChip(
                          label: Text(letra),
                          selected: _diasRepeticion.contains(dia),
                          onSelected: (si) => setState(
                            () => si
                                ? _diasRepeticion.add(dia)
                                : _diasRepeticion.remove(dia),
                          ),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
              ],
              TextFormField(
                controller: _nombreCtrl,
                style: TextStyle(fontSize: context.letra(Letra.detalle)),
                decoration: _deco(
                  p,
                  'Nombre de la tarea *',
                  hint: 'Ej. Lectura compartida, Taller de Plástica',
                ),
                validator: (val) => val == null || val.trim().isEmpty
                    ? 'Ingresa el nombre de la tarea'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descCtrl,
                maxLines: 2,
                style: TextStyle(fontSize: context.letra(Letra.detalle)),
                decoration: _deco(p, 'Descripción / Instrucciones'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _aulaCtrl,
                style: TextStyle(fontSize: context.letra(Letra.detalle)),
                decoration: _deco(
                  p,
                  'Aula / Espacio escolar',
                  hint: 'Ej. Aula TEA, Gimnasio, Aula 3',
                  icono: Icons.room_outlined,
                ),
              ),
              const SizedBox(height: 12),
              Material(
                type: MaterialType.transparency,
                child: SwitchListTile(
                  value: _cierreAutomatico,
                  onChanged: (v) => setState(() => _cierreAutomatico = v),
                  contentPadding: EdgeInsets.zero,
                  secondary: Icon(Icons.timer_outlined, color: p.primary),
                  title: Text(
                    'Cierre automático',
                    style: TextStyle(
                      fontSize: context.letra(Letra.detalle),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: const Text(
                    'Se da por terminada al acabar su hora, sin que el alumno la marque.',
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // ---- PLAN B PREVENTIVO (HU 25) ----
              etiqueta('Plan B, por si algo falla (Opcional):'),
              TextFormField(
                controller: _planBNombreCtrl,
                style: TextStyle(fontSize: context.letra(Letra.detalle)),
                decoration: _deco(
                  p,
                  'Actividad alternativa',
                  hint: 'Ej. Juegos en el gimnasio',
                  icono: Icons.alt_route_rounded,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _planBDescCtrl,
                maxLines: 2,
                style: TextStyle(fontSize: context.letra(Letra.detalle)),
                decoration: _deco(
                  p,
                  'Qué hará el alumno en su lugar',
                  hint: 'El dibujo se busca solo a partir del nombre',
                ),
              ),
              const SizedBox(height: 20),

              // ---- SECCIÓN MULTIMEDIA (HU 08.2) ----
              etiqueta('Recursos Multimedia (Opcional):'),
              TextFormField(
                controller: _enlaceWebCtrl,
                style: TextStyle(fontSize: context.letra(Letra.detalle)),
                decoration: _deco(
                  p,
                  'Enlace web (YouTube, Drive, recurso externo...)',
                  hint: 'https://...',
                  icono: Icons.link,
                ),
              ),
              const SizedBox(height: 10),
              if (widget.subiendoMultimedia)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    children: [
                      const LinearProgressIndicator(),
                      const SizedBox(height: 6),
                      Text(
                        'Subiendo archivo a Firebase...',
                        style: TextStyle(
                          fontSize: context.letra(Letra.detalle),
                          color: p.textSoft,
                        ),
                      ),
                    ],
                  ),
                )
              else
                Row(
                  children: [
                    // Botón Audio + Botón de quitar si ya existe
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: _estiloSecundario,
                              icon: Icon(
                                _audioUrl != null
                                    ? Icons.check_circle
                                    : Icons.audiotrack,
                                color: _audioUrl != null
                                    ? p.greenDark
                                    : p.primary,
                              ),
                              label: Text(
                                _audioUrl != null
                                    ? 'Audio listo'
                                    : 'Subir Audio',
                                overflow: TextOverflow.ellipsis,
                              ),
                              onPressed: () async {
                                if (widget.onSubirAudio != null) {
                                  final url = await widget.onSubirAudio!();
                                  if (!mounted) return;
                                  if (url != null) {
                                    setState(() => _audioUrl = url);
                                  }
                                }
                              },
                            ),
                          ),
                          if (_audioUrl != null)
                            IconButton(
                              icon: const Icon(
                                Icons.close,
                                color: Colors.redAccent,
                                size: 24,
                              ),
                              tooltip: 'Quitar audio',
                              onPressed: () => setState(() => _audioUrl = null),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Botón Vídeo + Botón de quitar si ya existe
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: _estiloSecundario,
                              icon: Icon(
                                _videoUrl != null
                                    ? Icons.check_circle
                                    : Icons.video_library,
                                color: _videoUrl != null
                                    ? p.greenDark
                                    : p.primary,
                              ),
                              label: Text(
                                _videoUrl != null
                                    ? 'Vídeo listo'
                                    : 'Subir Vídeo',
                                overflow: TextOverflow.ellipsis,
                              ),
                              onPressed: () async {
                                if (widget.onSubirVideo != null) {
                                  final url = await widget.onSubirVideo!();
                                  if (!mounted) return;
                                  if (url != null) {
                                    setState(() => _videoUrl = url);
                                  }
                                }
                              },
                            ),
                          ),
                          if (_videoUrl != null)
                            IconButton(
                              icon: const Icon(
                                Icons.close,
                                color: Colors.redAccent,
                                size: 24,
                              ),
                              tooltip: 'Quitar vídeo',
                              onPressed: () => setState(() => _videoUrl = null),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 20),

              // ---- LISTA DE VERIFICACIÓN / PASOS (HU 09) ----
              _buildSeccionPasos(),
              const SizedBox(height: 20),

              // ---- HORARIO ESCOLAR ----
              etiqueta('Horario Escolar:'),
              BotonesHora(
                inicio: _horaInicio,
                fin: _horaFinal,
                onElegir: (esInicio) => _seleccionarHora(esInicio: esInicio),
              ),
              const SizedBox(height: 16),
              if (hayConflicto)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: p.orangeSoft,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: p.orange, width: 2),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        color: p.orange,
                        size: 32,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Solapamiento detectado',
                              style: TextStyle(
                                fontSize: context.letra(Letra.detalle),
                                fontWeight: FontWeight.w800,
                                color: p.orange,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Existe conflicto con ${solapamientos.length} tarea(s) en este horario: "${solapamientos.first.nombre}". Modifica la hora o los alumnos asignados para evitar cruces.',
                              style: TextStyle(
                                fontSize: context.letra(Letra.detalle),
                                color: p.textDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: p.greenSoft,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.check_circle_outline,
                        color: p.greenDark,
                        size: 26,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Horario escolar libre de solapamientos.',
                          style: TextStyle(
                            color: p.greenDark,
                            fontSize: context.letra(Letra.detalle),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (requiereAutorizacion) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: p.cardTint,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: p.primary, width: 1.5),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        color: p.primary,
                        size: 28,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Autorización familiar requerida',
                              style: TextStyle(
                                fontSize: context.letra(Letra.detalle),
                                fontWeight: FontWeight.w800,
                                color: p.primary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Al ser una actividad grupal fuera del horario escolar (L-V 08:30-14:00), los alumnos quedarán pendientes y no se añadirán hasta que su familiar pulse "Autorizar" en su buzón de avisos.',
                              style: TextStyle(
                                fontSize: context.letra(Letra.detalle),
                                color: p.textDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 60,
                // Solo texto, sin icono
                child: ElevatedButton(
                  child: Text(
                    _guardando
                        ? 'Guardando...'
                        : (esEdicion ? 'Guardar Cambios' : 'Asignar Tarea'),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: hayConflicto || widget.subiendoMultimedia
                        ? Colors.grey
                        : p.primary,
                    foregroundColor: Colors.white,
                    textStyle: TextStyle(
                      fontSize: context.letra(Letra.normal),
                      fontWeight: FontWeight.w800,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  onPressed:
                      hayConflicto || _guardando || widget.subiendoMultimedia
                      ? null
                      : _ejecutarGuardado,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSeccionPasos() {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Lista de verificación / Paso a paso (Opcional):',
          style: TextStyle(
            fontSize: context.letra(Letra.detalle),
            fontWeight: FontWeight.w800,
            color: p.textDark,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _nuevoPasoCtrl,
                style: TextStyle(fontSize: context.letra(Letra.detalle)),
                decoration: _deco(
                  p,
                  'Añadir paso...',
                  hint: 'Ej. Sacar el cuaderno de la mochila',
                  compacto: true,
                ),
                onSubmitted: (_) => _agregarPaso(),
              ),
            ),
            const SizedBox(width: 10),
            OutlinedButton.icon(
              style: _estiloSecundario,
              icon: const Icon(Icons.add),
              label: const Text('Añadir'),
              onPressed: _agregarPaso,
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (_pasos.isEmpty)
          Text(
            'Sin pasos. Añade pasos y ordénalos para guiar al alumno.',
            style: TextStyle(
              fontSize: context.letra(Letra.detalle),
              color: p.textSoft,
            ),
          )
        else
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: _pasos.length,
            onReorderItem: _reordenarPasos,
            itemBuilder: (context, index) {
              final paso = _pasos[index];
              return Container(
                key: ValueKey(paso.id),
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: p.background,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 15,
                      backgroundColor: p.primary,
                      child: Text(
                        '${index + 1}',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: context.letra(Letra.detalle),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        paso.descripcion,
                        style: TextStyle(
                          fontSize: context.letra(Letra.detalle),
                          fontWeight: FontWeight.w600,
                          color: p.textDark,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.arrow_upward, size: 22),
                      tooltip: 'Subir paso',
                      onPressed: index == 0
                          ? null
                          : () => _moverPaso(index, -1),
                    ),
                    IconButton(
                      icon: const Icon(Icons.arrow_downward, size: 22),
                      tooltip: 'Bajar paso',
                      onPressed: index == _pasos.length - 1
                          ? null
                          : () => _moverPaso(index, 1),
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit_outlined, size: 22),
                      tooltip: 'Editar paso',
                      onPressed: () => _editarPaso(index),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.delete_outline,
                        size: 22,
                        color: Colors.redAccent,
                      ),
                      tooltip: 'Eliminar paso',
                      onPressed: () => _eliminarPaso(index),
                    ),
                    ReorderableDragStartListener(
                      index: index,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Icon(Icons.drag_handle, color: p.textSoft),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _buildSelectorAlumnos() {
    final p = context.palette;

    if (widget.alumnos.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: p.cardTint,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          'No hay alumnos cargados en la base de datos.',
          style: TextStyle(
            color: p.textSoft,
            fontSize: context.letra(Letra.detalle),
          ),
        ),
      );
    }

    if (_tipoAsignacion == TipoAsignacion.individual) {
      return DropdownButtonFormField<String>(
        initialValue: _alumnoSeleccionadoId,
        style: TextStyle(
          fontSize: context.letra(Letra.detalle),
          color: p.textDark,
        ),
        decoration: _deco(p, 'Selecciona al Alumno *'),
        items: _alumnosElegibles
            .map((a) => DropdownMenuItem(value: a.id, child: Text(a.nombre)))
            .toList(),
        onChanged: (val) => setState(() => _alumnoSeleccionadoId = val),
        validator: (val) => val == null ? 'Debes seleccionar un alumno' : null,
      );
    }

    if (_tipoAsignacion == TipoAsignacion.clase) {
      if (_clases.isEmpty) {
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: p.cardTint,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(
            'No hay clases cargadas en la base de datos.',
            style: TextStyle(
              color: p.textSoft,
              fontSize: context.letra(Letra.detalle),
            ),
          ),
        );
      }

      final alumnosEnClase = _claseSeleccionadaId == null
          ? <Usuario>[]
          : _alumnosElegibles
                .where((a) => a.claseId == _claseSeleccionadaId)
                .toList();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DropdownButtonFormField<String>(
            initialValue: _claseSeleccionadaId,
            style: TextStyle(
              fontSize: context.letra(Letra.detalle),
              color: p.textDark,
            ),
            decoration: _deco(p, 'Selecciona la Clase *'),
            items: _clases
                .map(
                  (c) => DropdownMenuItem(value: c.id, child: Text(c.nombre)),
                )
                .toList(),
            onChanged: (val) => setState(() => _claseSeleccionadaId = val),
            validator: (val) =>
                val == null ? 'Debes seleccionar una clase' : null,
          ),
          if (_claseSeleccionadaId != null) ...[
            const SizedBox(height: 8),
            Text(
              alumnosEnClase.isEmpty
                  ? 'Esta clase no tiene alumnos asignados.'
                  : 'Se asignará a ${alumnosEnClase.length} alumno(s): ${alumnosEnClase.map((a) => a.nombre).join(', ')}',
              style: TextStyle(
                fontSize: context.letra(Letra.detalle),
                color: p.textSoft,
              ),
            ),
          ],
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Seleccionar Alumnos del Grupo:',
          style: TextStyle(
            fontSize: context.letra(Letra.detalle),
            fontWeight: FontWeight.w800,
            color: p.textDark,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: _alumnosElegibles.map((a) {
            final seleccionado = _alumnosGrupalesIds.contains(a.id);
            return FilterChip(
              label: Text(a.nombre),
              labelStyle: TextStyle(
                fontSize: context.letra(Letra.detalle),
                fontWeight: FontWeight.w600,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              selectedColor: p.badge,
              selected: seleccionado,
              onSelected: (val) {
                setState(() {
                  if (val) {
                    _alumnosGrupalesIds.add(a.id);
                  } else {
                    _alumnosGrupalesIds.remove(a.id);
                  }
                });
              },
            );
          }).toList(),
        ),
      ],
    );
  }

  Future<void> _seleccionarFecha() async {
    final pick = await elegirFecha(
      context,
      inicial: _fechaSeleccionada,
      primera: DateTime.now().subtract(const Duration(days: 30)),
      ultima: DateTime.now().add(const Duration(days: 365)),
    );

    if (pick != null) {
      setState(() => _fechaSeleccionada = pick);

      if (widget.onFechaCambiada != null) {
        widget.onFechaCambiada!(pick);
      }
    }
  }

  Future<void> _seleccionarHora({required bool esInicio}) async {
    final pick = await elegirHora(
      context,
      inicial: esInicio ? _horaInicio : _horaFinal,
      esInicio: esInicio,
    );
    if (pick == null || !mounted) return;

    int minutos(TimeOfDay t) => t.hour * 60 + t.minute;
    TimeOfDay deMinutos(int m) {
      final c = m.clamp(0, 23 * 60 + 59);
      return TimeOfDay(hour: c ~/ 60, minute: c % 60);
    }

    if (esInicio) {
      // La hora de fin se mueve sola detrás, con la misma duración que había
      final duracion = math.max(30, minutos(_horaFinal) - minutos(_horaInicio));
      setState(() {
        _horaInicio = pick;
        _horaFinal = deMinutos(minutos(pick) + duracion);
      });
    } else if (minutos(pick) <= minutos(_horaInicio)) {
      // No se acepta una hora de fin anterior (o igual) a la de inicio
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'La tarea tiene que terminar después de las '
            '${textoHora(_horaInicio)}.',
          ),
        ),
      );
    } else {
      setState(() => _horaFinal = pick);
    }
  }

  /// Cierra la tarea para todos sus alumnos, o la reabre si ya estaba cerrada.
  /// HU 25: el Plan B del formulario, o null si se ha dejado vacío.
  PlanB? _planBFormulario() {
    final nombre = _planBNombreCtrl.text.trim();
    if (nombre.isEmpty) return null;
    final anterior = _tareaEnEdicion?.planB;
    return PlanB(
      id: anterior?.id.isNotEmpty == true
          ? anterior!.id
          : 'planb_${DateTime.now().millisecondsSinceEpoch}',
      nombre: nombre,
      descripcion: _planBDescCtrl.text.trim(),
      pictogramaConsulta: nombre,
      // Si no cambia el nombre, se conservan su dibujo, audio y pasos
      pictogramaId: anterior?.nombre == nombre ? anterior?.pictogramaId : null,
      audioUrl: anterior?.nombre == nombre ? anterior?.audioUrl : null,
      pasos: anterior?.nombre == nombre ? anterior!.pasos : const [],
    );
  }

  /// HU 25 y 28: Plan B de la tarea, si está activo y cómo lo han valorado.
  Widget _resumenPlanB(Tarea tarea) {
    final p = context.palette;
    final activadas = tarea.planesBPropuestos.length;
    final aceptadas = tarea.planesBPropuestos.values
        .where((x) => x.estaAceptado)
        .length;
    final media = tarea.mediaValoracionesPlanB;
    final numValoraciones = tarea.valoracionesPlanB.values.fold<int>(
      0,
      (n, porAlumno) => n + porAlumno.length,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _verValoracionesPlanB(tarea),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Wrap(
            spacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(Icons.alt_route_rounded, size: 20, color: p.orange),
              Text(
                'Plan B: ${tarea.planB!.tituloVisible}',
                style: TextStyle(
                  fontSize: context.letra(Letra.detalle),
                  fontWeight: FontWeight.w800,
                  color: p.orange,
                ),
              ),
              if (activadas > 0)
                Text(
                  '· Activo: $aceptadas de $activadas lo han aceptado',
                  style: TextStyle(
                    fontSize: context.letra(Letra.detalle),
                    color: p.textDark,
                  ),
                ),
              if (media != null)
                Text(
                  '· ★ ${media.toStringAsFixed(1).replaceAll('.', ',')} '
                  '($numValoraciones)',
                  style: TextStyle(
                    fontSize: context.letra(Letra.detalle),
                    fontWeight: FontWeight.w800,
                    color: p.textDark,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _botonPlanB(Tarea tarea) {
    final p = context.palette;
    final activo = tarea.planesBPropuestos.isNotEmpty;
    return IconButton(
      icon: Icon(
        activo ? Icons.undo_rounded : Icons.alt_route_rounded,
        color: p.orange,
        size: 28,
      ),
      tooltip: activo ? 'Desactivar Plan B' : 'Activar Plan B',
      onPressed: () async {
        bool? ok;
        if (activo) {
          final seguro = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Desactivar Plan B'),
              content: Text(
                'Los alumnos volverán a tener «${tarea.nombre}» en su agenda.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('Desactivar'),
                ),
              ],
            ),
          );
          if (seguro != true) return;
          ok = await widget.onDesactivarPlanB?.call(tarea);
        } else {
          final motivo = await pedirMotivoPlanB(context, tarea.planB!);
          if (motivo == null) return;
          ok = await widget.onActivarPlanB?.call(
            tarea,
            motivo.motivo,
            motivo.pictograma,
          );
        }
        if (!mounted || ok == null) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              !ok
                  ? 'No se ha podido guardar el cambio.'
                  : activo
                  ? 'Plan B desactivado.'
                  : 'Plan B enviado a los alumnos de la tarea.',
            ),
          ),
        );
      },
    );
  }

  /// HU 25: las fichas de valoración del Plan B (HU 28), por alumno.
  Future<void> _verValoracionesPlanB(Tarea tarea) {
    final p = context.palette;
    String nombreDe(String id) =>
        widget.alumnos.where((a) => a.id == id).firstOrNull?.nombre ?? id;
    final porAlumno = {
      for (final id in tarea.alumnoIds)
        if (tarea.valoracionesPlanBDe(id).isNotEmpty)
          id: tarea.valoracionesPlanBDe(id),
    };
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Plan B: ${tarea.planB!.tituloVisible}'),
        content: SizedBox(
          width: 600,
          child: porAlumno.isEmpty
              ? Text(
                  'Todavía no hay valoraciones de este Plan B. Las hacen el '
                  'tutor y la familia desde el seguimiento, después de usarlo.',
                  style: TextStyle(
                    fontSize: context.letra(Letra.detalle),
                    color: p.textSoft,
                  ),
                )
              : ListView(
                  shrinkWrap: true,
                  children: [
                    for (final e in porAlumno.entries) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 10, bottom: 4),
                        child: Text(
                          nombreDe(e.key),
                          style: TextStyle(
                            fontSize: context.letra(Letra.detalle),
                            fontWeight: FontWeight.w800,
                            color: p.primary,
                          ),
                        ),
                      ),
                      for (final v in e.value)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            v.esDeFamilia
                                ? Icons.family_restroom
                                : Icons.school_outlined,
                            color: p.primary,
                          ),
                          title: Text(
                            '${'★' * v.puntuacion}${'☆' * (5 - v.puntuacion)}'
                            '  ${v.etiqueta}',
                          ),
                          subtitle: Text(
                            [
                              v.autorNombre,
                              if (v.observaciones.isNotEmpty) v.observaciones,
                            ].join(' · '),
                          ),
                        ),
                    ],
                  ],
                ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  Widget _botonCerrar(Tarea tarea) {
    final p = context.palette;
    final cerrada =
        tarea.alumnoIds.isNotEmpty &&
        tarea.alumnoIds.every(tarea.estaCompletadaPor);

    return IconButton(
      icon: Icon(
        cerrada ? Icons.replay : Icons.task_alt,
        color: cerrada ? p.orange : p.greenDark,
        size: 28,
      ),
      tooltip: cerrada ? 'Reabrir tarea' : 'Cerrar tarea para todos',
      onPressed: () async {
        final accion = cerrada ? widget.onReabrirTarea : widget.onCerrarTarea;
        if (accion == null) return;
        final ok = await accion(tarea);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              !ok
                  ? 'No se ha podido guardar el cambio.'
                  : cerrada
                  ? 'Tarea reabierta.'
                  : 'Tarea cerrada para todos los alumnos.',
            ),
          ),
        );
      },
    );
  }

  Future<void> _confirmarEliminacion(Tarea tarea) async {
    final bool esFiltroEspecifico = _filtroAlumnoId != null;

    String nombreAlumno = '';
    if (esFiltroEspecifico) {
      final alumno = widget.alumnos.firstWhere(
        (a) => a.id == _filtroAlumnoId,
        orElse: () => Usuario(
          id: '',
          nombreUsuario: '',
          nombre: 'el alumno',
          rol: RolUsuario.alumno,
        ),
      );
      nombreAlumno = alumno.nombre;
    }

    final String tituloDialogo = esFiltroEspecifico
        ? 'Desasignar Tarea'
        : 'Eliminar Tarea';
    final String contenidoDialogo = esFiltroEspecifico
        ? '¿Seguro que deseas quitar la tarea "${tarea.nombre}" a $nombreAlumno?'
        : '¿Seguro que deseas eliminar la tarea "${tarea.nombre}" por completo para todos los alumnos?';

    final bool? del = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tituloDialogo),
        content: Text(contenidoDialogo),
        actions: [
          TextButton(
            child: const Text('Cancelar'),
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          TextButton(
            child: Text(
              esFiltroEspecifico ? 'Desasignar' : 'Eliminar',
              style: const TextStyle(color: Colors.red),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );

    if (del == true) {
      var ok = true;
      if (esFiltroEspecifico) {
        final nuevosAlumnoIds = tarea.alumnoIds
            .where((id) => id != _filtroAlumnoId)
            .toList();
        final nuevasAutorizaciones = Map<String, AutorizacionAlumno>.from(
          tarea.autorizaciones,
        )..remove(_filtroAlumnoId);

        if (nuevosAlumnoIds.isEmpty && nuevasAutorizaciones.isEmpty) {
          if (widget.onEliminarTarea != null) {
            final res = await widget.onEliminarTarea!(tarea.id);
            ok = res is bool ? res : true;
          }
        } else {
          if (widget.onActualizarTarea != null) {
            final tareaActualizada = tarea.copyWith(
              alumnoIds: nuevosAlumnoIds,
              autorizaciones: nuevasAutorizaciones,
            );
            final res = await widget.onActualizarTarea!(tareaActualizada);
            ok = res is bool ? res : true;
          }
        }
      } else {
        if (widget.onEliminarTarea != null) {
          final res = await widget.onEliminarTarea!(tarea.id);
          ok = res is bool ? res : true;
        }
      }

      if (mounted) {
        if (!ok) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'No se pudo eliminar la tarea. Inténtalo de nuevo.',
              ),
            ),
          );
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              esFiltroEspecifico
                  ? 'Tarea desasignada a $nombreAlumno correctamente.'
                  : 'Tarea eliminada correctamente.',
            ),
          ),
        );
        if (_tareaEnEdicion?.id == tarea.id) {
          _limpiarFormulario();
        }
      }
    }
  }

  Future<void> _ejecutarGuardado() async {
    if (!_formKey.currentState!.validate()) return;

    final List<String> alumnosAsignados = _obtenerAlumnosSeleccionados();

    if (alumnosAsignados.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selecciona al menos un alumno para la tarea.'),
        ),
      );
      return;
    }

    final inicio = _combinarFechaYHora(_fechaSeleccionada, _horaInicio);
    final fin = _combinarFechaYHora(_fechaSeleccionada, _horaFinal);

    if (_tipoAsignacion == TipoAsignacion.recurrente &&
        _frecuencia == FrecuenciaRecurrencia.diasConcretos &&
        _diasRepeticion.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Elige qué días se repite la tarea.')),
      );
      return;
    }

    if (!fin.isAfter(inicio)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'La hora final debe ser posterior a la hora de inicio.',
          ),
        ),
      );
      return;
    }

    final esEdicion = _tareaEnEdicion != null;
    final enlaceTexto = _enlaceWebCtrl.text.trim();
    final requiereAutorizacion =
        _esModalidadColectiva() && Tarea.esFueraHorarioEscolar(inicio, fin);

    final Map<String, AutorizacionAlumno> autorizacionesAGuardar;
    final List<String> alumnoIdsActivos;
    if (requiereAutorizacion) {
      final prevAuths = esEdicion
          ? _tareaEnEdicion!.autorizaciones
          : const <String, AutorizacionAlumno>{};
      autorizacionesAGuardar = {
        for (final id in alumnosAsignados)
          id:
              prevAuths[id] ??
              const AutorizacionAlumno(estado: EstadoAutorizacion.pendiente),
      };
      alumnoIdsActivos = autorizacionesAGuardar.entries
          .where((e) => e.value.estaPermitida)
          .map((e) => e.key)
          .toList();
    } else {
      autorizacionesAGuardar = const {};
      alumnoIdsActivos = alumnosAsignados;
    }

    final tareaAGuardar = Tarea(
      id: esEdicion ? _tareaEnEdicion!.id : '',
      nombre: _nombreCtrl.text.trim(),
      descripcion: _descCtrl.text.trim(),
      fecha: _fechaSeleccionada,
      horario: inicio.hour < 14 ? 'mañana' : 'tarde',
      horaInicio: inicio,
      horaFinal: fin,
      aulaId: _aulaCtrl.text.trim(),
      creadaPor: widget.profesorId,
      alumnoIds: alumnoIdsActivos,
      pasos: _renumerarPasos(_pasos),
      contingenciaIds: esEdicion ? _tareaEnEdicion!.contingenciaIds : const [],
      completadaPor: esEdicion ? _tareaEnEdicion!.completadaPor : const {},
      pictogramas: esEdicion ? _tareaEnEdicion!.pictogramas : const [],
      imagenAdjuntaUrl: esEdicion ? _tareaEnEdicion!.imagenAdjuntaUrl : null,
      audioUrl: _audioUrl,
      videoUrl: _videoUrl,
      enlaceWeb: enlaceTexto.isEmpty ? null : enlaceTexto,
      cierreAutomatico: _cierreAutomatico,
      planB: _planBFormulario(),
      requiereAutorizacion: requiereAutorizacion,
      autorizaciones: autorizacionesAGuardar,
    );

    setState(() => _guardando = true);
    try {
      var ok = true;
      if (esEdicion) {
        if (widget.onActualizarTarea != null) {
          final res = await widget.onActualizarTarea!(tareaAGuardar);
          ok = res is bool ? res : true;
        }
      } else {
        if (widget.onGuardarTarea != null) {
          final res = await widget.onGuardarTarea!(
            tareaAGuardar,
            _tipoAsignacion,
            _tipoAsignacion == TipoAsignacion.recurrente
                ? Recurrencia(_frecuencia, dias: {..._diasRepeticion})
                : null,
          );
          ok = res is bool ? res : true;
        }
      }

      if (mounted) {
        if (!ok) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No se pudo guardar la tarea. Inténtalo de nuevo.'),
            ),
          );
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              esEdicion
                  ? 'Tarea actualizada correctamente.'
                  : (requiereAutorizacion
                        ? 'Actividad creada. Se ha enviado solicitud de autorización a los familiares.'
                        : 'Tarea planificada correctamente.'),
            ),
          ),
        );
        _limpiarFormulario();
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }
}

class _EditarPasoDialog extends StatefulWidget {
  const _EditarPasoDialog({required this.descripcionInicial});

  final String descripcionInicial;

  @override
  State<_EditarPasoDialog> createState() => _EditarPasoDialogState();
}

class _EditarPasoDialogState extends State<_EditarPasoDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.descripcionInicial);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _guardar() {
    final texto = _ctrl.text.trim();
    if (texto.isEmpty) return;
    Navigator.of(context).pop(texto);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AlertDialog(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(
        'Editar paso',
        style: TextStyle(fontWeight: FontWeight.w800, color: p.textDark),
      ),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        style: TextStyle(fontSize: context.letra(Letra.detalle)),
        decoration: InputDecoration(
          labelText: 'Descripción del paso',
          filled: true,
          fillColor: p.background,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
        ),
        onSubmitted: (_) => _guardar(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            'Cancelar',
            style: TextStyle(fontSize: context.letra(Letra.detalle)),
          ),
        ),
        FilledButton(
          onPressed: _guardar,
          style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
          child: Text(
            'Guardar',
            style: TextStyle(fontSize: context.letra(Letra.detalle)),
          ),
        ),
      ],
    );
  }
}
