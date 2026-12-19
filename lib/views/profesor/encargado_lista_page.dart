import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/tamanos.dart';

import '../../core/app_theme.dart';
import '../../data/usuario_repository.dart';
import '../../models/usuario.dart';
import '../../viewmodels/auth_view_model.dart';
import '../widgets/avatar_usuario.dart';

/// El profesor elige qué alumno(s) pasan lista.
class EncargadoListaPage extends StatefulWidget {
  const EncargadoListaPage({super.key});

  @override
  State<EncargadoListaPage> createState() => _EncargadoListaPageState();
}

class _EncargadoListaPageState extends State<EncargadoListaPage> {
  final _repo = UsuarioRepository();
  List<Usuario> _alumnos = [];
  bool _cargando = true;
  String? _error;
  String? _guardando;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final lista =
          (await _repo.getAlumnos())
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

  Future<void> _cambiar(Usuario a, bool activo) async {
    final yo = context.read<AuthViewModel>().usuario;
    if (yo == null) return;
    setState(() => _guardando = a.id);
    try {
      final nuevo = await _repo.establecerPasarLista(
        solicitante: yo,
        usuarioId: a.id,
        activo: activo,
      );
      if (!mounted) return;
      setState(() {
        _alumnos = [for (final x in _alumnos) x.id == nuevo.id ? nuevo : x];
      });
    } on AccesoDenegadoException catch (e) {
      _aviso(e.mensaje);
    } catch (_) {
      _aviso('No se pudo guardar el cambio.');
    } finally {
      if (mounted) setState(() => _guardando = null);
    }
  }

  void _aviso(String texto) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(title: Text('Quién sabe pasar lista', style: null)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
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
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: p.cardTint,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          'Activa a los alumnos que saben pasar lista. Solo a '
                          'ellos se les puede asignar la tarea «Pasar lista»; '
                          'el botón para pasarla les sale dentro de esa tarea.',
                          style: TextStyle(
                            fontSize: context.letra(Letra.detalle),
                            color: p.textDark,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      for (final a in _alumnos) ...[
                        _fila(a, p),
                        const SizedBox(height: 10),
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _fila(Usuario a, AppPalette p) {
    final activo = a.permisos.contains(PermisoUsuario.pasarLista);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: activo ? p.greenSoft : p.surface,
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
                Text(
                  activo ? 'Sabe pasar lista' : 'No pasa lista',
                  style: TextStyle(
                    fontSize: context.letra(Letra.detalle),
                    color: activo ? p.greenDark : p.textSoft,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: activo,
            onChanged: _guardando == null ? (v) => _cambiar(a, v) : null,
          ),
        ],
      ),
    );
  }
}
