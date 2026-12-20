import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../models/usuario.dart';
import '../../viewmodels/agenda_view_model.dart';
import '../../viewmodels/auth_view_model.dart';
import 'avatar_usuario.dart';
import 'confirmar_salida.dart';
import 'perfil_dialog.dart';
import 'pictograma_imagen.dart';
import 'ajustes_motricidad_dialog.dart';
import 'preferencias_dialog.dart';
import '../../viewmodels/motricidad_view_model.dart';
import '../../viewmodels/theme_view_model.dart';

/// Botón de la barra superior: avatar y nombre. Al pulsarlo se abre
/// "Mi espacio", con el avatar, los colores, los datos y salir. Los avisos
/// tienen su propio botón al lado (BotonAvisos).
class BotonPerfil extends StatelessWidget {
  const BotonPerfil({super.key, required this.usuario});

  final Usuario usuario;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final soloPicto = context.soloPictogramas;
    final nombre = usuario.nombre.trim().split(' ').first;

    final boton = Semantics(
      container: true,
      onTap: () => mostrarMenuPerfil(context),
      button: true,
      label: 'Mi espacio',
      excludeSemantics: true,
      child: Material(
        color: p.tabTrack,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => mostrarMenuPerfil(context),
          child: Padding(
            padding: EdgeInsets.fromLTRB(6, 6, soloPicto ? 10 : 18, 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AvatarUsuario(
                  nombre: usuario.nombre,
                  fotoUrl: usuario.fotoUrl,
                  size: context.medida(52),
                ),
                if (!soloPicto) ...[
                  const SizedBox(width: 10),
                  Text(
                    nombre,
                    style: TextStyle(
                      fontSize: context.letra(Letra.normal),
                      fontWeight: FontWeight.w800,
                      color: p.textDark,
                    ),
                  ),
                ],
                const SizedBox(width: 4),
                Icon(
                  Icons.expand_more,
                  color: p.textSoft,
                  size: context.medida(28),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (soloPicto) {
      return Tooltip(message: 'Mi espacio', child: boton);
    }
    return boton;
  }
}

/// "Mi espacio": todas las opciones personales en un mismo sitio.
Future<void> mostrarMenuPerfil(BuildContext context) {
  // El diálogo no ve los providers de la agenda, así que se le pasa a mano
  final agenda = context.read<AgendaViewModel?>();
  final soloPicto = context.soloPictogramas;
  return showDialog<void>(
    context: context,
    builder: (_) => SoloPictogramasScope(
      activo: soloPicto,
      child: agenda == null
          ? const _MenuPerfil()
          : ChangeNotifierProvider.value(
              value: agenda,
              child: const _MenuPerfil(),
            ),
    ),
  );
}

class _MenuPerfil extends StatelessWidget {
  const _MenuPerfil();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final soloPicto = context.soloPictogramas;
    final usuario = context.watch<AuthViewModel>().usuario;
    if (usuario == null) return const SizedBox.shrink();
    final esAlumno = usuario.tieneAgenda;
    final agenda = context.watch<AgendaViewModel?>();

    // Cierra este menú y abre la opción elegida
    void abrir(Future<void> Function(BuildContext) accion) {
      final ctx = Navigator.of(context).context;
      Navigator.of(context).pop();
      accion(ctx);
    }

    final opciones = <_Opcion>[
      _Opcion(
        icono: Icons.face_retouching_natural,
        pictograma: 'foto de perfil',
        texto: 'Mi avatar',
        color: const Color(0xFFFFE0B2),
        onTap: () => abrir(mostrarPerfil),
      ),
      if (esAlumno && agenda != null)
        _Opcion(
          // El dibujo hace de interruptor: encendido o apagado
          icono: agenda.vistaSemanalHabilitada
              ? Icons.toggle_on
              : Icons.toggle_off_outlined,
          pictograma: 'semana',
          activa: agenda.vistaSemanalHabilitada,
          texto: 'Semana',
          color: agenda.vistaSemanalHabilitada
              ? const Color(0xFFB3E5FC)
              : const Color(0xFFE0E0E0),
          onTap: () => agenda.cambiarVistaSemanalHabilitada(
            !agenda.vistaSemanalHabilitada,
          ),
        ),
      if (esAlumno)
        _Opcion(
          icono: Icons.accessibility_new_rounded,
          pictograma: 'pulsador',
          texto: 'Pulsador',
          color: const Color(0xFFB2DFDB),
          onTap: () => abrir(
            (c) => mostrarAjustesMotricidad(
              c,
              titulo: 'Pulsador',
              inicial: c.read<MotricidadViewModel>().ajustes,
              soloBarrido: true,
              onGuardar: (a) =>
                  c.read<MotricidadViewModel>().guardar(usuario.id, a),
            ),
          ),
        ),
      // Letra, botones y colores. El profesor puede quitárselo al alumno
      if (!esAlumno || usuario.tienePermiso(PermisoUsuario.personalizarAgenda))
        _Opcion(
          icono: Icons.tune_rounded,
          pictograma: 'preferir',
          texto: 'Preferencias',
          color: const Color(0xFFE1BEE7),
          onTap: () => abrir((c) {
            final tema = c.read<ThemeViewModel>();
            final movimiento = c.read<MotricidadViewModel>();
            return mostrarPreferencias(
              c,
              titulo: 'Mis preferencias',
              letra: tema.letra,
              botones: movimiento.ajustes,
              tema: tema.temaActual,
              altoContraste: tema.altoContraste,
              onLetra: (l) async {
                await tema.cambiarLetra(l);
                return true;
              },
              onBotones: (b) => movimiento.guardar(usuario.id, b),
              onColores: (t, contraste) async {
                tema.toggleAltoContraste(contraste);
                tema.cambiarTema(t);
                return true;
              },
              usaLoginPictogramas: usuario.usaLoginPictogramas,
            );
          }),
        ),
      _Opcion(
        icono: Icons.badge_outlined,
        pictograma: 'datos personales',
        texto: 'Mis datos',
        color: const Color(0xFFC8E6C9),
        onTap: () => abrir(
          (c) => mostrarMisDatos(c, soloPictogramas: soloPicto),
        ),
      ),
      _Opcion(
        icono: Icons.logout,
        pictograma: 'salir',
        texto: 'Salir',
        color: const Color(0xFFFFCDD2),
        onTap: () => abrir(confirmarCerrarSesion),
      ),
    ];

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: context.medida(720)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  AvatarUsuario(
                    nombre: usuario.nombre,
                    fotoUrl: usuario.fotoUrl,
                    size: context.medida(84),
                  ),
                  if (soloPicto)
                    const Spacer()
                  else ...[
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Mi espacio',
                            style: TextStyle(
                              fontSize: context.letra(Letra.detalle),
                              color: p.textSoft,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            usuario.nombre,
                            style: TextStyle(
                              fontSize: context.letra(Letra.destacado),
                              fontWeight: FontWeight.w800,
                              color: p.textDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  IconButton(
                    tooltip: 'Cerrar',
                    iconSize: context.medida(36),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close, color: p.textSoft),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 14,
                runSpacing: 14,
                children: [for (final o in opciones) _BotonOpcion(opcion: o)],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Opcion {
  const _Opcion({
    required this.icono,
    this.pictograma,
    this.activa,
    required this.texto,
    required this.color,
    required this.onTap,
  });

  final IconData icono;
  final String? pictograma;

  /// Solo para opciones tipo interruptor (como «Semana»).
  final bool? activa;
  final String texto;
  final Color color;
  final VoidCallback onTap;
}

/// Botón grande y cuadrado: dibujo arriba, palabra debajo (o solo pictograma).
class _BotonOpcion extends StatelessWidget {
  const _BotonOpcion({required this.opcion});

  final _Opcion opcion;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final soloPicto = context.soloPictogramas;
    final lado = context.medida(150);
    final etiqueta = opcion.activa == null
        ? opcion.texto
        : '${opcion.texto}, ${opcion.activa! ? 'activada' : 'desactivada'}';

    final usarPicto = soloPicto && opcion.pictograma != null;
    final cuadro = lado * 0.78;
    Widget visual = usarPicto
        ? Container(
            width: cuadro,
            height: cuadro,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: opcion.color,
              borderRadius: BorderRadius.circular(18),
            ),
            child: PictogramaImagen(
              consulta: opcion.pictograma,
              size: lado * 0.62,
              iconoReserva: opcion.icono,
              decorativa: true,
              opacidad: opcion.activa == false ? 0.5 : 1,
            ),
          )
        : Container(
            width: lado * (soloPicto ? 0.68 : 0.5),
            height: lado * (soloPicto ? 0.68 : 0.5),
            decoration: BoxDecoration(
              color: opcion.color,
              shape: BoxShape.circle,
            ),
            child: Icon(
              opcion.icono,
              size: lado * (soloPicto ? 0.38 : 0.28),
              color: Colors.black87,
            ),
          );

    if (soloPicto && opcion.activa != null) {
      final insignia = lado * 0.22;
      visual = Stack(
        children: [
          visual,
          Positioned(
            top: 2,
            right: 2,
            child: Container(
              width: insignia,
              height: insignia,
              decoration: BoxDecoration(
                color: opcion.activa! ? p.green : Colors.grey.shade700,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: Icon(
                opcion.activa! ? Icons.check_rounded : Icons.close_rounded,
                size: insignia * 0.68,
                color: Colors.white,
              ),
            ),
          ),
        ],
      );
    }

    final boton = Semantics(
      container: true,
      onTap: opcion.onTap,
      button: true,
      toggled: opcion.activa,
      label: etiqueta,
      excludeSemantics: true,
      child: Material(
        color: p.cardTint,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: soloPicto && opcion.activa != null
              ? BorderSide(
                  color: opcion.activa! ? p.green : p.divider,
                  width: opcion.activa! ? 3.5 : 1.5,
                )
              : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: opcion.onTap,
          child: SizedBox(
            width: lado,
            height: lado,
            child: Padding(
              padding: const EdgeInsets.all(8),
              // Con letra muy grande el contenido se encoge para caber
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    visual,
                    if (!soloPicto) ...[
                      const SizedBox(height: 10),
                      Text(
                        opcion.texto,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: context.letra(Letra.normal),
                          fontWeight: FontWeight.w800,
                          color: p.textDark,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (soloPicto) {
      return Tooltip(message: opcion.texto, child: boton);
    }
    return boton;
  }
}

/// "Mis datos": información básica del usuario, solo para ver.
Future<void> mostrarMisDatos(BuildContext context, {bool? soloPictogramas}) {
  final usuario = context.read<AuthViewModel>().usuario;
  if (usuario == null) return Future.value();
  final p = context.palette;
  final soloPicto = soloPictogramas ?? context.soloPictogramas;
  final nac = usuario.fechaNacimiento;

  final filas = <(IconData, String, String, String)>[
    (Icons.person_outline, 'nombre', 'Me llamo', usuario.nombre),
    (
      Icons.account_circle_outlined,
      'usuario',
      'Mi usuario',
      usuario.nombreUsuario,
    ),
    if (nac != null)
      (
        Icons.cake_outlined,
        'cumpleaños',
        'Mi cumpleaños',
        '${nac.day}/${nac.month}/${nac.year}',
      ),
    if ((usuario.telefonoContacto ?? '').isNotEmpty)
      (
        Icons.phone_outlined,
        'teléfono',
        'Teléfono de casa',
        usuario.telefonoContacto!,
      ),
    if ((usuario.email ?? '').isNotEmpty)
      (Icons.mail_outline, 'correo', 'Correo', usuario.email!),
  ];

  return showDialog<void>(
    context: context,
    builder: (ctx) => SoloPictogramasScope(
      activo: soloPicto,
      child: soloPicto
          ? AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              title: Row(
                children: [
                  Tooltip(
                    message: 'Mis datos',
                    child: Semantics(
                      header: true,
                      label: 'Mis datos',
                      excludeSemantics: true,
                      child: PictogramaImagen(
                        consulta: 'datos personales',
                        size: ctx.medida(48),
                        iconoReserva: Icons.badge_outlined,
                        decorativa: true,
                      ),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Cerrar',
                    iconSize: ctx.medida(32),
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: Icon(Icons.close, color: p.textSoft),
                  ),
                ],
              ),
              content: SizedBox(
                width: ctx.medida(520),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final (icono, pictograma, etiqueta, valor) in filas)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Tooltip(
                            message: etiqueta,
                            child: Semantics(
                              container: true,
                              label: '$etiqueta: $valor',
                              excludeSemantics: true,
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: p.divider,
                                        width: 1.5,
                                      ),
                                    ),
                                    child: PictogramaImagen(
                                      consulta: pictograma,
                                      size: ctx.medida(52),
                                      iconoReserva: icono,
                                      decorativa: true,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Text(
                                      valor,
                                      style: TextStyle(
                                        fontSize: ctx.letra(Letra.normal),
                                        fontWeight: FontWeight.w800,
                                        color: p.textDark,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              actions: [
                Tooltip(
                  message: 'Vale',
                  child: Semantics(
                    container: true,
                    button: true,
                    label: 'Vale',
                    excludeSemantics: true,
                    onTap: () => Navigator.of(ctx).pop(),
                    child: FilledButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      style: FilledButton.styleFrom(
                        minimumSize: Size(ctx.medida(96), ctx.medida(54)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Icon(Icons.check_rounded, size: ctx.medida(32)),
                    ),
                  ),
                ),
              ],
            )
          : AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              title: Row(
                children: [
                  Icon(
                    Icons.badge_outlined,
                    color: p.primary,
                    size: ctx.medida(36),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Mis datos',
                    style: TextStyle(
                      fontSize: ctx.letra(Letra.destacado),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: ctx.medida(520),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (icono, _, etiqueta, valor) in filas)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            Icon(icono, color: p.primary, size: ctx.medida(30)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    etiqueta,
                                    style: TextStyle(
                                      fontSize: ctx.letra(Letra.detalle),
                                      color: p.textSoft,
                                    ),
                                  ),
                                  Text(
                                    valor,
                                    style: TextStyle(
                                      fontSize: ctx.letra(Letra.normal),
                                      fontWeight: FontWeight.w800,
                                      color: p.textDark,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              actions: [
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: Text(
                    'Vale',
                    style: TextStyle(fontSize: ctx.letra(Letra.normal)),
                  ),
                ),
              ],
            ),
    ),
  );
}