import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../data/storage_repositoty.dart';
import '../../data/usuario_repository.dart';
import '../../models/avatar_animal.dart';
import '../../viewmodels/auth_view_model.dart';
import 'avatar_usuario.dart';
import 'pictograma_imagen.dart';

/// HU 06: cambiar la foto de perfil (elegir un animal o subir una foto).
Future<void> mostrarPerfil(BuildContext context, {bool? soloPictogramas}) {
  final soloPicto = soloPictogramas ?? context.soloPictogramas;
  return showDialog<void>(
    context: context,
    builder: (_) =>
        SoloPictogramasScope(activo: soloPicto, child: const _PerfilDialog()),
  );
}

class _PerfilDialog extends StatefulWidget {
  const _PerfilDialog();

  @override
  State<_PerfilDialog> createState() => _PerfilDialogState();
}

class _PerfilDialogState extends State<_PerfilDialog> {
  bool _guardando = false;
  String? _mensaje;
  bool _exito = false;

  Future<void> _guardar(String? url) async {
    if (url == null || url.isEmpty) {
      if (mounted) {
        setState(() {
          _mensaje = 'No se ha podido subir la imagen.';
          _exito = false;
        });
      }
      return;
    }
    final auth = context.read<AuthViewModel>();
    final usuario = auth.usuario;
    if (usuario == null) return;
    try {
      await UsuarioRepository().actualizarFotoPerfil(usuario.id, url);
      auth.actualizarFotoLocal(url); // se ve al instante en todas las vistas
      if (mounted) {
        setState(() {
          _mensaje = '¡Foto actualizada!';
          _exito = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _mensaje = 'No se pudo guardar la foto.';
          _exito = false;
        });
      }
    }
  }

  Future<void> _subirFoto() async {
    setState(() {
      _guardando = true;
      _mensaje = null;
    });
    final url = await StorageRepository().seleccionarYSubirFotoPerfil();
    // Si cancela el selector no mostramos error
    if (url == null && mounted) {
      setState(() => _guardando = false);
      return;
    }
    await _guardar(url);
    if (mounted) setState(() => _guardando = false);
  }

  Future<void> _elegirAnimal(AvatarAnimal animal) async {
    setState(() {
      _guardando = true;
      _mensaje = null;
    });
    await _guardar(animal.valor);
    if (mounted) setState(() => _guardando = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final soloPicto = context.soloPictogramas;
    final usuario = context.watch<AuthViewModel>().usuario;
    if (usuario == null) return const SizedBox.shrink();

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: soloPicto ? context.medida(560) : 560,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (soloPicto)
                Stack(
                  children: [
                    Center(
                      child: AvatarUsuario(
                        nombre: usuario.nombre,
                        fotoUrl: usuario.fotoUrl,
                        size: context.medida(150),
                      ),
                    ),
                    Positioned(
                      top: 0,
                      right: 0,
                      child: IconButton(
                        tooltip: 'Cerrar',
                        iconSize: context.medida(32),
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Icon(Icons.close, color: p.textSoft),
                      ),
                    ),
                  ],
                )
              else ...[
                Center(
                  child: AvatarUsuario(
                    nombre: usuario.nombre,
                    fotoUrl: usuario.fotoUrl,
                    size: 150,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  usuario.nombre,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: context.letra(Letra.destacado),
                    fontWeight: FontWeight.w800,
                    color: p.textDark,
                  ),
                ),
              ],
              const SizedBox(height: 20),
              if (soloPicto)
                Center(
                  child: Tooltip(
                    message: 'Elige tu animal',
                    child: Semantics(
                      header: true,
                      label: 'Elige tu animal',
                      excludeSemantics: true,
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: p.divider, width: 1.5),
                        ),
                        child: PictogramaImagen(
                          consulta: 'animales',
                          size: context.medida(54),
                          iconoReserva: Icons.pets_rounded,
                          decorativa: true,
                        ),
                      ),
                    ),
                  ),
                )
              else
                Text(
                  'Elige tu animal',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: context.letra(Letra.normal),
                    fontWeight: FontWeight.w800,
                    color: p.primary,
                  ),
                ),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final a in AvatarAnimal.todos)
                    _OpcionAnimal(
                      animal: a,
                      elegido: usuario.fotoUrl == a.valor,
                      soloPicto: soloPicto,
                      onTap: _guardando ? null : () => _elegirAnimal(a),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              if (soloPicto)
                Tooltip(
                  message: 'O sube una foto',
                  child: Semantics(
                    container: true,
                    button: true,
                    enabled: !_guardando,
                    label: 'O sube una foto',
                    excludeSemantics: true,
                    onTap: _guardando ? null : _subirFoto,
                    child: OutlinedButton(
                      onPressed: _guardando ? null : _subirFoto,
                      style: OutlinedButton.styleFrom(
                        minimumSize: Size.fromHeight(context.medida(92)),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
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
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: p.divider, width: 1.5),
                            ),
                            child: PictogramaImagen(
                              consulta: 'cámara',
                              size: context.medida(58),
                              iconoReserva: Icons.photo_camera_outlined,
                              decorativa: true,
                              opacidad: _guardando ? 0.45 : 1,
                            ),
                          ),
                          Positioned(
                            bottom: -6,
                            right: -6,
                            child: Container(
                              width: context.medida(28),
                              height: context.medida(28),
                              decoration: BoxDecoration(
                                color: p.primary,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2,
                                ),
                              ),
                              child: Icon(
                                Icons.upload_rounded,
                                size: context.medida(18),
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else
                OutlinedButton.icon(
                  onPressed: _guardando ? null : _subirFoto,
                  icon: const Icon(Icons.photo_camera_outlined, size: 30),
                  label: Text(
                    'O sube una foto',
                    style: TextStyle(
                      fontSize: context.letra(Letra.normal),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(64),
                  ),
                ),
              if (_guardando) ...[
                const SizedBox(height: 16),
                Center(
                  child: soloPicto
                      ? Semantics(
                          label: 'Guardando...',
                          liveRegion: true,
                          child: const CircularProgressIndicator(),
                        )
                      : const CircularProgressIndicator(),
                ),
              ],
              if (_mensaje != null) ...[
                const SizedBox(height: 14),
                if (soloPicto)
                  Center(
                    child: Tooltip(
                      message: _mensaje!,
                      child: Semantics(
                        liveRegion: true,
                        label: _mensaje!,
                        excludeSemantics: true,
                        child: Container(
                          width: context.medida(54),
                          height: context.medida(54),
                          decoration: BoxDecoration(
                            color: _exito ? p.greenDark : Colors.red.shade700,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2.5),
                          ),
                          child: Icon(
                            _exito
                                ? Icons.check_rounded
                                : Icons.error_outline_rounded,
                            color: Colors.white,
                            size: context.medida(32),
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  Text(
                    _mensaje!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: context.letra(Letra.normal),
                      fontWeight: FontWeight.w700,
                      color: _exito ? p.greenDark : Colors.red,
                    ),
                  ),
              ],
              const SizedBox(height: 16),
              if (soloPicto)
                Center(
                  child: Tooltip(
                    message: 'Cerrar',
                    child: Semantics(
                      container: true,
                      button: true,
                      label: 'Cerrar',
                      excludeSemantics: true,
                      onTap: () => Navigator.of(context).pop(),
                      child: FilledButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: FilledButton.styleFrom(
                          minimumSize: Size(
                            context.medida(96),
                            context.medida(54),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          size: context.medida(32),
                        ),
                      ),
                    ),
                  ),
                )
              else
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    'Cerrar',
                    style: TextStyle(fontSize: context.letra(Letra.normal)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OpcionAnimal extends StatelessWidget {
  const _OpcionAnimal({
    required this.animal,
    required this.elegido,
    required this.onTap,
    this.soloPicto = false,
  });

  final AvatarAnimal animal;
  final bool elegido;
  final VoidCallback? onTap;
  final bool soloPicto;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final size = soloPicto ? context.medida(78) : 78.0;
    final insignia = context.medida(26);

    final opcion = InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: elegido ? p.green : Colors.transparent,
            width: 4,
          ),
        ),
        child: DibujoAnimal(animal: animal, size: size),
      ),
    );

    final visual = soloPicto && elegido
        ? Stack(
            clipBehavior: Clip.none,
            children: [
              opcion,
              Positioned(
                top: 0,
                right: 0,
                child: IgnorePointer(
                  child: Container(
                    width: insignia,
                    height: insignia,
                    decoration: BoxDecoration(
                      color: p.green,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: Icon(
                      Icons.check_rounded,
                      size: insignia * 0.68,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          )
        : opcion;

    return Semantics(
      container: true,
      onTap: onTap,
      button: true,
      enabled: onTap != null,
      selected: elegido,
      label: animal.nombre,
      excludeSemantics: true,
      child: Tooltip(message: animal.nombre, child: visual),
    );
  }
}
