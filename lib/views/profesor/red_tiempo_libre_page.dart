import 'package:material_ui/material_ui.dart';
import '../../core/tamanos.dart';

import '../../core/app_theme.dart';
import '../../data/usuario_repository.dart';
import '../../data/consentimiento_repository.dart';
import '../../models/consentimientos_alumno.dart';
import '../../models/estado_acceso_tiempo_libre.dart';
import '../../models/tipo_consentimiento.dart';
import '../../models/usuario.dart';
import '../widgets/avatar_usuario.dart';

/// HU 45: el profesorado y la administración deciden quién entra en la red
/// "Mi tiempo libre". A quien tiene acceso le sale la tarde en su agenda.
class RedTiempoLibrePage extends StatefulWidget {
  const RedTiempoLibrePage({
    super.key,
    required this.solicitante,
    this.repositorio,
    this.consentimientos,
  });

  final Usuario solicitante;

  /// Solo para pruebas: repositorios alternativos.
  final UsuarioRepository? repositorio;
  final ConsentimientoRepository? consentimientos;

  @override
  State<RedTiempoLibrePage> createState() => _RedTiempoLibrePageState();
}

class _RedTiempoLibrePageState extends State<RedTiempoLibrePage> {
  late final UsuarioRepository _repo =
      widget.repositorio ?? UsuarioRepository();
  late Stream<List<Usuario>> _usuarios = _repo.streamUsuariosConAgenda();
  late final Stream<Map<String, ConsentimientosAlumno>> _consentimientos =
      (widget.consentimientos ?? ConsentimientoRepository(usuarios: _repo))
          .streamTodos();

  Future<void> _cambiar(Usuario usuario, EstadoAccesoTiempoLibre estado) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _repo.cambiarAccesoTiempoLibre(
        solicitante: widget.solicitante,
        usuarioId: usuario.id,
        nuevoEstado: estado,
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text('${usuario.nombre}: ${estado.nombre.toLowerCase()}.'),
        ),
      );
      // Sin Firebase el listado no se actualiza solo
      setState(() => _usuarios = _repo.streamUsuariosConAgenda());
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('No se ha podido guardar: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(title: Text('Red Mi tiempo libre', style: null)),
      body: StreamBuilder<List<Usuario>>(
        stream: _usuarios,
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(
              child: Text('No se han podido cargar los alumnos.'),
            );
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          // Los consentimientos solo añaden un aviso: si no llegan, se lista igual
          return StreamBuilder<Map<String, ConsentimientosAlumno>>(
            stream: _consentimientos,
            builder: (context, snapConsentimientos) => _listado(
              context,
              snap.data!,
              snapConsentimientos.data ?? const {},
            ),
          );
        },
      ),
    );
  }

  Widget _listado(
    BuildContext context,
    List<Usuario> usuarios,
    Map<String, ConsentimientosAlumno> consentimientos,
  ) {
    // HU 46: el alumno necesita el permiso de red social de su familia
    bool sinConsentimiento(Usuario u) {
      return u.necesitaConsentimientoFamiliar &&
          !(consentimientos[u.id]?.concedido(TipoConsentimiento.redSocial) ??
              false);
    }

    Widget fila(Usuario u) {
      return _FilaUsuario(
        usuario: u,
        sinConsentimiento: sinConsentimiento(u),
        onCambiar: _cambiar,
      );
    }

    final ordenados = [...usuarios]
      ..sort((a, b) => a.nombre.compareTo(b.nombre));
    final conAcceso = ordenados
        .where((u) => u.accesoTiempoLibre == EstadoAccesoTiempoLibre.aprobado)
        .toList();
    final sinAcceso = ordenados
        .where((u) => u.accesoTiempoLibre != EstadoAccesoTiempoLibre.aprobado)
        .toList();

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'A quien tenga acceso le aparecerá el botón Mañana / Tarde en su agenda: la tarde es su tiempo libre.',
              style: TextStyle(color: context.palette.textSoft),
            ),
            const SizedBox(height: 16),
            _titulo(context, 'Con acceso (${conAcceso.length})'),
            if (conAcceso.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('Todavía nadie tiene acceso.'),
              ),
            for (final u in conAcceso) fila(u),
            const SizedBox(height: 20),
            _titulo(context, 'Sin acceso (${sinAcceso.length})'),
            for (final u in sinAcceso) fila(u),
          ],
        ),
      ),
    );
  }

  Widget _titulo(BuildContext context, String texto) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: context.letra(Letra.normal),
          fontWeight: FontWeight.w800,
          color: context.palette.textDark,
        ),
      ),
    );
  }
}

/// Un alumno o exalumno con su estado y los botones que tocan.
class _FilaUsuario extends StatelessWidget {
  const _FilaUsuario({
    required this.usuario,
    required this.sinConsentimiento,
    required this.onCambiar,
  });

  final Usuario usuario;
  final bool sinConsentimiento;
  final Future<void> Function(Usuario, EstadoAccesoTiempoLibre) onCambiar;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final estado = usuario.accesoTiempoLibre;
    final rol = usuario.rol == RolUsuario.exalumno ? 'Exalumno' : 'Alumno';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: AvatarUsuario(
          nombre: usuario.nombre,
          fotoUrl: usuario.fotoUrl,
          size: 44,
        ),
        title: Text(
          usuario.nombre,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text.rich(
          TextSpan(
            text: '$rol · ${estado.nombre}',
            children: [
              if (sinConsentimiento)
                TextSpan(
                  text:
                      ' · Falta el consentimiento de red social de la familia',
                  style: TextStyle(
                    color: p.orange,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
        ),
        trailing: Wrap(
          spacing: 8,
          children: [
            if (estado != EstadoAccesoTiempoLibre.aprobado)
              FilledButton.icon(
                onPressed: () =>
                    onCambiar(usuario, EstadoAccesoTiempoLibre.aprobado),
                style: FilledButton.styleFrom(backgroundColor: p.greenDark),
                icon: const Icon(Icons.check),
                label: const Text('Dar acceso'),
              ),
            if (estado != EstadoAccesoTiempoLibre.denegado)
              OutlinedButton.icon(
                onPressed: () =>
                    onCambiar(usuario, EstadoAccesoTiempoLibre.denegado),
                icon: const Icon(Icons.block),
                label: const Text('Bloquear'),
              ),
          ],
        ),
      ),
    );
  }
}
