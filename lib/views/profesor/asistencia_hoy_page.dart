import 'dart:async';
import '../../core/tamanos.dart';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../data/asistencia_repository.dart';
import '../../data/usuario_repository.dart';
import '../../models/asistencia.dart';
import '../../models/tarea.dart';
import '../../models/tipo_comida.dart';
import '../../models/usuario.dart';
import '../../viewmodels/auth_view_model.dart';
import '../widgets/avatar_usuario.dart';

class AsistenciaHoyPage extends StatefulWidget {
  const AsistenciaHoyPage({super.key});

  @override
  State<AsistenciaHoyPage> createState() => _AsistenciaHoyPageState();
}

class _AsistenciaHoyPageState extends State<AsistenciaHoyPage> {
  static const _meses = [
    'enero',
    'febrero',
    'marzo',
    'abril',
    'mayo',
    'junio',
    'julio',
    'agosto',
    'septiembre',
    'octubre',
    'noviembre',
    'diciembre',
  ];

  final _repo = AsistenciaRepository();
  final _hoy = DateTime.now();

  List<Usuario> _alumnos = [];
  Map<String, RegistroAsistencia> _registros = {};
  StreamSubscription<Map<String, RegistroAsistencia>>? _sub;
  // Menú de siempre de cada alumno (se usa si hoy no se ha elegido otro)
  Map<String, TipoComida> _habituales = {};
  StreamSubscription<Map<String, TipoComida>>? _subHabituales;
  bool _cargando = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _subHabituales = _repo.streamMenusHabituales().listen((m) {
      if (mounted) setState(() => _habituales = m);
    }, onError: (_) {});
    _sub = _repo
        .streamDia(_hoy)
        .listen(
          (m) {
            if (mounted) setState(() => _registros = m);
          },
          onError: (_) {
            if (mounted)
              setState(() => _error = 'No se pudo cargar la asistencia.');
          },
        );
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
      final lista =
          (await UsuarioRepository().getAlumnos())
              .where((a) => a.estado == EstadoCuenta.activa)
              .toList()
            ..sort((a, b) => a.nombre.compareTo(b.nombre));
      if (!mounted) return;
      setState(() {
        _alumnos = lista;
        _cargando = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudo cargar la lista de alumnos.';
        _cargando = false;
      });
    }
  }

  Future<void> _marcar(
    Usuario a,
    EstadoAsistencia e, {
    TipoComida? tipoComida,
  }) async {
    final yo = context.read<AuthViewModel>().usuario;
    if (yo == null) return;
    try {
      await _repo.marcar(
        autor: yo,
        alumno: a,
        estado: e,
        dia: _hoy,
        tipoComida: tipoComida,
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo guardar el cambio.')),
      );
    }
  }

  EstadoAsistencia? _estado(Usuario a) => _registros[a.id]?.estado;

  /// Menú de hoy: el elegido hoy o, si no, el de siempre del alumno.
  TipoComida _menuDe(Usuario a) =>
      _registros[a.id]?.tipoComida ?? _habituales[a.id] ?? TipoComida.normal;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    final ausentes = _alumnos
        .where((a) => _estado(a) == EstadoAsistencia.ausente)
        .length;
    final presentes = _alumnos
        .where((a) => _estado(a) == EstadoAsistencia.presente)
        .length;
    final sinRegistro = _alumnos.length - ausentes - presentes;

    // Si hay alumnos con comedor asignado, solo cuentan esos
    final conComedor = _alumnos
        .where((a) => (a.comedorId ?? '').isNotEmpty)
        .toList();
    final comedor = conComedor.isEmpty ? _alumnos : conComedor;
    final comen = comedor
        .where((a) => _estado(a) != EstadoAsistencia.ausente)
        .toList();
    final raciones = comen.length;

    // Raciones de cada tipo de menú (sin elegir cuenta como normal)
    final porTipo = <TipoComida, int>{};
    for (final a in comen) {
      final t = _menuDe(a);
      porTipo[t] = (porTipo[t] ?? 0) + 1;
    }

    int orden(Usuario a) => switch (_estado(a)) {
      EstadoAsistencia.ausente => 0,
      null => 1,
      EstadoAsistencia.presente => 2,
    };
    final lista = [..._alumnos]
      ..sort((a, b) {
        final c = orden(a).compareTo(orden(b));
        return c != 0 ? c : a.nombre.compareTo(b.nombre);
      });

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        title: Text(
          'Asistencia · ${_hoy.day} de ${_meses[_hoy.month - 1]}',
          style: null,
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
                    child: Text(
                      _error!,
                      style: TextStyle(fontSize: context.letra(Letra.detalle)),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Row(
                        children: [
                          _dato(
                            '$presentes',
                            'Presentes',
                            p.greenDark,
                            p.greenSoft,
                          ),
                          const SizedBox(width: 10),
                          _dato(
                            '$ausentes',
                            'Ausentes',
                            p.orange,
                            p.orangeSoft,
                          ),
                          const SizedBox(width: 10),
                          _dato(
                            '$sinRegistro',
                            'Sin registrar',
                            p.primary,
                            p.badge,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: p.surface,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.restaurant_menu,
                                  color: p.primary,
                                  size: 32,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'Raciones previstas hoy: $raciones '
                                    '(de ${comedor.length})',
                                    style: TextStyle(
                                      fontSize: context.letra(Letra.normal),
                                      fontWeight: FontWeight.w800,
                                      color: p.textDark,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (porTipo.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final t in TipoComida.values)
                                    if (porTipo[t] != null)
                                      Chip(
                                        backgroundColor: p.badge,
                                        label: Text(
                                          '${t.etiqueta}: ${porTipo[t]}',
                                          style: TextStyle(
                                            fontSize: context.letra(
                                              Letra.detalle,
                                            ),
                                            fontWeight: FontWeight.w800,
                                            color: p.textDark,
                                          ),
                                        ),
                                      ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      for (final a in lista) ...[
                        _fila(a, p),
                        const SizedBox(height: 10),
                      ],
                      if (lista.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'Todavía no hay alumnos.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: context.letra(Letra.detalle),
                              color: p.textSoft,
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _dato(String valor, String etiqueta, Color color, Color fondo) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: fondo,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Text(
              valor,
              style: TextStyle(
                fontSize: context.letra(Letra.titulo),
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            Text(
              etiqueta,
              style: TextStyle(
                fontSize: context.letra(Letra.detalle),
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fila(Usuario a, AppPalette p) {
    final r = _registros[a.id];
    final e = r?.estado;
    final ausente = e == EstadoAsistencia.ausente;

    final estado = switch (e) {
      EstadoAsistencia.ausente => 'Ausente',
      EstadoAsistencia.presente => 'Presente',
      null => 'Sin registrar',
    };
    final icono = switch (e) {
      EstadoAsistencia.ausente => Icons.cancel,
      EstadoAsistencia.presente => Icons.check_circle,
      null => Icons.help_outline,
    };
    final color = switch (e) {
      EstadoAsistencia.ausente => p.orange,
      EstadoAsistencia.presente => p.greenDark,
      null => p.textSoft,
    };
    final quien = r == null || r.registradoPorNombre.isEmpty
        ? ''
        : ' · ${r.registradoPorNombre}'
              '${r.registradoEn == null ? '' : ' ${Tarea.hhmm(r.registradoEn!)}'}';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ausente ? p.orangeSoft : p.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          AvatarUsuario(nombre: a.nombre, fotoUrl: a.fotoUrl, size: 60),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  a.nombre,
                  style: TextStyle(
                    fontSize: context.letra(Letra.normal),
                    fontWeight: FontWeight.w800,
                    color: p.textDark,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Icon(icono, size: 20, color: color),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        '$estado$quien',
                        style: TextStyle(
                          fontSize: context.letra(Letra.detalle),
                          fontWeight: FontWeight.w700,
                          color: color,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          // Solo se ve el menú que ha marcado el alumno encargado; aquí no
          // se cambia
          Semantics(
            label: 'Menú: ${_menuDe(a).etiqueta}',
            excludeSemantics: true,
            child: Container(
              constraints: const BoxConstraints(minHeight: 54),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: ausente ? p.background : p.badge,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: ausente ? p.divider : p.primary),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.restaurant,
                    size: 20,
                    color: ausente ? p.textSoft : p.primary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    ausente ? 'No come' : _menuDe(a).etiqueta,
                    style: TextStyle(
                      fontSize: context.letra(Letra.detalle),
                      fontWeight: FontWeight.w800,
                      color: ausente ? p.textSoft : p.textDark,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          ausente
              ? OutlinedButton.icon(
                  onPressed: () => _marcar(a, EstadoAsistencia.presente),
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text('Marcar presente'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 54),
                    textStyle: TextStyle(
                      fontSize: context.letra(Letra.detalle),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                )
              : FilledButton.icon(
                  onPressed: () => _marcar(a, EstadoAsistencia.ausente),
                  icon: const Icon(Icons.person_off_outlined),
                  label: const Text('Marcar ausencia'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.red,
                    minimumSize: const Size(0, 54),
                    textStyle: TextStyle(
                      fontSize: context.letra(Letra.detalle),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
        ],
      ),
    );
  }
}
