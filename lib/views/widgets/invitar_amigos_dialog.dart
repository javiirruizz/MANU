import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../models/tarea.dart';
import '../../models/usuario.dart';
import 'avatar_usuario.dart';
import 'lista_paginada.dart';

/// Pantalla para elegir a qué amigos se invita a un plan. Es una pantalla
/// entera, no una ventana emergente, y si los amigos no caben se pasa de página
/// con las flechas (sin scroll). Devuelve los elegidos, o null si se vuelve
/// atrás.
Future<List<Usuario>?> mostrarInvitarAmigos(
  BuildContext context, {
  required Tarea plan,
  required List<Usuario> amigos,
}) {
  return Navigator.of(context).push<List<Usuario>>(
    MaterialPageRoute(
      builder: (_) => InvitarAmigosPage(plan: plan, amigos: amigos),
    ),
  );
}

class InvitarAmigosPage extends StatefulWidget {
  const InvitarAmigosPage({
    super.key,
    required this.plan,
    required this.amigos,
  });

  final Tarea plan;
  final List<Usuario> amigos;

  @override
  State<InvitarAmigosPage> createState() => _InvitarAmigosPageState();
}

class _InvitarAmigosPageState extends State<InvitarAmigosPage> {
  final Set<String> _elegidos = {};

  void _alternar(Usuario amigo, bool elegido) => setState(() {
    if (elegido) {
      _elegidos.add(amigo.id);
    } else {
      _elegidos.remove(amigo.id);
    }
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final altoFila = math.max(context.medida(56), 56.0) + 28;

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        title: Text(
          '¿A quién invitas?',
          style: TextStyle(
            color: p.primary,
            fontWeight: FontWeight.w800,
            fontSize: 26,
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '${widget.plan.nombre} · ${widget.plan.tramoHorario}',
                  style: TextStyle(
                    fontSize: context.letra(Letra.detalle),
                    color: p.textSoft,
                  ),
                ),
              ),
            ),
            Expanded(
              child: ListaPaginada(
                etiquetaAnterior: 'Amigos anteriores',
                etiquetaSiguiente: 'Amigos siguientes',
                elementos: [
                  for (final amigo in widget.amigos)
                    ElementoPagina(
                      alto: altoFila,
                      child: _FilaAmigo(
                        amigo: amigo,
                        elegido: _elegidos.contains(amigo.id),
                        onCambio: (v) => _alternar(amigo, v),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        minimumSize: Size.fromHeight(context.medida(64)),
                      ),
                      child: Text(
                        'Cancelar',
                        style: TextStyle(fontSize: context.letra(Letra.normal)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed: _elegidos.isEmpty
                          ? null
                          : () => Navigator.of(context).pop(
                              widget.amigos
                                  .where((a) => _elegidos.contains(a.id))
                                  .toList(),
                            ),
                      icon: const Icon(Icons.send_rounded),
                      style: FilledButton.styleFrom(
                        backgroundColor: p.greenDark,
                        minimumSize: Size.fromHeight(context.medida(64)),
                      ),
                      label: Text(
                        _elegidos.isEmpty
                            ? 'Invitar'
                            : 'Invitar (${_elegidos.length})',
                        style: TextStyle(
                          fontSize: context.letra(Letra.normal),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilaAmigo extends StatelessWidget {
  const _FilaAmigo({
    required this.amigo,
    required this.elegido,
    required this.onCambio,
  });

  final Usuario amigo;
  final bool elegido;
  final ValueChanged<bool> onCambio;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final forma = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(
        color: elegido ? p.green : p.divider,
        width: elegido ? 4 : 1.5,
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        container: true,
        onTap: () => onCambio(!elegido),
        button: true,
        selected: elegido,
        label: amigo.nombre,
        excludeSemantics: true,
        child: Material(
          color: elegido ? p.selectedBg : p.surface,
          shape: forma,
          child: InkWell(
            customBorder: forma,
            onTap: () => onCambio(!elegido),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  AvatarUsuario(
                    nombre: amigo.nombre,
                    fotoUrl: amigo.fotoUrl,
                    size: context.medida(56),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      amigo.nombre,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: context.letra(Letra.normal),
                        fontWeight: FontWeight.w700,
                        color: p.textDark,
                      ),
                    ),
                  ),
                  Icon(
                    elegido
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: context.medida(40),
                    color: elegido ? p.greenDark : p.textSoft,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
