import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../data/usuario_repository.dart';
import '../../models/estado_acceso_tiempo_libre.dart';
import '../../models/usuario.dart';
import '../widgets/avatar_usuario.dart';

/// HU 45: el profesorado y la administración deciden quién entra en la red
/// "Mi tiempo libre". A quien tiene acceso le sale la tarde en su agenda.
class RedTiempoLibrePage extends StatefulWidget {
  const RedTiempoLibrePage({super.key, required this.solicitante, this.repositorio});

  final Usuario solicitante;

  /// Solo para pruebas: repositorio alternativo.
  final UsuarioRepository? repositorio;

  @override
  State<RedTiempoLibrePage> createState() => _RedTiempoLibrePageState();
}

class _RedTiempoLibrePageState extends State<RedTiempoLibrePage> {
  late final UsuarioRepository _repo = widget.repositorio ?? UsuarioRepository();
  late Stream<List<Usuario>> _usuarios = _repo.streamUsuariosConAgenda();

  Future<void> _cambiar(Usuario usuario, EstadoAccesoTiempoLibre estado) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _repo.cambiarAccesoTiempoLibre(solicitante: widget.solicitante, usuarioId: usuario.id, nuevoEstado: estado);
      messenger.showSnackBar(SnackBar(content: Text('${usuario.nombre}: ${estado.nombre.toLowerCase()}.')));
      // Sin Firebase el listado no se actualiza solo
      setState(() => _usuarios = _repo.streamUsuariosConAgenda());
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('No se ha podido guardar: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(title: Text('Red Mi tiempo libre', style: TextStyle(color: p.primary, fontWeight: FontWeight.w800))),
      body: StreamBuilder<List<Usuario>>(
        stream: _usuarios,
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(child: Text('No se han podido cargar los alumnos.'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return _listado(context, snap.data!);
        },
      ),
    );
  }

  Widget _listado(BuildContext context, List<Usuario> usuarios) {
    final ordenados = [...usuarios]..sort((a, b) => a.nombre.compareTo(b.nombre));
    final pendientes = ordenados.where((u) => u.accesoTiempoLibre == EstadoAccesoTiempoLibre.pendiente).toList();
    final resto = ordenados.where((u) => u.accesoTiempoLibre != EstadoAccesoTiempoLibre.pendiente).toList();

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('A quien tenga acceso le aparecerá el botón Mañana / Tarde en su agenda: la tarde es su tiempo libre.', style: TextStyle(color: context.palette.textSoft)),
            const SizedBox(height: 16),
            _titulo(context, 'Solicitudes pendientes (${pendientes.length})'),
            if (pendientes.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('No hay solicitudes pendientes.')),
            for (final u in pendientes) _FilaUsuario(usuario: u, onCambiar: _cambiar),
            const SizedBox(height: 20),
            _titulo(context, 'Alumnos y exalumnos'),
            for (final u in resto) _FilaUsuario(usuario: u, onCambiar: _cambiar),
          ],
        ),
      ),
    );
  }

  Widget _titulo(BuildContext context, String texto) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(texto, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: context.palette.textDark)),
    );
  }
}

/// Un alumno o exalumno con su estado y los botones que tocan.
class _FilaUsuario extends StatelessWidget {
  const _FilaUsuario({required this.usuario, required this.onCambiar});

  final Usuario usuario;
  final Future<void> Function(Usuario, EstadoAccesoTiempoLibre) onCambiar;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final estado = usuario.accesoTiempoLibre;
    final rol = usuario.rol == RolUsuario.exalumno ? 'Exalumno' : 'Alumno';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: AvatarUsuario(nombre: usuario.nombre, fotoUrl: usuario.fotoUrl, size: 44),
        title: Text(usuario.nombre, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text('$rol · ${estado.nombre}'),
        trailing: Wrap(
          spacing: 8,
          children: [
            if (estado != EstadoAccesoTiempoLibre.aprobado)
              FilledButton.icon(
                onPressed: () => onCambiar(usuario, EstadoAccesoTiempoLibre.aprobado),
                style: FilledButton.styleFrom(backgroundColor: p.greenDark),
                icon: const Icon(Icons.check),
                label: Text(estado == EstadoAccesoTiempoLibre.pendiente ? 'Aprobar' : 'Dar acceso'),
              ),
            if (estado != EstadoAccesoTiempoLibre.denegado)
              OutlinedButton.icon(
                onPressed: () => onCambiar(usuario, EstadoAccesoTiempoLibre.denegado),
                icon: const Icon(Icons.block),
                label: Text(estado == EstadoAccesoTiempoLibre.pendiente ? 'Denegar' : 'Bloquear'),
              ),
          ],
        ),
      ),
    );
  }
}
