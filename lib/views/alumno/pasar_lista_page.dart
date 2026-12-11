import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../data/asistencia_repository.dart';
import '../../models/asistencia.dart';
import '../../models/tarea.dart';
import '../../models/tipo_comida.dart';
import '../../models/usuario.dart';
import '../widgets/avatar_usuario.dart';
import '../widgets/selector_tipo_comida.dart';

/// El alumno encargado recorre las aulas y marca presentes y ausentes.
class PasarListaPage extends StatefulWidget {
  const PasarListaPage({super.key, required this.yo});

  final Usuario yo;

  @override
  State<PasarListaPage> createState() => _PasarListaPageState();
}

class _PasarListaPageState extends State<PasarListaPage> {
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
            style: TextStyle(fontSize: 20, color: p.textDark),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Revisar', style: TextStyle(fontSize: 18)),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
              child: const Text(
                'Sí, ausentes',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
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
          style: TextStyle(fontSize: 22, color: p.textDark),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
            child: const Text('Hecho', style: TextStyle(fontSize: 18)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        title: Text(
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
                    child: Text(_error!, style: const TextStyle(fontSize: 20)),
                  )
                : _grupos.isEmpty
                ? Center(
                    child: Text(
                      'Hoy no hay alumnos que registrar.',
                      style: TextStyle(fontSize: 22, color: p.textSoft),
                    ),
                  )
                : _contenido(p),
          ),
        ),
      ),
    );
  }

  Widget _contenido(AppPalette p) {
    final g = _grupos[_actual];
    final marcados = g.alumnos.where((a) => _estado(a) != null).length;
    final esUltima = _actual == _grupos.length - 1;
    final inicio = g.inicio;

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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Aula ${_actual + 1} de ${_grupos.length}',
                  style: const TextStyle(fontSize: 16, color: Colors.white70),
                ),
                const SizedBox(height: 4),
                Text(
                  inicio == null
                      ? 'Alumnos sin aula hoy'
                      : (_actual == 0 ? 'Ve primero a:' : 'Ahora ve a:'),
                  style: const TextStyle(fontSize: 22, color: Colors.white),
                ),
                if (inicio != null) ...[
                  Text(
                    g.aula,
                    style: const TextStyle(
                      fontSize: 38,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    'Primera actividad: ${Tarea.hhmm(inicio)}',
                    style: const TextStyle(fontSize: 16, color: Colors.white70),
                  ),
                ],
              ],
            ),
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: g.alumnos.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, i) => _fila(g.alumnos[i], g.aula, p),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          color: p.surface,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '$marcados de ${g.alumnos.length} marcados',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: p.textDark,
                  ),
                ),
              ),
              if (_actual > 0) ...[
                OutlinedButton.icon(
                  onPressed: () => setState(() => _actual--),
                  icon: const Icon(Icons.chevron_left),
                  label: const Text('Anterior'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 60),
                    textStyle: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              FilledButton.icon(
                onPressed: _siguiente,
                icon: Icon(esUltima ? Icons.check : Icons.chevron_right),
                label: Text(esUltima ? 'Terminar' : 'Siguiente aula'),
                style: FilledButton.styleFrom(
                  backgroundColor: p.primary,
                  minimumSize: const Size(0, 60),
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  textStyle: const TextStyle(
                    fontSize: 20,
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

  Widget _fila(Usuario a, String aula, AppPalette p) {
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
          AvatarUsuario(nombre: a.nombre, fotoUrl: a.fotoUrl, size: 64),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              a.nombre,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: p.textDark,
              ),
            ),
          ),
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
            activo: e == EstadoAsistencia.presente,
            icono: Icons.check_circle,
            texto: 'Presente',
            color: p.greenDark,
            onTap: () => _marcar(a, EstadoAsistencia.presente, aula),
          ),
          const SizedBox(width: 10),
          _boton(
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
    required bool activo,
    required IconData icono,
    required String texto,
    required Color color,
    required VoidCallback onTap,
  }) {
    final forma = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    );
    const letra = TextStyle(fontSize: 18, fontWeight: FontWeight.w800);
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
