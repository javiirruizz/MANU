import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart'; // Importante
import '../../core/tamanos.dart';
import '../../data/audio_service.dart';
import '../../data/menu_repository.dart';
import '../../models/menu.dart';
import 'barra_fecha.dart';
import 'pictograma_imagen.dart';
import 'tarjeta_seccion.dart';

/// Menú del comedor: tiempo real con Firestore y pictogramas.
/// El menú de hoy ocupa todo el hueco disponible (sin scroll); el semanal
/// se abre en una ventana aparte.
class SeccionMenu extends StatefulWidget {
  const SeccionMenu({
    super.key,
    this.comedorId = 'comedor_principal',
    this.repository,
    this.audioService,
  });

  final String comedorId;

  /// Solo para pruebas: fuente de menús alternativa.
  final MenuRepository? repository;
  final AudioService? audioService;

  @override
  State<SeccionMenu> createState() => _SeccionMenuState();
}

class _SeccionMenuState extends State<SeccionMenu> {
  late final _repo = widget.repository ?? MenuRepository();
  late final Stream<Menu?> _hoy = _repo.watchMenuDeHoy(widget.comedorId);
  AudioService? _audioOwned;

  AudioService get _audio =>
      widget.audioService ?? (_audioOwned ??= AudioService());

  @override
  void dispose() {
    _audioOwned?.detenerTodo();
    super.dispose();
  }

  void _verSemana() {
    final soloPicto = context.soloPictogramas;
    showDialog<void>(
      context: context,
      builder: (_) => SoloPictogramasScope(
        activo: soloPicto,
        child: _MenuSemanaDialog(
          repo: _repo,
          comedorId: widget.comedorId,
          audio: _audio,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final soloPicto = context.soloPictogramas;
    return TarjetaSeccion(
      icon: Icons.restaurant,
      title: soloPicto ? '' : 'MENÚ',
      badge: soloPicto ? null : 'Hoy',
      accion: soloPicto
          ? IconButton(
              tooltip: 'Semana',
              iconSize: context.medida(28),
              onPressed: _verSemana,
              icon: Icon(Icons.calendar_view_week, color: p.primary),
            )
          : TextButton.icon(
              onPressed: _verSemana,
              icon: Icon(
                Icons.calendar_view_week,
                size: context.medida(26),
                color: p.primary,
              ),
              label: Text(
                'Semana',
                style: TextStyle(
                  fontSize: context.letra(Letra.detalle),
                  fontWeight: FontWeight.w700,
                  color: p.primary,
                ),
              ),
            ),
      child: StreamBuilder<Menu?>(
        stream: _hoy,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final menu = snapshot.data;
          if (menu == null) {
            if (soloPicto) {
              return Center(
                child: Semantics(
                  label: 'Hoy no hay menú publicado.',
                  child: Icon(
                    Icons.no_meals_outlined,
                    size: context.medida(72),
                    color: p.textSoft,
                  ),
                ),
              );
            }
            return Center(
              child: Text(
                'Hoy no hay menú publicado.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: context.letra(Letra.normal),
                  color: p.textSoft,
                ),
              ),
            );
          }
          final items = _platos(menu);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const SizedBox(height: 8),
                Expanded(
                  child: _MealTile(
                    label: items[i].label,
                    categoriaPictograma: items[i].categoria,
                    plato: items[i].plato,
                    iconoReserva: items[i].icon,
                    onEscuchar: soloPicto
                        ? () => _audio.leerTexto(
                            '${items[i].label}: ${items[i].plato.nombre}',
                          )
                        : null,
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

typedef _CategoriaPlato = ({String label, String consulta, IconData icono});

const List<_CategoriaPlato> _categoriasPlato = [
  (label: '1º PLATO', consulta: 'primer plato', icono: Icons.soup_kitchen),
  (label: '2º PLATO', consulta: 'segundo plato', icono: Icons.dinner_dining),
  (label: 'POSTRE', consulta: 'postre', icono: Icons.icecream),
];

typedef _Plato = ({
  String label,
  String categoria,
  PlatoMenu plato,
  IconData icon,
});

List<_Plato> _platos(Menu menu) => [
  (
    label: '1º PLATO',
    categoria: 'primer plato',
    plato: menu.primerPlato,
    icon: Icons.soup_kitchen,
  ),
  (
    label: '2º PLATO',
    categoria: 'segundo plato',
    plato: menu.segundoPlato,
    icon: Icons.dinner_dining,
  ),
  (
    label: 'POSTRE',
    categoria: 'postre',
    plato: menu.postre,
    icon: Icons.icecream,
  ),
].where((item) => item.plato.nombre.isNotEmpty).toList();

/// Un plato: pictograma grande y nombre. Se adapta al alto que le toque.
class _MealTile extends StatelessWidget {
  const _MealTile({
    required this.label,
    required this.categoriaPictograma,
    required this.plato,
    required this.iconoReserva,
    this.onEscuchar,
  });

  final String label;
  final String categoriaPictograma;
  final PlatoMenu plato;
  final IconData iconoReserva;
  final VoidCallback? onEscuchar;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final soloPicto = context.soloPictogramas;
    final tieneUrlManual =
        plato.pictogramaUrl != null && plato.pictogramaUrl!.isNotEmpty;

    return Semantics(
      label: '$label: ${plato.nombre}',
      excludeSemantics: !soloPicto,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: p.cardTint,
          borderRadius: BorderRadius.circular(14),
        ),
        child: LayoutBuilder(
          builder: (context, c) {
            // El pictograma ocupa el alto de la tarjeta (con un tope)
            final lado = c.maxHeight.clamp(40.0, context.medida(130));
            final picto = tieneUrlManual
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    // El nombre del plato ya va escrito al lado
                    child: ExcludeSemantics(
                      child: Image.network(
                        plato.pictogramaUrl!,
                        width: lado,
                        height: lado,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => PictogramaImagen(
                          consulta: plato.nombre,
                          size: lado,
                          iconoReserva: iconoReserva,
                        ),
                      ),
                    ),
                  )
                : PictogramaImagen(
                    consulta: plato.nombre,
                    size: lado,
                    iconoReserva: iconoReserva,
                    decorativa: soloPicto,
                  );

            if (soloPicto) {
              final catSize = (lado * 0.72).clamp(40.0, 76.0);
              return Row(
                children: [
                  PictogramaImagen(
                    consulta: categoriaPictograma,
                    size: catSize,
                    iconoReserva: iconoReserva,
                    decorativa: true,
                  ),
                  Expanded(child: Center(child: picto)),
                  if (onEscuchar != null)
                    Semantics(
                      container: true,
                      button: true,
                      onTap: onEscuchar,
                      label: 'Escuchar $label: ${plato.nombre}',
                      excludeSemantics: true,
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
                ],
              );
            }

            return Row(
              children: [
                picto,
                const SizedBox(width: 12),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: (c.maxWidth - lado - 12).clamp(40, 2000),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            label,
                            style: TextStyle(
                              fontSize: context.letra(Letra.detalle),
                              fontWeight: FontWeight.w800,
                              color: p.primary,
                            ),
                          ),
                          Text(
                            plato.nombre,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: context.letra(Letra.normal),
                              color: p.textDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Menú de la semana en una ventana: columna fija de categorías (1º, 2º,
/// postre) y un día por columna (L-V).
class _MenuSemanaDialog extends StatelessWidget {
  const _MenuSemanaDialog({
    required this.repo,
    required this.comedorId,
    this.audio,
  });

  final MenuRepository repo;
  final String comedorId;
  final AudioService? audio;

  static const _nombresDias = [
    'Lunes',
    'Martes',
    'Miércoles',
    'Jueves',
    'Viernes',
    'Sábado',
    'Domingo',
  ];
  static const _iniciales = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final soloPicto = context.soloPictogramas;
    final hoy = DateTime.now();
    final lunes = DateTime(hoy.year, hoy.month, hoy.day - (hoy.weekday - 1));
    final tam = MediaQuery.sizeOf(context);
    final altoCabecera = context.medida(54);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: SizedBox(
        width: tam.width * 0.9,
        height: tam.height * 0.85,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (soloPicto) ...[
                    PictogramaImagen(
                      consulta: 'comedor',
                      size: context.medida(48),
                      iconoReserva: Icons.restaurant,
                      decorativa: true,
                    ),
                    const Spacer(),
                    Tooltip(
                      message: 'Cerrar',
                      child: Semantics(
                        container: true,
                        button: true,
                        onTap: () => Navigator.of(context).pop(),
                        label: 'Cerrar',
                        excludeSemantics: true,
                        child: FilledButton(
                          onPressed: () => Navigator.of(context).pop(),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(56, 52),
                          ),
                          child: const Icon(Icons.close, size: 28),
                        ),
                      ),
                    ),
                  ] else ...[
                    Icon(
                      Icons.restaurant,
                      color: p.primary,
                      size: context.medida(34),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Menú de la semana',
                        style: TextStyle(
                          fontSize: context.letra(Letra.destacado),
                          fontWeight: FontWeight.w800,
                          color: p.textDark,
                        ),
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                      label: Text(
                        'Cerrar',
                        style: TextStyle(fontSize: context.letra(Letra.normal)),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              Expanded(
                child: StreamBuilder<List<Menu>>(
                  stream: repo.watchMenusSemana(comedorId, lunes),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final porDia = {
                      for (final m in snapshot.data ?? const <Menu>[])
                        m.fecha.weekday: m,
                    };
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          width: context.medida(96),
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                SizedBox(height: altoCabecera + 8),
                                for (final cat in _categoriasPlato)
                                  Expanded(
                                    child: _CategoriaColumna(
                                      categoria: cat,
                                      soloPicto: soloPicto,
                                      audio: audio,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        for (var d = 1; d <= 5; d++) ...[
                          const SizedBox(width: 10),
                          Expanded(
                            child: _DiaSemana(
                              diaSemana: d,
                              inicial: _iniciales[d - 1],
                              diaNumero: DateTime(
                                lunes.year,
                                lunes.month,
                                lunes.day + d - 1,
                              ).day,
                              titulo:
                                  '${_nombresDias[d - 1]} ${DateTime(lunes.year, lunes.month, lunes.day + d - 1).day}',
                              esHoy: d == hoy.weekday,
                              altoCabecera: altoCabecera,
                              menu: porDia[d],
                              audio: audio,
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoriaColumna extends StatelessWidget {
  const _CategoriaColumna({
    required this.categoria,
    required this.soloPicto,
    required this.audio,
  });

  final _CategoriaPlato categoria;
  final bool soloPicto;
  final AudioService? audio;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final onLeer = soloPicto && audio != null
        ? () => audio!.leerTexto(categoria.label)
        : null;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Semantics(
        container: true,
        button: onLeer != null,
        onTap: onLeer,
        label: categoria.label,
        excludeSemantics: true,
        child: Material(
          color: p.badge,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onLeer,
            child: LayoutBuilder(
              builder: (context, c) {
                final lado = soloPicto
                    ? math
                          .min(c.maxWidth - 12, c.maxHeight - 12)
                          .clamp(32.0, context.medida(96))
                    : (c.maxHeight - 26).clamp(28.0, context.medida(76));
                return Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    PictogramaImagen(
                      consulta: categoria.consulta,
                      size: lado,
                      iconoReserva: categoria.icono,
                      decorativa: true,
                    ),
                    if (!soloPicto) ...[
                      const SizedBox(height: 2),
                      Text(
                        categoria.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: context.letra(Letra.detalle) * 0.72,
                          fontWeight: FontWeight.w800,
                          color: p.primary,
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _DiaSemana extends StatelessWidget {
  const _DiaSemana({
    required this.diaSemana,
    required this.inicial,
    required this.diaNumero,
    required this.titulo,
    required this.esHoy,
    required this.altoCabecera,
    required this.menu,
    required this.audio,
  });

  final int diaSemana;
  final String inicial;
  final int diaNumero;
  final String titulo;
  final bool esHoy;
  final double altoCabecera;
  final Menu? menu;
  final AudioService? audio;

  PlatoMenu? _platoDe(Menu? m, int index) {
    if (m == null) return null;
    return switch (index) {
      0 => m.primerPlato,
      1 => m.segundoPlato,
      _ => m.postre,
    };
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final soloPicto = context.soloPictogramas;
    final m = menu;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: esHoy ? p.cardTint : p.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: esHoy ? p.primary : p.divider,
          width: esHoy ? 3 : 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: altoCabecera,
            child: soloPicto
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CeldaDiaEbo(
                          diaSemana: diaSemana,
                          letra: inicial,
                          esHoy: esHoy,
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: p.primary, width: 1.5),
                          ),
                          child: Text(
                            '$diaNumero',
                            style: TextStyle(
                              fontSize: context.letra(Letra.normal) * 0.85,
                              fontWeight: FontWeight.w900,
                              color: p.textDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        titulo,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: context.letra(Letra.normal),
                          fontWeight: FontWeight.w800,
                          color: p.primary,
                        ),
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < _categoriasPlato.length; i++)
            Expanded(
              child: _celdaPlato(
                context,
                _categoriasPlato[i],
                _platoDe(m, i),
                soloPicto,
              ),
            ),
        ],
      ),
    );
  }

  Widget _celdaPlato(
    BuildContext context,
    _CategoriaPlato cat,
    PlatoMenu? plato,
    bool soloPicto,
  ) {
    final p = context.palette;
    if (plato == null || plato.nombre.isEmpty) {
      return Center(
        child: Icon(Icons.remove_rounded, color: p.divider, size: 22),
      );
    }

    final tieneUrlManual =
        plato.pictogramaUrl != null && plato.pictogramaUrl!.isNotEmpty;

    Widget imagen(double lado) {
      if (tieneUrlManual) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: ExcludeSemantics(
            child: Image.network(
              plato.pictogramaUrl!,
              width: lado,
              height: lado,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => PictogramaImagen(
                consulta: plato.nombre,
                size: lado,
                iconoReserva: cat.icono,
                decorativa: soloPicto,
              ),
            ),
          ),
        );
      }
      return PictogramaImagen(
        consulta: plato.nombre,
        size: lado,
        iconoReserva: cat.icono,
        decorativa: soloPicto,
      );
    }

    if (soloPicto) {
      final lectura = '$titulo, ${cat.label}: ${plato.nombre}';
      final onLeer = audio != null ? () => audio!.leerTexto(lectura) : null;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Semantics(
          container: true,
          button: onLeer != null,
          onTap: onLeer,
          label: lectura,
          excludeSemantics: true,
          child: Material(
            color: p.surface,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onLeer,
              child: LayoutBuilder(
                builder: (context, c) {
                  final lado = math
                      .min(c.maxWidth - 10, c.maxHeight - 10)
                      .clamp(28.0, context.medida(115));
                  return Center(child: imagen(lado));
                },
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: LayoutBuilder(
        builder: (context, c) {
          final lado = (c.maxHeight - context.letra(Letra.detalle) * 3.0 - 8)
              .clamp(24.0, context.medida(105));
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              imagen(lado),
              const SizedBox(height: 4),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: c.maxWidth,
                    child: Text(
                      plato.nombre,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: context.letra(Letra.detalle),
                        fontWeight: FontWeight.w700,
                        color: p.textDark,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Ventana con el menú de hoy (y desde ahí, el de la semana).
Future<void> mostrarMenuComedor(BuildContext context) {
  final tam = MediaQuery.sizeOf(context);
  final soloPicto = context.soloPictogramas;
  return showDialog<void>(
    context: context,
    builder: (ctx) => SoloPictogramasScope(
      activo: soloPicto,
      child: Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: SizedBox(
          width: (tam.width * 0.5).clamp(420.0, 900.0),
          height: tam.height * 0.8,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Expanded(child: SeccionMenu()),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: soloPicto
                    ? Tooltip(
                        message: 'Cerrar',
                        child: Semantics(
                          container: true,
                          button: true,
                          onTap: () => Navigator.of(ctx).pop(),
                          label: 'Cerrar',
                          excludeSemantics: true,
                          child: FilledButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            style: FilledButton.styleFrom(
                              minimumSize: Size.fromHeight(ctx.medida(60)),
                            ),
                            child: const Icon(Icons.close, size: 30),
                          ),
                        ),
                      )
                    : FilledButton.icon(
                        onPressed: () => Navigator.of(ctx).pop(),
                        icon: const Icon(Icons.close),
                        label: Text(
                          'Cerrar',
                          style: TextStyle(fontSize: ctx.letra(Letra.normal)),
                        ),
                        style: FilledButton.styleFrom(
                          minimumSize: Size.fromHeight(ctx.medida(60)),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
