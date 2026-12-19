import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../data/audio_service.dart';
import '../../models/tarea.dart';
import '../../models/usuario.dart';
import 'avatar_usuario.dart';
import 'lista_paginada.dart';
import 'pictograma_imagen.dart';

/// Pantalla para elegir a qué amigos se invita a un plan. Es una pantalla
/// entera, no una ventana emergente, y si los amigos no caben se pasa de página
/// con las flechas (sin scroll). Devuelve los elegidos, o null si se vuelve
/// atrás.
Future<List<Usuario>?> mostrarInvitarAmigos(
  BuildContext context, {
  required Tarea plan,
  required List<Usuario> amigos,
  AudioService? audio,
}) {
  final soloPicto = context.soloPictogramas;
  return Navigator.of(context).push<List<Usuario>>(
    MaterialPageRoute(
      builder: (_) => SoloPictogramasScope(
        activo: soloPicto,
        child: InvitarAmigosPage(plan: plan, amigos: amigos, audio: audio),
      ),
    ),
  );
}

class InvitarAmigosPage extends StatefulWidget {
  const InvitarAmigosPage({
    super.key,
    required this.plan,
    required this.amigos,
    this.audio,
  });

  final Tarea plan;
  final List<Usuario> amigos;
  final AudioService? audio;

  @override
  State<InvitarAmigosPage> createState() => _InvitarAmigosPageState();
}

class _InvitarAmigosPageState extends State<InvitarAmigosPage> {
  final Set<String> _elegidos = {};
  AudioService? _audioOwned;
  AudioService get _audio => widget.audio ?? (_audioOwned ??= AudioService());

  @override
  void dispose() {
    _audioOwned?.detenerTodo();
    super.dispose();
  }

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
    final soloPicto = context.soloPictogramas;
    final altoFila = math.max(context.medida(56), 56.0) + (soloPicto ? 36 : 28);
    final planUrl = widget.plan.pictogramas.isNotEmpty
        ? widget.plan.pictogramas.first.urlResuelta
        : null;

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        title: soloPicto
            ? Semantics(
                label: '¿A quién invitas?',
                child: Icon(
                  Icons.person_add_alt_1_rounded,
                  color: p.primary,
                  size: 32,
                ),
              )
            : Text(
                '¿A quién invitas?',
                style: TextStyle(
                  color: p.primary,
                  fontWeight: FontWeight.w800,
                  fontSize: context.letra(Letra.destacado),
                ),
              ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
              child: soloPicto
                  ? Row(
                      children: [
                        PictogramaImagen(
                          decorativa: true,
                          url: planUrl,
                          id: widget.plan.pictogramaId,
                          consulta: widget.plan.nombre,
                          size: 56,
                          iconoReserva: Icons.event_available_rounded,
                        ),
                        const SizedBox(width: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: p.primary,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            widget.plan.tramoHorario,
                            style: TextStyle(
                              fontSize: context.letra(Letra.detalle),
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Semantics(
                          container: true,
                          button: true,
                          label: 'Escuchar plan',
                          excludeSemantics: true,
                          onTap: () => _audio.leerTexto(
                            '${widget.plan.nombre}, ${widget.plan.tramoHorario}',
                          ),
                          child: Material(
                            color: p.green,
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () => _audio.leerTexto(
                                '${widget.plan.nombre}, ${widget.plan.tramoHorario}',
                              ),
                              child: const SizedBox(
                                width: 52,
                                height: 52,
                                child: Icon(
                                  Icons.volume_up_rounded,
                                  color: Colors.white,
                                  size: 30,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  : Align(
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
                        soloPictogramas: soloPicto,
                        onEscuchar: () => _audio.leerTexto(amigo.nombre),
                        onCambio: (v) {
                          _alternar(amigo, v);
                          if (soloPicto) {
                            _audio.leerTexto(amigo.nombre);
                          }
                        },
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
                    child: soloPicto
                        ? Semantics(
                            container: true,
                            button: true,
                            label: 'Cancelar',
                            excludeSemantics: true,
                            onTap: () => Navigator.of(context).pop(),
                            child: OutlinedButton(
                              onPressed: () => Navigator.of(context).pop(),
                              style: OutlinedButton.styleFrom(
                                minimumSize: Size.fromHeight(
                                  context.medida(64),
                                ),
                              ),
                              child: const Icon(Icons.close_rounded, size: 34),
                            ),
                          )
                        : OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            style: OutlinedButton.styleFrom(
                              minimumSize: Size.fromHeight(context.medida(64)),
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
                    child: soloPicto
                        ? Semantics(
                            container: true,
                            button: true,
                            enabled: _elegidos.isNotEmpty,
                            label: 'Invitar',
                            excludeSemantics: true,
                            onTap: _elegidos.isEmpty
                                ? null
                                : () => Navigator.of(context).pop(
                                    widget.amigos
                                        .where((a) => _elegidos.contains(a.id))
                                        .toList(),
                                  ),
                            child: FilledButton(
                              onPressed: _elegidos.isEmpty
                                  ? null
                                  : () => Navigator.of(context).pop(
                                      widget.amigos
                                          .where(
                                            (a) => _elegidos.contains(a.id),
                                          )
                                          .toList(),
                                    ),
                              style: FilledButton.styleFrom(
                                backgroundColor: p.greenDark,
                                minimumSize: Size.fromHeight(
                                  context.medida(64),
                                ),
                              ),
                              child: Badge(
                                isLabelVisible: _elegidos.isNotEmpty,
                                label: Text('${_elegidos.length}'),
                                child: const Icon(Icons.send_rounded, size: 34),
                              ),
                            ),
                          )
                        : FilledButton.icon(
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
    this.soloPictogramas = false,
    this.onEscuchar,
  });

  final Usuario amigo;
  final bool elegido;
  final ValueChanged<bool> onCambio;
  final bool soloPictogramas;
  final VoidCallback? onEscuchar;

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
    if (soloPictogramas) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: elegido ? p.selectedBg : p.surface,
          shape: forma,
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  container: true,
                  button: true,
                  selected: elegido,
                  label: amigo.nombre,
                  excludeSemantics: true,
                  onTap: () => onCambio(!elegido),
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
                            size: 64,
                          ),
                          const Spacer(),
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
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Semantics(
                  container: true,
                  button: true,
                  label: 'Escuchar ${amigo.nombre}',
                  excludeSemantics: true,
                  onTap: onEscuchar,
                  child: Material(
                    color: p.green,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: onEscuchar,
                      child: const SizedBox(
                        width: 48,
                        height: 48,
                        child: Icon(
                          Icons.volume_up_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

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
