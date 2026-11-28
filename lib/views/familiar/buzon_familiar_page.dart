import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../data/notificacion_repository.dart';
import '../../data/usuario_repository.dart';
import '../../models/notificacion.dart';
import '../../models/usuario.dart';
import '../widgets/avatar_usuario.dart';

/// Buzón de avisos y notificaciones enviados al familiar.
class BuzonFamiliarPage extends StatefulWidget {
  const BuzonFamiliarPage({super.key, required this.familiar});

  final Usuario familiar;

  @override
  State<BuzonFamiliarPage> createState() => _BuzonFamiliarPageState();
}

class _BuzonFamiliarPageState extends State<BuzonFamiliarPage> {
  final _servicio = NotificacionService();
  final _emisores = <String, Future<Usuario?>>{};

  Future<Usuario?> _emisor(String? id) {
    if (id == null || id.isEmpty) return Future.value(null);
    return _emisores.putIfAbsent(
      id,
      () => UsuarioRepository().obtenerUsuarioPorId(id),
    );
  }

  String _formatearFechaHora(DateTime f) {
    final dia = f.day.toString().padLeft(2, '0');
    final mes = f.month.toString().padLeft(2, '0');
    final hora = f.hour.toString().padLeft(2, '0');
    final min = f.minute.toString().padLeft(2, '0');
    return '$dia/$mes/${f.year} · $hora:$min';
  }

  Future<void> _abrirAviso(Notificacion n) async {
    if (!n.estaLeidaPor(widget.familiar.id)) {
      _servicio.marcarComoLeida(n.idNotificacion, widget.familiar.id);
    }
    final emisor = await _emisor(n.emisorId);
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (_) => _DetalleAvisoFamiliar(
        noti: n,
        emisor: emisor,
        fechaFormateada: _formatearFechaHora(n.fecha),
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
          'Buzón de avisos',
          style: TextStyle(
            color: p.primary,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: StreamBuilder<List<Notificacion>>(
              stream: _servicio.watchNotificacionesFamiliar(widget.familiar.id),
              builder: (context, snap) {
                if (snap.hasError) {
                  return Center(
                    child: Text(
                      'No se pudieron cargar los avisos.',
                      style: TextStyle(fontSize: 18, color: p.textSoft),
                    ),
                  );
                }
                if (!snap.hasData) {
                  return Center(
                    child: CircularProgressIndicator(color: p.primary),
                  );
                }

                final lista = snap.data!;
                if (lista.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.notifications_none,
                            size: 68,
                            color: p.textSoft,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'No tienes avisos en tu buzón.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: p.textSoft,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: lista.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (_, i) {
                    final n = lista[i];
                    final leida = n.estaLeidaPor(widget.familiar.id);

                    return Material(
                      color: leida ? p.surface : p.cardTint,
                      borderRadius: BorderRadius.circular(20),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => _abrirAviso(n),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: leida ? p.divider : p.primary,
                              width: leida ? 1.5 : 2.5,
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  color: leida ? p.background : p.primary,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  leida
                                      ? Icons.drafts_outlined
                                      : Icons.notifications_active,
                                  color: leida ? p.textSoft : Colors.white,
                                  size: 26,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            n.titulo,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 19,
                                              fontWeight: leida
                                                  ? FontWeight.w700
                                                  : FontWeight.w800,
                                              color: p.textDark,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: leida
                                                ? p.greenSoft
                                                : p.primary,
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          child: Text(
                                            leida ? 'Leído' : 'Nuevo',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800,
                                              color: leida
                                                  ? p.greenDark
                                                  : Colors.white,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (n.mensaje.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        n.mensaje,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 16,
                                          color: p.textDark,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        FutureBuilder<Usuario?>(
                                          future: _emisor(n.emisorId),
                                          builder: (_, s) => AvatarUsuario(
                                            nombre:
                                                s.data?.nombre ??
                                                n.emisorNombre ??
                                                'Administración',
                                            fotoUrl: s.data?.fotoUrl,
                                            size: 28,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            '${n.emisorNombre ?? 'Administración'} · ${_formatearFechaHora(n.fecha)}',
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 14,
                                              color: p.textSoft,
                                            ),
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
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _DetalleAvisoFamiliar extends StatelessWidget {
  const _DetalleAvisoFamiliar({
    required this.noti,
    required this.emisor,
    required this.fechaFormateada,
  });

  final Notificacion noti;
  final Usuario? emisor;
  final String fechaFormateada;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return AlertDialog(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Row(
        children: [
          Icon(Icons.notifications_outlined, color: p.primary, size: 28),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              noti.titulo,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: p.textDark,
              ),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AvatarUsuario(
                    nombre:
                        emisor?.nombre ??
                        noti.emisorNombre ??
                        'Administración',
                    fotoUrl: emisor?.fotoUrl,
                    size: 40,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          emisor?.nombre ??
                              noti.emisorNombre ??
                              'Administración',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: p.textDark,
                          ),
                        ),
                        Text(
                          fechaFormateada,
                          style: TextStyle(fontSize: 14, color: p.textSoft),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: p.background,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  noti.mensaje.isEmpty
                      ? 'Sin contenido adicional.'
                      : noti.mensaje,
                  style: TextStyle(
                    fontSize: 17,
                    height: 1.4,
                    color: p.textDark,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          style: FilledButton.styleFrom(
            backgroundColor: p.primary,
            minimumSize: const Size(120, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: const Text(
            'Cerrar',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}