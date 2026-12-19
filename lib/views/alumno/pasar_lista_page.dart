import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../data/asistencia_repository.dart';
import '../../data/audio_service.dart';
import '../../models/asistencia.dart';
import '../../models/tarea.dart';
import '../../models/tipo_comida.dart';
import '../../models/usuario.dart';
import '../widgets/avatar_usuario.dart';
import '../widgets/lista_paginada.dart';
import '../widgets/pictograma_imagen.dart';
import '../widgets/selector_tipo_comida.dart';

/// El alumno encargado recorre las aulas y marca presentes y ausentes.
class PasarListaPage extends StatefulWidget {
  const PasarListaPage({super.key, required this.yo, this.audioService});

  final Usuario yo;
  final AudioService? audioService;

  @override
  State<PasarListaPage> createState() => _PasarListaPageState();
}

class _PasarListaPageState extends State<PasarListaPage> {
  static const double _huecoEntreFilas = 10;

  final _repo = AsistenciaRepository();
  final _hoy = DateTime.now();

  List<GrupoAula> _grupos = [];
  Map<String, RegistroAsistencia> _registros = {};
  StreamSubscription<Map<String, RegistroAsistencia>>? _sub;
  // Menú de siempre de cada alumno (se usa si hoy no se ha elegido otro)
  Map<String, TipoComida> _habituales = {};
  StreamSubscription<Map<String, TipoComida>>? _subHabituales;
  int _actual = 0;
  bool _cargando = true;
  String? _error;
  AudioService? _audioOwned;

  AudioService get _audio =>
      widget.audioService ?? (_audioOwned ??= AudioService());

  @override
  void initState() {
    super.initState();
    _subHabituales = _repo.streamMenusHabituales().listen((m) {
      if (mounted) setState(() => _habituales = m);
    }, onError: (_) {});
    _sub = _repo.streamDia(_hoy).listen((m) {
      if (mounted) setState(() => _registros = m);
    }, onError: (_) {});
    _cargar();
  }

  @override
  void dispose() {
    _audioOwned?.detenerTodo();
    _sub?.cancel();
    _subHabituales?.cancel();
    super.dispose();
  }

  Future<void> _cargar() async {
    try {
      final g = await _repo.gruposDelDia(_hoy);
      if (!mounted) return;
      setState(() {
        _grupos = g;
        _cargando = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudo cargar la lista de hoy.';
        _cargando = false;
      });
    }
  }

  EstadoAsistencia? _estado(Usuario a) => _registros[a.id]?.estado;

  /// Menú de hoy: el elegido hoy o, si no, el de siempre del alumno.
  TipoComida _menuDe(Usuario a) =>
      _registros[a.id]?.tipoComida ?? _habituales[a.id] ?? TipoComida.normal;

  Future<void> _marcar(
    Usuario a,
    EstadoAsistencia e,
    String aula, {
    TipoComida? tipoComida,
  }) async {
    try {
      await _repo.marcar(
        autor: widget.yo,
        alumno: a,
        estado: e,
        aula: aula,
        dia: _hoy,
        tipoComida: tipoComida,
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo guardar. Inténtalo otra vez.'),
        ),
      );
    }
  }

  Future<void> _siguiente() async {
    if (_actual < _grupos.length - 1) {
      setState(() => _actual++);
      return;
    }

    final sin = <(Usuario, String)>[
      for (final g in _grupos)
        for (final a in g.alumnos)
          if (_estado(a) == null) (a, g.aula),
    ];

    if (sin.isNotEmpty) {
      final p = context.palette;
      final marcar = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: p.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            sin.length == 1
                ? 'Queda 1 alumno sin marcar'
                : 'Quedan ${sin.length} alumnos sin marcar',
            style: TextStyle(fontWeight: FontWeight.w800, color: p.textDark),
          ),
          content: Text(
            '¿Los marcas como ausentes?',
            style: TextStyle(
              fontSize: context.letra(Letra.normal),
              color: p.textDark,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(
                'Revisar',
                style: TextStyle(fontSize: context.letra(Letra.detalle)),
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
              child: Text(
                'Sí, ausentes',
                style: TextStyle(
                  fontSize: context.letra(Letra.detalle),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      );
      if (marcar != true || !mounted) return;
      await Future.wait([
        for (final (a, aula) in sin)
          _repo
              .marcar(
                autor: widget.yo,
                alumno: a,
                estado: EstadoAsistencia.ausente,
                aula: aula,
                dia: _hoy,
              )
              .catchError((_) {}),
      ]);
    }
    if (!mounted) return;
    await _resumen();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _resumen() {
    final p = context.palette;
    final todos = [for (final g in _grupos) ...g.alumnos];
    final aus = todos
        .where((a) => _estado(a) == EstadoAsistencia.ausente)
        .length;
    final pres = todos
        .where((a) => _estado(a) == EstadoAsistencia.presente)
        .length;
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          '¡Lista enviada!',
          style: TextStyle(fontWeight: FontWeight.w800, color: p.textDark),
        ),
        content: Text(
          'Presentes: $pres\nAusentes: $aus\n\n'
          'El profesorado y la administración ya lo ven.',
          style: TextStyle(
            fontSize: context.letra(Letra.normal),
            color: p.textDark,
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
            child: Text(
              'Hecho',
              style: TextStyle(fontSize: context.letra(Letra.detalle)),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final soloPicto = context.soloPictogramas;

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        title: soloPicto
            ? Semantics(
                label: 'Pasar lista',
                child: Icon(
                  Icons.fact_check_outlined,
                  color: p.primary,
                  size: 32,
                ),
              )
            : Text(
                'Pasar lista',
                style: TextStyle(color: p.primary, fontWeight: FontWeight.w800),
              ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: _cargando
                ? Center(child: CircularProgressIndicator(color: p.primary))
                : _error != null
                ? Center(
                    child: soloPicto
                        ? Semantics(
                            label: _error!,
                            child: Icon(
                              Icons.error_outline_rounded,
                              size: 64,
                              color: p.orange,
                            ),
                          )
                        : Text(
                            _error!,
                            style: TextStyle(
                              fontSize: context.letra(Letra.normal),
                            ),
                          ),
                  )
                : _grupos.isEmpty
                ? Center(
                    child: soloPicto
                        ? Semantics(
                            label: 'Hoy no hay alumnos que registrar.',
                            child: Icon(
                              Icons.people_outline_rounded,
                              size: 72,
                              color: p.textSoft,
                            ),
                          )
                        : Text(
                            'Hoy no hay alumnos que registrar.',
                            style: TextStyle(
                              fontSize: context.letra(Letra.normal),
                              color: p.textSoft,
                            ),
                          ),
                  )
                : _contenido(p, soloPicto),
          ),
        ),
      ),
    );
  }

  Widget _contenido(AppPalette p, bool soloPicto) {
    final g = _grupos[_actual];
    final marcados = g.alumnos.where((a) => _estado(a) != null).length;
    final esUltima = _actual == _grupos.length - 1;
    final inicio = g.inicio;
    // Alto de una fila: 12 de margen arriba y abajo + lo más alto de la fila
    // (avatar de 64 o botones de 60 que crecen con el tamaño de botones)
    // + el hueco con la siguiente.
    final altoFila = 24 + math.max(64.0, context.medida(60)) + _huecoEntreFilas;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: p.primary,
              borderRadius: BorderRadius.circular(24),
            ),
            child: soloPicto
                ? Row(
                    children: [
                      const PictogramaImagen(
                        consulta: 'colegio',
                        size: 56,
                        iconoReserva: Icons.meeting_room_outlined,
                        decorativa: true,
                      ),
                      const SizedBox(width: 14),
                      Text(
                        '${_actual + 1}/${_grupos.length}',
                        style: TextStyle(
                          fontSize: context.letra(Letra.destacado),
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                      const Spacer(),
                      Semantics(
                        container: true,
                        button: true,
                        onTap: () => _audio.leerTexto('Ve a ${g.aula}'),
                        label: 'Escuchar aula: ${g.aula}',
                        excludeSemantics: true,
                        child: Material(
                          color: p.green,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => _audio.leerTexto('Ve a ${g.aula}'),
                            child: const SizedBox(
                              width: 54,
                              height: 54,
                              child: Icon(
                                Icons.volume_up_rounded,
                                color: Colors.white,
                                size: 30,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Aula ${_actual + 1} de ${_grupos.length}',
                        style: TextStyle(
                          fontSize: context.letra(Letra.detalle),
                          color: Colors.white70,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        inicio == null
                            ? 'Alumnos sin aula hoy'
                            : (_actual == 0 ? 'Ve primero a:' : 'Ahora ve a:'),
                        style: TextStyle(
                          fontSize: context.letra(Letra.normal),
                          color: Colors.white,
                        ),
                      ),
                      if (inicio != null) ...[
                        Text(
                          g.aula,
                          style: TextStyle(
                            fontSize: context.letra(Letra.titulo),
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          'Primera actividad: ${Tarea.hhmm(inicio)}',
                          style: TextStyle(
                            fontSize: context.letra(Letra.detalle),
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ),
        Expanded(
          // Sin scroll: si los alumnos del aula no caben, se pasa de página
          // con las flechas. La clave reinicia a la primera página al
          // cambiar de aula.
          child: ListaPaginada(
            key: ValueKey(_actual),
            etiquetaAnterior: 'Alumnos anteriores',
            etiquetaSiguiente: 'Alumnos siguientes',
            elementos: [
              for (final a in g.alumnos)
                ElementoPagina(
                  alto: altoFila,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: _huecoEntreFilas),
                    child: _fila(a, g.aula, p, soloPicto),
                  ),
                ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          color: p.surface,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  soloPicto
                      ? '$marcados/${g.alumnos.length}'
                      : '$marcados de ${g.alumnos.length} marcados',
                  style: TextStyle(
                    fontSize: soloPicto ? 26 : 20,
                    fontWeight: FontWeight.w800,
                    color: p.textDark,
                  ),
                ),
              ),
              if (_actual > 0) ...[
                if (soloPicto)
                  Semantics(
                    container: true,
                    button: true,
                    onTap: () => setState(() => _actual--),
                    label: 'Anterior',
                    excludeSemantics: true,
                    child: OutlinedButton(
                      onPressed: () => setState(() => _actual--),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(64, 60),
                      ),
                      child: const Icon(Icons.chevron_left, size: 34),
                    ),
                  )
                else
                  OutlinedButton.icon(
                    onPressed: () => setState(() => _actual--),
                    icon: const Icon(Icons.chevron_left),
                    label: const Text('Anterior'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 60),
                      textStyle: TextStyle(
                        fontSize: context.letra(Letra.detalle),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                const SizedBox(width: 10),
              ],
              if (soloPicto)
                Semantics(
                  container: true,
                  button: true,
                  onTap: _siguiente,
                  label: esUltima ? 'Terminar' : 'Siguiente aula',
                  excludeSemantics: true,
                  child: FilledButton(
                    onPressed: _siguiente,
                    style: FilledButton.styleFrom(
                      backgroundColor: p.primary,
                      minimumSize: const Size(76, 60),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    child: Icon(
                      esUltima ? Icons.check : Icons.chevron_right,
                      size: 34,
                    ),
                  ),
                )
              else
                FilledButton.icon(
                  onPressed: _siguiente,
                  icon: Icon(esUltima ? Icons.check : Icons.chevron_right),
                  label: Text(esUltima ? 'Terminar' : 'Siguiente aula'),
                  style: FilledButton.styleFrom(
                    backgroundColor: p.primary,
                    minimumSize: const Size(0, 60),
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    textStyle: TextStyle(
                      fontSize: context.letra(Letra.normal),
                      fontWeight: FontWeight.w800,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _fila(Usuario a, String aula, AppPalette p, bool soloPicto) {
    final e = _estado(a);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: e == EstadoAsistencia.presente
            ? p.greenSoft
            : e == EstadoAsistencia.ausente
            ? p.orangeSoft
            : p.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          if (soloPicto) ...[
            Semantics(
              container: true,
              button: true,
              onTap: () => _audio.leerTexto(a.nombre),
              label: 'Escuchar ${a.nombre}',
              excludeSemantics: true,
              child: InkWell(
                borderRadius: BorderRadius.circular(36),
                onTap: () => _audio.leerTexto(a.nombre),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AvatarUsuario(
                      nombre: a.nombre,
                      fotoUrl: a.fotoUrl,
                      size: 64,
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: p.green,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.volume_up_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Spacer(),
          ] else ...[
            AvatarUsuario(nombre: a.nombre, fotoUrl: a.fotoUrl, size: 64),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                a.nombre,
                style: TextStyle(
                  fontSize: context.letra(Letra.normal),
                  fontWeight: FontWeight.w800,
                  color: p.textDark,
                ),
              ),
            ),
          ],
          const SizedBox(width: 10),
          // Elegir el menú es decir que está y come en el comedor
          SelectorTipoComida(
            valor: _menuDe(a),
            activo: e != EstadoAsistencia.ausente,
            onCambiar: (t) =>
                _marcar(a, EstadoAsistencia.presente, aula, tipoComida: t),
          ),
          const SizedBox(width: 10),
          _boton(
            soloPicto: soloPicto,
            activo: e == EstadoAsistencia.presente,
            icono: Icons.check_circle,
            texto: 'Presente',
            color: p.greenDark,
            onTap: () => _marcar(a, EstadoAsistencia.presente, aula),
          ),
          const SizedBox(width: 10),
          _boton(
            soloPicto: soloPicto,
            activo: e == EstadoAsistencia.ausente,
            icono: Icons.cancel,
            texto: 'Ausente',
            color: Colors.red,
            onTap: () => _marcar(a, EstadoAsistencia.ausente, aula),
          ),
        ],
      ),
    );
  }

  Widget _boton({
    required bool soloPicto,
    required bool activo,
    required IconData icono,
    required String texto,
    required Color color,
    required VoidCallback onTap,
  }) {
    final forma = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    );
    if (soloPicto) {
      return Semantics(
        container: true,
        button: true,
        selected: activo,
        onTap: onTap,
        label: texto,
        excludeSemantics: true,
        child: activo
            ? FilledButton(
                onPressed: onTap,
                style: FilledButton.styleFrom(
                  backgroundColor: color,
                  minimumSize: const Size(64, 60),
                  shape: forma,
                ),
                child: Icon(icono, size: 32),
              )
            : OutlinedButton(
                onPressed: onTap,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(64, 60),
                  shape: forma,
                ),
                child: Icon(icono, size: 32, color: color),
              ),
      );
    }
    final letra = TextStyle(
      fontSize: context.letra(Letra.detalle),
      fontWeight: FontWeight.w800,
    );
    return activo
        ? FilledButton.icon(
            onPressed: onTap,
            icon: Icon(icono, size: 28),
            label: Text(texto),
            style: FilledButton.styleFrom(
              backgroundColor: color,
              minimumSize: const Size(0, 60),
              textStyle: letra,
              shape: forma,
            ),
          )
        : OutlinedButton.icon(
            onPressed: onTap,
            icon: Icon(icono, size: 28, color: color),
            label: Text(texto),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 60),
              textStyle: letra,
              shape: forma,
            ),
          );
  }
}
