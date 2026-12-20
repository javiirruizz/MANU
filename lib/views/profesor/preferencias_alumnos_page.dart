import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../data/usuario_repository.dart';
import '../../models/ajustes_motricidad.dart';
import '../../models/usuario.dart';
import '../widgets/ajustes_motricidad_dialog.dart';
import '../widgets/avatar_usuario.dart';
import '../widgets/preferencias_dialog.dart';

/// Todo lo que se puede configurar de la agenda de cada alumno, en un solo
/// sitio: modo solo pictogramas, letra, botones, pulsador, colores, barra
/// de tiempo y si puede cambiarlo él mismo.
class PreferenciasAlumnosPage extends StatefulWidget {
  const PreferenciasAlumnosPage({super.key, this.usuarios});

  final UsuarioRepository? usuarios;

  @override
  State<PreferenciasAlumnosPage> createState() =>
      _PreferenciasAlumnosPageState();
}

class _PreferenciasAlumnosPageState extends State<PreferenciasAlumnosPage> {
  late final UsuarioRepository _usuarios =
      widget.usuarios ?? UsuarioRepository();
  List<Usuario> _alumnos = [];
  bool _cargando = true;
  String? _error;
  String _busqueda = '';

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final lista = await _usuarios.getAlumnos();
      lista.sort((a, b) => a.nombre.compareTo(b.nombre));
      if (!mounted) return;
      setState(() {
        _alumnos = lista;
        _cargando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudieron cargar los alumnos.';
        _cargando = false;
      });
    }
  }

  void _actualizar(Usuario alumno) {
    if (!mounted) return;
    setState(() {
      _alumnos = [for (final a in _alumnos) a.id == alumno.id ? alumno : a];
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final filtro = _busqueda.trim().toLowerCase();
    final visibles = filtro.isEmpty
        ? _alumnos
        : _alumnos
              .where((a) => a.nombre.toLowerCase().contains(filtro))
              .toList();

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(title: const Text('Preferencias')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: _cargando
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(child: Text(_error!))
                : ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      TextField(
                        decoration: const InputDecoration(
                          hintText: 'Buscar alumno',
                          prefixIcon: Icon(Icons.search),
                        ),
                        onChanged: (v) => setState(() => _busqueda = v),
                      ),
                      const SizedBox(height: 16),
                      if (visibles.isEmpty)
                        Text(
                          'No hay alumnos.',
                          style: TextStyle(
                            fontSize: context.letra(Letra.detalle),
                            color: p.textSoft,
                          ),
                        )
                      else
                        Material(
                          color: p.surface,
                          borderRadius: BorderRadius.circular(18),
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            children: [
                              for (var i = 0; i < visibles.length; i++) ...[
                                if (i > 0)
                                  Divider(
                                    height: 1,
                                    indent: 72,
                                    color: p.divider,
                                  ),
                                _fila(visibles[i], p),
                              ],
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _fila(Usuario alumno, AppPalette p) {
    return InkWell(
      onTap: () => abrirPreferenciasAlumno(
        context,
        alumno: alumno,
        usuarios: _usuarios,
        onCambio: _actualizar,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: context.medida(64)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              AvatarUsuario(
                nombre: alumno.nombre,
                fotoUrl: alumno.fotoUrl,
                size: 44,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  alumno.nombre,
                  style: TextStyle(
                    fontSize: context.letra(Letra.normal),
                    fontWeight: FontWeight.w700,
                    color: p.textDark,
                  ),
                ),
              ),
              if (alumno.ajustesLetra.soloPictogramas)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    'Solo pictogramas',
                    style: TextStyle(
                      fontSize: context.letra(Letra.detalle) * 0.8,
                      color: p.textSoft,
                    ),
                  ),
                ),
              Icon(Icons.chevron_right, color: p.textSoft),
            ],
          ),
        ),
      ),
    );
  }
}

/// Abre las preferencias de [alumno] para el profesor. Cada cambio se guarda
/// al momento y se avisa con [onCambio] con el alumno ya actualizado.
Future<void> abrirPreferenciasAlumno(
  BuildContext context, {
  required Usuario alumno,
  required UsuarioRepository usuarios,
  required void Function(Usuario) onCambio,
}) {
  // La ventana cambia varias cosas seguidas: se parte siempre del último
  var actual = alumno;
  Future<bool> guardar(
    Future<void> Function() escribir,
    Usuario Function(Usuario) cambio,
  ) async {
    try {
      await escribir();
    } catch (e) {
      debugPrint('Error guardando preferencias de ${alumno.nombre}: $e');
      return false;
    }
    actual = cambio(actual);
    onCambio(actual);
    return true;
  }

  Future<AjustesMotricidad?> pulsador(AjustesMotricidad actuales) async {
    AjustesMotricidad? guardados;
    await mostrarAjustesMotricidad(
      context,
      titulo: 'Pulsador de ${alumno.nombre}',
      inicial: actuales,
      soloBarrido: true,
      onGuardar: (ajustes) async {
        final ok = await guardar(
          () => usuarios.guardarAjustesMotricidad(alumno.id, ajustes),
          (u) => u.copyWith(ajustesMotricidad: ajustes),
        );
        if (ok) guardados = ajustes;
        return ok;
      },
    );
    return guardados;
  }

  return mostrarPreferencias(
    context,
    titulo: 'Preferencias de ${alumno.nombre}',
    letra: alumno.ajustesLetra,
    botones: alumno.ajustesMotricidad,
    tema: TemaColor.values.asNameMap()[alumno.temaInterfaz] ?? TemaColor.azul,
    altoContraste: alumno.altoContraste,
    onLetra: (l) => guardar(
      () => usuarios.guardarAjustesLetra(alumno.id, l),
      (u) => u.copyWith(ajustesLetra: l),
    ),
    onBotones: (b) => guardar(
      () => usuarios.guardarAjustesMotricidad(alumno.id, b),
      (u) => u.copyWith(ajustesMotricidad: b),
    ),
    onColores: (t, contraste) => guardar(
      () => usuarios.guardarPreferenciaTema(
        alumno.id,
        tema: t.name,
        altoContraste: contraste,
      ),
      (u) => u.copyWith(temaInterfaz: t.name, altoContraste: contraste),
    ),
    barraVisible: !alumno.ocultarBarraTiempo,
    onBarra: (visible) => guardar(
      () => usuarios.guardarOcultarBarraTiempo(alumno.id, !visible),
      (u) => u.copyWith(ocultarBarraTiempo: !visible),
    ),
    alumnoPuedeCambiar: alumno.tienePermiso(PermisoUsuario.personalizarAgenda),
    usaLoginPictogramas: alumno.usaLoginPictogramas,
    onPulsador: pulsador,
    onPermiso: (puede) async {
      try {
        actual = await usuarios.permitirPersonalizar(actual, puede);
      } catch (e) {
        debugPrint('Error cambiando el permiso de ${alumno.nombre}: $e');
        return false;
      }
      onCambio(actual);
      return true;
    },
  );
}
