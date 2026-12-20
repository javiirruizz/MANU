import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../models/usuario.dart';
import 'avatar_usuario.dart';
import 'insignia_contador.dart';
import 'perfil_dialog.dart';

/// Piezas comunes de los paneles de inicio (profesorado y familias).

/// Opciones del panel en una lista hacia abajo, agrupadas por secciones,
/// como los ajustes del móvil: cada sección es un bloque blanco con su
/// título encima y una fila por opción.
class ListaAccesos extends StatelessWidget {
  const ListaAccesos({super.key, required this.accesos, this.orden = const []});

  final List<AccesoPanel> accesos;

  /// Orden de las secciones; las que no estén aquí van al final.
  final List<String> orden;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    // Secciones en el orden en que aparece su primera opción
    final secciones = <String, List<AccesoPanel>>{};
    for (final a in accesos) {
      secciones.putIfAbsent(a.seccion, () => []).add(a);
    }
    int pos(String s) {
      final i = orden.indexOf(s);
      return i < 0 ? orden.length : i;
    }

    final ordenadas = secciones.entries.toList()
      ..sort((a, b) => pos(a.key).compareTo(pos(b.key)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final s in ordenadas) ...[
          if (s.key.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 20, 12, 8),
              child: Text(
                s.key.toUpperCase(),
                style: TextStyle(
                  fontSize: context.letra(Letra.detalle) * 0.8,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: p.textSoft,
                ),
              ),
            ),
          Material(
            color: p.surface,
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < s.value.length; i++) ...[
                  if (i > 0) Divider(height: 1, indent: 56, color: p.divider),
                  TarjetaAcceso(acceso: s.value[i]),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Datos de una opción del panel de inicio.
class AccesoPanel {
  const AccesoPanel({
    required this.titulo,
    required this.onTap,
    this.icono,
    this.seccion = '',
    this.insignia,
    this.etiquetaInsignia = 'sin leer',
    this.envolver,
  });

  final String titulo;
  final VoidCallback onTap;

  /// Icono pequeño a la izquierda del nombre.
  final IconData? icono;

  /// Título de la sección en la que va (p. ej. "Alumnos").
  final String seccion;
  final Stream<int> Function()? insignia;
  final String etiquetaInsignia;

  /// Para poner otro aviso junto a la flecha (p. ej. avisos sin leer).
  final Widget Function(Widget flecha)? envolver;
}

/// Arriba del panel: avatar (se pulsa para cambiar la foto), saludo y rol.
class CabeceraPanel extends StatelessWidget {
  const CabeceraPanel({super.key, required this.user, required this.etiqueta});

  final Usuario user;
  final String etiqueta;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          InkWell(
            customBorder: const CircleBorder(),
            onTap: () => mostrarPerfil(context),
            child: AvatarUsuario(
              nombre: user.nombre,
              fotoUrl: user.fotoUrl,
              size: 80,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hola, ${user.nombre}',
                  style: TextStyle(
                    fontSize: context.letra(Letra.titulo),
                    fontWeight: FontWeight.w800,
                    color: p.textDark,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: p.badge,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    etiqueta,
                    style: TextStyle(
                      fontSize: context.letra(Letra.detalle),
                      fontWeight: FontWeight.w800,
                      color: p.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Una fila de la lista: icono pequeño, nombre y flecha. Si hay avisos sin
/// leer, el número sale junto a la flecha.
class TarjetaAcceso extends StatelessWidget {
  const TarjetaAcceso({super.key, required this.acceso});

  final AccesoPanel acceso;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final colorIcono = AppTheme.colorLegible(p.primary, [p.surface]);

    Widget flecha = SizedBox(
      width: 32,
      height: 32,
      child: Icon(Icons.chevron_right, color: p.textSoft),
    );
    final crear = acceso.insignia;
    if (crear != null) {
      flecha = InsigniaContador(
        crear: crear,
        etiqueta: acceso.etiquetaInsignia,
        child: flecha,
      );
    }
    final envolver = acceso.envolver;
    if (envolver != null) flecha = envolver(flecha);

    return InkWell(
      onTap: acceso.onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: context.medida(64)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              SizedBox(
                width: 28,
                child: acceso.icono == null
                    ? null
                    : Icon(acceso.icono, size: 22, color: colorIcono),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  acceso.titulo,
                  style: TextStyle(
                    fontSize: context.letra(Letra.normal),
                    fontWeight: FontWeight.w700,
                    color: p.textDark,
                  ),
                ),
              ),
              flecha,
            ],
          ),
        ),
      ),
    );
  }
}
