import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../models/tarea.dart';
import '../../models/usuario.dart';
import 'avatar_usuario.dart';
import 'routine_section.dart';

Future<List<Usuario>?> mostrarInvitarAmigos(
  BuildContext context, {
  required Tarea plan,
  required List<Usuario> amigos,
}) {
  return showDialog<List<Usuario>>(
    context: context,
    builder: (_) => _InvitarAmigosDialog(plan: plan, amigos: amigos),
  );
}

class _InvitarAmigosDialog extends StatefulWidget {
  const _InvitarAmigosDialog({required this.plan, required this.amigos});

  final Tarea plan;
  final List<Usuario> amigos;

  @override
  State<_InvitarAmigosDialog> createState() => _InvitarAmigosDialogState();
}

class _InvitarAmigosDialogState extends State<_InvitarAmigosDialog> {
  static const _porPagina = 4;

  final Set<String> _elegidos = {};
  int _pagina = 0;

  void _irA(int pagina) => setState(() => _pagina = pagina);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final amigos = widget.amigos;
    final paginas = math.max(1, (amigos.length / _porPagina).ceil());
    final pagina = _pagina.clamp(0, paginas - 1);
    final inicio = pagina * _porPagina;
    final visibles = amigos.sublist(
      inicio,
      math.min(inicio + _porPagina, amigos.length),
    );

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '¿A quién invitas?',
            style: TextStyle(
              fontSize: context.letra(Letra.destacado),
              fontWeight: FontWeight.w800,
              color: p.textDark,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${widget.plan.nombre} · ${widget.plan.tramoHorario}',
            style: TextStyle(
              fontSize: context.letra(Letra.detalle),
              color: p.textSoft,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final amigo in visibles)
              CheckboxListTile(
                value: _elegidos.contains(amigo.id),
                onChanged: (v) => setState(() {
                  if (v == true) {
                    _elegidos.add(amigo.id);
                  } else {
                    _elegidos.remove(amigo.id);
                  }
                }),
                controlAffinity: ListTileControlAffinity.trailing,
                contentPadding: const EdgeInsets.symmetric(vertical: 6),
                secondary: AvatarUsuario(
                  nombre: amigo.nombre,
                  fotoUrl: amigo.fotoUrl,
                  size: context.medida(56),
                ),
                title: Text(
                  amigo.nombre,
                  style: TextStyle(
                    fontSize: context.letra(Letra.normal),
                    fontWeight: FontWeight.w700,
                    color: p.textDark,
                  ),
                ),
              ),
            if (paginas > 1) ...[
              const SizedBox(height: 8),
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
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(minimumSize: const Size(0, 56)),
          child: Text(
            'Cancelar',
            style: TextStyle(fontSize: context.letra(Letra.detalle)),
          ),
        ),
        FilledButton.icon(
          onPressed: _elegidos.isEmpty
              ? null
              : () => Navigator.of(context).pop(
                  widget.amigos.where((a) => _elegidos.contains(a.id)).toList(),
                ),
          icon: const Icon(Icons.send_rounded),
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 56),
            padding: const EdgeInsets.symmetric(horizontal: 22),
          ),
          label: Text(
            _elegidos.isEmpty ? 'Invitar' : 'Invitar (${_elegidos.length})',
            style: TextStyle(
              fontSize: context.letra(Letra.detalle),
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}
