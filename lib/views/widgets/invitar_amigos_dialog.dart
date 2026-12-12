import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../models/tarea.dart';
import '../../models/usuario.dart';
import '../../viewmodels/agenda_view_model.dart';
import 'avatar_usuario.dart';
import 'pictograma_imagen.dart';
import 'routine_section.dart';

/// HU 37.2: diálogo accesible para invitar a amigos de la red autorizada a una
/// actividad de ocio creada por el alumno.
Future<int?> mostrarInvitarAmigos(
  BuildContext context, {
  required AgendaViewModel vm,
  required Usuario emisor,
  required Tarea tarea,
}) {
  return showDialog<int>(
    context: context,
    builder: (_) =>
        _InvitarAmigosDialog(vm: vm, emisor: emisor, tarea: tarea),
  );
}

class _InvitarAmigosDialog extends StatefulWidget {
  const _InvitarAmigosDialog({
    required this.vm,
    required this.emisor,
    required this.tarea,
  });

  final AgendaViewModel vm;
  final Usuario emisor;
  final Tarea tarea;

  @override
  State<_InvitarAmigosDialog> createState() => _InvitarAmigosDialogState();
}

class _InvitarAmigosDialogState extends State<_InvitarAmigosDialog> {
  static const _porPagina = 4;

  late final Future<List<Usuario>> _amigosFuture;
  final Set<String> _seleccionadosIds = {};
  int _pagina = 0;
  bool _enviando = false;
  String? _error;

  void _irA(int pagina) => setState(() => _pagina = pagina);

  @override
  void initState() {
    super.initState();
    _amigosFuture = widget.vm.cargarAmigosAutorizados(widget.emisor);
  }

  void _alternar(String amigoId) {
    setState(() {
      _error = null;
      if (!_seleccionadosIds.add(amigoId)) {
        _seleccionadosIds.remove(amigoId);
      }
    });
  }

  Future<void> _enviar(List<Usuario> amigos) async {
    final elegidos =
        amigos.where((a) => _seleccionadosIds.contains(a.id)).toList();
    setState(() {
      _enviando = true;
      _error = null;
    });

    final resultado = await widget.vm.invitarAmigosATarea(
      tarea: widget.tarea,
      emisor: widget.emisor,
      amigos: elegidos,
    );

    if (!mounted) return;
    if (resultado.error != null) {
      setState(() {
        _enviando = false;
        _error = resultado.error;
      });
      return;
    }

    final n = resultado.enviadas;
    Navigator.of(context).pop(n);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '¡Invitación enviada a $n ${n == 1 ? 'amigo' : 'amigos'}!',
          style: TextStyle(fontSize: context.letra(Letra.detalle)),
        ),
        backgroundColor: context.palette.greenDark,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return FutureBuilder<List<Usuario>>(
      future: _amigosFuture,
      builder: (context, snap) {
        final amigos = snap.data ?? const <Usuario>[];
        final cargando = snap.connectionState == ConnectionState.waiting;

        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: context.medida(640),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.group_add_outlined,
                        color: p.primary,
                        size: context.medida(36),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Invitar amigos',
                          style: TextStyle(
                            fontSize: context.letra(Letra.destacado),
                            fontWeight: FontWeight.w800,
                            color: p.textDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: p.cardTint,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        PictogramaImagen(
                          id: widget.tarea.pictogramaId,
                          consulta: widget.tarea.nombre,
                          size: context.medida(62),
                          iconoReserva: Icons.park_outlined,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.tarea.nombre,
                                style: TextStyle(
                                  fontSize: context.letra(Letra.normal),
                                  fontWeight: FontWeight.w800,
                                  color: p.textDark,
                                ),
                              ),
                              Text(
                                '${Tarea.hhmm(widget.tarea.horaInicio)} - ${Tarea.hhmm(widget.tarea.horaFinal)}',
                                style: TextStyle(
                                  fontSize: context.letra(Letra.detalle),
                                  fontWeight: FontWeight.w700,
                                  color: p.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Solo aparecen compañeros de tu red autorizada del centro.',
                    style: TextStyle(
                      fontSize: context.letra(Letra.detalle),
                      color: p.textSoft,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (cargando)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (snap.hasError)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'No se han podido cargar tus amigos.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: context.letra(Letra.normal),
                          color: p.textSoft,
                        ),
                      ),
                    )
                  else if (amigos.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'No tienes amigos autorizados disponibles en tu red todavía.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: context.letra(Letra.normal),
                          color: p.textSoft,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    )
                  else
                    _buildListaPaginada(context, amigos),
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: context.letra(Letra.detalle),
                        fontWeight: FontWeight.w800,
                        color: Colors.red.shade700,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _enviando
                              ? null
                              : () => Navigator.of(context).pop(null),
                          style: OutlinedButton.styleFrom(
                            minimumSize: Size.fromHeight(context.medida(60)),
                          ),
                          child: Text(
                            'Cancelar',
                            style: TextStyle(
                              fontSize: context.letra(Letra.normal),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          onPressed: (_enviando || _seleccionadosIds.isEmpty)
                              ? null
                              : () => _enviar(amigos),
                          icon: _enviando
                              ? SizedBox(
                                  width: context.medida(24),
                                  height: context.medida(24),
                                  child: const CircularProgressIndicator(
                                    strokeWidth: 3,
                                    color: Colors.white,
                                  ),
                                )
                              : Icon(Icons.send, size: context.medida(26)),
                          label: Text(
                            'ENVIAR INVITACIÓN',
                            style: TextStyle(
                              fontSize: context.letra(Letra.normal),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: p.greenDark,
                            minimumSize: Size.fromHeight(context.medida(60)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildListaPaginada(BuildContext context, List<Usuario> amigos) {
    final paginas = (amigos.length / _porPagina).ceil();
    final pagina = _pagina.clamp(0, paginas - 1);
    final inicio = pagina * _porPagina;
    final visibles = amigos.sublist(
      inicio,
      math.min(inicio + _porPagina, amigos.length),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final amigo in visibles) ...[
          _FilaAmigo(
            amigo: amigo,
            yaInvitado: widget.tarea.invitadosIds.contains(amigo.id),
            seleccionado: _seleccionadosIds.contains(amigo.id),
            onTap: _enviando ? null : () => _alternar(amigo.id),
          ),
          const SizedBox(height: 10),
        ],
        if (paginas > 1)
          SizedBox(
            height: context.medida(54),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FlechaPagina(
                  icono: Icons.chevron_left,
                  etiqueta: 'Amigos anteriores',
                  onTap: pagina > 0 ? () => _irA(pagina - 1) : null,
                ),
                Expanded(
                  child: PuntosPagina(
                    total: paginas,
                    actual: pagina,
                    onTap: _irA,
                  ),
                ),
                FlechaPagina(
                  icono: Icons.chevron_right,
                  etiqueta: 'Amigos siguientes',
                  onTap: pagina < paginas - 1 ? () => _irA(pagina + 1) : null,
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _FilaAmigo extends StatelessWidget {
  const _FilaAmigo({
    required this.amigo,
    required this.yaInvitado,
    required this.seleccionado,
    required this.onTap,
  });

  final Usuario amigo;
  final bool yaInvitado;
  final bool seleccionado;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Semantics(
      button: !yaInvitado,
      selected: seleccionado,
      label: amigo.nombre,
      child: Material(
        color: yaInvitado
            ? p.tabTrack
            : seleccionado
            ? p.selectedBg
            : p.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: yaInvitado ? null : onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: yaInvitado
                    ? p.divider
                    : seleccionado
                    ? p.primary
                    : p.divider,
                width: seleccionado ? 2.5 : 1.5,
              ),
            ),
            child: Row(
              children: [
                AvatarUsuario(
                  nombre: amigo.nombre,
                  fotoUrl: amigo.fotoUrl,
                  size: context.medida(52),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    amigo.nombre,
                    style: TextStyle(
                      fontSize: context.letra(Letra.normal),
                      fontWeight: FontWeight.w800,
                      color: yaInvitado ? p.textSoft : p.textDark,
                    ),
                  ),
                ),
                if (yaInvitado)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: p.greenSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Ya invitado',
                      style: TextStyle(
                        fontSize: context.letra(Letra.detalle),
                        fontWeight: FontWeight.w700,
                        color: p.greenDark,
                      ),
                    ),
                  )
                else
                  Icon(
                    seleccionado
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    color: seleccionado ? p.primary : p.textSoft,
                    size: context.medida(32),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
