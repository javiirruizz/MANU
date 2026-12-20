import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../viewmodels/auth_view_model.dart';
import 'pictograma_imagen.dart';

/// Pregunta "¿Seguro que quieres salir?" y, si se confirma, cierra la sesión.
Future<void> confirmarCerrarSesion(BuildContext context) async {
  final p = context.palette;
  final soloPicto = context.soloPictogramas;
  final salir = await showDialog<bool>(
    context: context,
    builder: (ctx) => SoloPictogramasScope(
      activo: soloPicto,
      child: soloPicto
          ? AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              titlePadding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
              title: Center(
                child: Tooltip(
                  message: '¿Seguro que quieres salir?',
                  child: Semantics(
                    header: true,
                    label: '¿Seguro que quieres salir? Se cerrará tu sesión.',
                    excludeSemantics: true,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: p.primary, width: 3),
                          ),
                          child: PictogramaImagen(
                            consulta: 'salir',
                            size: ctx.medida(110),
                            iconoReserva: Icons.logout,
                            decorativa: true,
                          ),
                        ),
                        Positioned(
                          top: -10,
                          right: -10,
                          child: Container(
                            width: ctx.medida(40),
                            height: ctx.medida(40),
                            decoration: BoxDecoration(
                              color: p.primary,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 2.5,
                              ),
                            ),
                            child: Icon(
                              Icons.question_mark_rounded,
                              color: Colors.white,
                              size: ctx.medida(24),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actionsAlignment: MainAxisAlignment.spaceEvenly,
              actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              actions: [
                Tooltip(
                  message: 'No, quedarme',
                  child: Semantics(
                    container: true,
                    button: true,
                    label: 'No, quedarme',
                    excludeSemantics: true,
                    onTap: () => Navigator.of(ctx).pop(false),
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      style: OutlinedButton.styleFrom(
                        minimumSize: Size(ctx.medida(116), ctx.medida(92)),
                        padding: const EdgeInsets.all(10),
                        side: BorderSide(
                          color: AppTheme.colorLegible(p.divider, [
                            p.surface,
                          ], minimo: 3),
                          width: 2.5,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: PictogramaImagen(
                          consulta: 'no',
                          size: ctx.medida(62),
                          iconoReserva: Icons.close_rounded,
                          decorativa: true,
                        ),
                      ),
                    ),
                  ),
                ),
                Tooltip(
                  message: 'Sí, salir',
                  child: Semantics(
                    container: true,
                    button: true,
                    label: 'Sí, salir',
                    excludeSemantics: true,
                    onTap: () => Navigator.of(ctx).pop(true),
                    child: FilledButton(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.red.shade700,
                        minimumSize: Size(ctx.medida(116), ctx.medida(92)),
                        padding: const EdgeInsets.all(10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: PictogramaImagen(
                          consulta: 'si',
                          size: ctx.medida(62),
                          iconoReserva: Icons.check_rounded,
                          decorativa: true,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            )
          : AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              icon: Icon(Icons.logout, size: 44, color: p.primary),
              title: const Text(
                '¿Seguro que quieres salir?',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              content: Text(
                'Se cerrará tu sesión.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: context.letra(Letra.detalle)),
              ),
              actionsAlignment: MainAxisAlignment.spaceEvenly,
              actions: [
                OutlinedButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(130, 56),
                  ),
                  child: Text(
                    'No, quedarme',
                    style: TextStyle(fontSize: context.letra(Letra.detalle)),
                  ),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.red.shade700,
                    minimumSize: const Size(130, 56),
                  ),
                  child: Text(
                    'Sí, salir',
                    style: TextStyle(
                      fontSize: context.letra(Letra.detalle),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
    ),
  );
  if (salir != true || !context.mounted) return;
  final authVm = context.read<AuthViewModel>();
  Navigator.of(context).popUntil((r) => r.isFirst);
  await authVm.cerrarSesion();
}
