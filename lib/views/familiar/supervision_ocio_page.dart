import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/tamanos.dart';

import '../../core/app_theme.dart';
import '../../data/tarea_repository.dart';
import '../../data/usuario_repository.dart';
import '../../models/tarea.dart';
import '../../models/usuario.dart';
import '../../models/valoracion.dart';
import '../../viewmodels/auth_view_model.dart';
import '../widgets/avatar_usuario.dart';
import '../widgets/pictograma_imagen.dart';

/// HU 43 - Supervisión familiar del ocio (vista de solo lectura).
/// Permite consultar la red de amigos aprobados del alumno, los planes de ocio
/// en los que participa y sus valoraciones emocionales sin alterar su agenda.
class SupervisionOcioPage extends StatefulWidget {
  const SupervisionOcioPage({super.key});

  @override
  State<SupervisionOcioPage> createState() => _SupervisionOcioPageState();
}

class _SupervisionOcioPageState extends State<SupervisionOcioPage> {
  final _usuarioRepo = UsuarioRepository();
  final _tareaRepo = TareaRepository();

  List<Usuario> _todosAlumnos = [];
  List<Usuario> _alumnosAsignados = [];
  String? _alumnoSeleccionadoId;
  bool _cargando = true;
  bool _soloOcio = true;

  late final DateTime _fechaDesde = DateTime.now().subtract(
    const Duration(days: 30),
  );

  @override
  void initState() {
    super.initState();
    _cargarDatos();
  }

  Future<void> _cargarDatos() async {
    final familiar = context.read<AuthViewModel>().usuario!;
    if (familiar.alumnoIds.isEmpty) {
      if (mounted) {
        setState(() {
          _todosAlumnos = [];
          _alumnosAsignados = [];
          _cargando = false;
        });
      }
      return;
    }

    final todos = await _usuarioRepo.getAlumnos();
    final asignados = todos
        .where((a) => familiar.alumnoIds.contains(a.id))
        .toList();

    if (!mounted) return;
    setState(() {
      _todosAlumnos = todos;
      _alumnosAsignados = asignados;
      if (asignados.isNotEmpty) {
        _alumnoSeleccionadoId = asignados.first.id;
      }
      _cargando = false;
    });
  }

  Usuario? get _alumnoActual {
    if (_alumnoSeleccionadoId == null) return null;
    return _alumnosAsignados
        .where((a) => a.id == _alumnoSeleccionadoId)
        .firstOrNull;
  }

  List<Usuario> get _amigosAprobados {
    final alumno = _alumnoActual;
    if (alumno == null || alumno.amigosIds.isEmpty) return const [];
    return _todosAlumnos
        .where(
          (u) =>
              alumno.amigosIds.contains(u.id) &&
              u.estado == EstadoCuenta.activa,
        )
        .toList()
      ..sort((a, b) => a.nombre.compareTo(b.nombre));
  }

  bool _esPlanDeOcio(Tarea t, String alumnoId) => t.esDeOcioPara(alumnoId);

  String _formatearFecha(DateTime f) {
    final dia = f.day.toString().padLeft(2, '0');
    final mes = f.month.toString().padLeft(2, '0');
    return '$dia/$mes/${f.year}';
  }

  ({IconData icono, Color fondo, Color color, String emoji}) _estiloEmocion(
    String emocionId,
    AppPalette p,
  ) {
    switch (emocionId.toLowerCase()) {
      case 'contento':
        return (
          icono: Icons.sentiment_very_satisfied,
          fondo: p.greenSoft,
          color: p.greenDark,
          emoji: '😄',
        );
      case 'tranquilo':
        return (
          icono: Icons.sentiment_satisfied_alt,
          fondo: p.cardTint,
          color: p.primary,
          emoji: '😌',
        );
      case 'cansado':
        return (
          icono: Icons.bedtime_outlined,
          fondo: p.badge,
          color: p.primary,
          emoji: '😴',
        );
      case 'preocupado':
        return (
          icono: Icons.sentiment_dissatisfied,
          fondo: p.orangeSoft,
          color: p.orange,
          emoji: '😟',
        );
      case 'enfadado':
        return (
          icono: Icons.sentiment_very_dissatisfied,
          fondo: Colors.red.shade50,
          color: Colors.red.shade700,
          emoji: '😠',
        );
      default:
        return (
          icono: Icons.mood,
          fondo: p.cardTint,
          color: p.primary,
          emoji: '🙂',
        );
    }
  }

  // ------------------------------------------------------------------ UI

  Widget _bannerSoloLectura(AppPalette p) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: p.cardTint,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(Icons.visibility_outlined, color: p.primary, size: 26),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Vista de solo lectura: puedes consultar la red de amigos aprobados '
              'y sus experiencias de ocio sin alterar la agenda del alumno.',
              style: TextStyle(
                fontSize: context.letra(Letra.detalle),
                fontWeight: FontWeight.w700,
                color: p.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _selectorAlumno(AppPalette p) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Icon(Icons.child_care, color: p.primary, size: 30),
          const SizedBox(width: 10),
          Text(
            'Alumno:',
            style: TextStyle(
              fontSize: context.letra(Letra.detalle),
              fontWeight: FontWeight.w800,
              color: p.textDark,
            ),
          ),
          const SizedBox(width: 10),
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
    );
  }

  Widget _seccionRedAmigos(AppPalette p) {
    final amigos = _amigosAprobados;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: p.greenSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.group_outlined, color: p.greenDark, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Red de amigos aprobados',
                      style: TextStyle(
                        fontSize: context.letra(Letra.normal),
                        fontWeight: FontWeight.w800,
                        color: p.textDark,
                      ),
                    ),
                    Text(
                      'Compañeros autorizados en su círculo de confianza',
                      style: TextStyle(
                        fontSize: context.letra(Letra.detalle),
                        color: p.textSoft,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: p.greenSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${amigos.length}',
                  style: TextStyle(
                    fontSize: context.letra(Letra.detalle),
                    fontWeight: FontWeight.w800,
                    color: p.greenDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (amigos.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: p.background,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.person_search_outlined,
                    color: p.textSoft,
                    size: 28,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Este alumno aún no tiene amigos aprobados en su lista.',
                      style: TextStyle(
                        fontSize: context.letra(Letra.detalle),
                        color: p.textSoft,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: amigos
                  .map(
                    (amigo) => Container(
                      width: 260,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: p.background,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: p.divider),
                      ),
                      child: Row(
                        children: [
                          AvatarUsuario(
                            nombre: amigo.nombre,
                            fotoUrl: amigo.fotoUrl,
                            size: 48,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  amigo.nombre,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: context.letra(Letra.detalle),
                                    fontWeight: FontWeight.w800,
                                    color: p.textDark,
                                  ),
                                ),
                                if (amigo.nombreUsuario.isNotEmpty)
                                  Text(
                                    '@${amigo.nombreUsuario}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: context.letra(Letra.detalle),
                                      color: p.textSoft,
                                    ),
                                  ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Icon(
                                      Icons.verified_outlined,
                                      size: 15,
                                      color: p.greenDark,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Amigo aprobado',
                                      style: TextStyle(
                                        fontSize: context.letra(Letra.detalle),
                                        fontWeight: FontWeight.w700,
                                        color: p.greenDark,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
        ],
      ),
    );
  }

  Widget _bloqueValoracionEmocional(ValoracionTarea? val, AppPalette p) {
    if (val == null || val.emocionId.isEmpty) {
      return Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: p.background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(Icons.sentiment_neutral, size: 20, color: p.textSoft),
            const SizedBox(width: 8),
            Text(
              'Sin valoración emocional registrada',
              style: TextStyle(
                fontSize: context.letra(Letra.detalle),
                fontStyle: FontStyle.italic,
                color: p.textSoft,
              ),
            ),
          ],
        ),
      );
    }

    final estilo = _estiloEmocion(val.emocionId, p);
    final alerta = val.requiereAtencion;

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: estilo.fondo,
        borderRadius: BorderRadius.circular(14),
        border: alerta ? Border.all(color: estilo.color, width: 1.5) : null,
      ),
      child: Row(
        children: [
          Text(
            estilo.emoji,
            style: TextStyle(fontSize: context.letra(Letra.normal)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Se sintió: ${val.emocionEtiqueta}',
                  style: TextStyle(
                    fontSize: context.letra(Letra.detalle),
                    fontWeight: FontWeight.w800,
                    color: estilo.color,
                  ),
                ),
                if (alerta)
                  Text(
                    'Conviene conversar con calma sobre cómo fue esta actividad.',
                    style: TextStyle(
                      fontSize: context.letra(Letra.detalle),
                      fontWeight: FontWeight.w600,
                      color: p.textDark,
                    ),
                  ),
              ],
            ),
          ),
          if (val.estrellas > 0)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(
                5,
                (i) => Icon(
                  i < val.estrellas ? Icons.star : Icons.star_border,
                  size: 18,
                  color: i < val.estrellas ? Colors.amber.shade700 : p.textSoft,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _tarjetaActividadOcio(Tarea tarea, String alumnoId, AppPalette p) {
    final t = tarea.paraAlumno(alumnoId);
    final val = t.valoraciones[alumnoId];
    final completada = t.estaCompletadaPor(alumnoId);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PictogramaImagen(
                id: t.pictogramaId,
                consulta: t.nombre,
                size: 56,
                iconoReserva: Icons.celebration_outlined,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: p.primary,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${_formatearFecha(t.fecha)} · ${Tarea.hhmm(t.horaInicio)} - ${Tarea.hhmm(t.horaFinal)}',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: context.letra(Letra.detalle),
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: completada ? p.greenSoft : p.orangeSoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            completada
                                ? 'Participó / Completada'
                                : 'Programada',
                            style: TextStyle(
                              fontSize: context.letra(Letra.detalle),
                              fontWeight: FontWeight.w800,
                              color: completada ? p.greenDark : p.orange,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      t.nombre,
                      style: TextStyle(
                        fontSize: context.letra(Letra.detalle),
                        fontWeight: FontWeight.w800,
                        color: p.textDark,
                      ),
                    ),
                    if (t.descripcion.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          t.descripcion,
                          style: TextStyle(
                            fontSize: context.letra(Letra.detalle),
                            color: p.textSoft,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          _bloqueValoracionEmocional(val, p),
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

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(title: Text('Supervisión de Ocio', style: null)),
      body: SafeArea(
        child: _cargando
            ? Center(child: CircularProgressIndicator(color: p.primary))
            : _alumnosAsignados.isEmpty
            ? _sinAlumnos(p)
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 860),
                  child: StreamBuilder<List<Tarea>>(
                    stream: _tareaRepo.streamTareasAlumnoDesde(
                      _alumnoSeleccionadoId!,
                      _fechaDesde,
                    ),
                    builder: (context, snapshot) {
                      final alumnoId = _alumnoSeleccionadoId!;
                      final todas =
                          (snapshot.data ?? [])
                              .where((t) => t.puedeParticipar(alumnoId))
                              .toList()
                            ..sort(
                              (a, b) => b.horaInicio.compareTo(a.horaInicio),
                            );

                      final actividades = _soloOcio
                          ? todas
                                .where((t) => _esPlanDeOcio(t, alumnoId))
                                .toList()
                          : todas;

                      return ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          _bannerSoloLectura(p),
                          const SizedBox(height: 12),
                          _selectorAlumno(p),
                          const SizedBox(height: 16),
                          _seccionRedAmigos(p),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Planes de ocio y emociones',
                                  style: TextStyle(
                                    fontSize: context.letra(Letra.normal),
                                    fontWeight: FontWeight.w800,
                                    color: p.textDark,
                                  ),
                                ),
                              ),
                              ChoiceChip(
                                label: const Text('Solo ocio'),
                                selected: _soloOcio,
                                onSelected: (_) =>
                                    setState(() => _soloOcio = true),
                              ),
                              const SizedBox(width: 8),
                              ChoiceChip(
                                label: const Text('Todas recientes'),
                                selected: !_soloOcio,
                                onSelected: (_) =>
                                    setState(() => _soloOcio = false),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (snapshot.connectionState ==
                              ConnectionState.waiting)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 32),
                              child: Center(
                                child: CircularProgressIndicator(
                                  color: p.primary,
                                ),
                              ),
                            )
                          else if (actividades.isEmpty)
                            Container(
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: p.surface,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.celebration_outlined,
                                    size: 52,
                                    color: p.textSoft,
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    _soloOcio
                                        ? 'No hay planes de ocio registrados en los últimos 30 días.'
                                        : 'No hay actividades recientes registradas.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: context.letra(Letra.detalle),
                                      color: p.textSoft,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            ...actividades.map(
                              (t) => Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _tarjetaActividadOcio(t, alumnoId, p),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ),
      ),
    );
  }
}
