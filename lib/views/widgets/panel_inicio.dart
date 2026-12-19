import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../models/usuario.dart';
import 'avatar_usuario.dart';
import 'insignia_contador.dart';
import 'perfil_dialog.dart';

/// Piezas comunes de los paneles de inicio (profesorado y familias).

/// Tarjetas en 1, 2 o 3 columnas según el ancho.
class CuadriculaAccesos extends StatelessWidget {
  const CuadriculaAccesos({super.key, required this.accesos});

  final List<AccesoPanel> accesos;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        const hueco = 14.0;
        final columnas = c.maxWidth >= 760 ? 3 : (c.maxWidth >= 480 ? 2 : 1);
        final ancho = (c.maxWidth - hueco * (columnas - 1)) / columnas;
        return Wrap(
          spacing: hueco,
          runSpacing: hueco,
          children: [
            for (final a in accesos)
              SizedBox(
                width: ancho,
                height: context.medida(96),
                child: TarjetaAcceso(acceso: a),
              ),
          ],
        );
      },
    );
  }
}

/// Datos de una tarjeta del panel de inicio: solo el nombre de la opción,
/// como los botones de la agenda del alumno.
class AccesoPanel {
  const AccesoPanel({
    required this.titulo,
    required this.onTap,
    this.destacada = false,
    this.insignia,
    this.etiquetaInsignia = 'sin leer',
    this.envolver,
  });

  final String titulo;
  final VoidCallback onTap;
  final bool destacada;
  final Stream<int> Function()? insignia;
  final String etiquetaInsignia;

  /// Para poner encima de la tarjeta otro aviso (p. ej. avisos sin leer).
  final Widget Function(Widget tarjeta)? envolver;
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

class TarjetaAcceso extends StatelessWidget {
  const TarjetaAcceso({super.key, required this.acceso});

  final AccesoPanel acceso;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    // Igual que los botones de la agenda del alumno: fondo suave, esquinas
    // redondeadas y el nombre en grande y centrado
    final tarjeta = Material(
      color: acceso.destacada ? p.primary : p.badge,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: acceso.onTap,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(
              acceso.titulo,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: context.letra(Letra.normal),
                height: 1.15,
                fontWeight: FontWeight.w800,
                color: acceso.destacada ? Colors.white : p.textDark,
              ),
            ),
          ),
        ),
      ),
    );

    final crear = acceso.insignia;
    Widget resultado = crear == null
        ? tarjeta
        : InsigniaContador(
            crear: crear,
            etiqueta: acceso.etiquetaInsignia,
            child: tarjeta,
          );
    final envolver = acceso.envolver;
    if (envolver != null) {
      resultado = envolver(resultado);
    }
    return resultado;
  }
}
