import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/app_theme.dart'; // Importante
import '../../core/tamanos.dart';
import '../../models/orientacion_dia.dart';
import '../../viewmodels/agenda_view_model.dart';
import 'pictograma_imagen.dart';
import 'selector_franja.dart';

/// La fecha de hoy en un solo recuadro con su pictograma, o la tira visual
/// de día, estación y tiempo en modo «Solo pictogramas».
class DateBar extends StatelessWidget {
  const DateBar({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AgendaViewModel>();
    final picto = context.medida(60);
    final soloPicto = context.soloPictogramas;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: context.palette.surface, // Cambio dinámico
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: soloPicto
                  ? _TiraSoloPictogramas(vm: vm, picto: picto)
                  : _Bloque(
                      picto: PictogramaImagen(
                        consulta: 'calendario',
                        size: picto,
                        iconoReserva: Icons.calendar_month,
                      ),
                      titulo:
                          '${vm.weekdayName} ${vm.dayNumber} de ${vm.monthName.toLowerCase()}',
                    ),
            ),
          ),
          if (vm.tiempoLibreHabilitado) ...[
            const SizedBox(width: 16),
            SelectorFranja(vm: vm),
          ],
        ],
      ),
    );
  }
}

class _TiraSoloPictogramas extends StatelessWidget {
  const _TiraSoloPictogramas({required this.vm, required this.picto});

  final AgendaViewModel vm;
  final double picto;

  static const _iniciales = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final estacion = vm.estacionActual;
    final fechaLabel = 'Hoy es ${vm.weekdayName} ${vm.dayNumber} de ${vm.monthName}';

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          container: true,
          button: true,
          onTap: () => vm.readAloud(fechaLabel),
          label: fechaLabel,
          excludeSemantics: true,
          child: Material(
            color: p.acentos.isEmpty ? p.chip : p.acento(0),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => vm.readAloud(fechaLabel),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < _iniciales.length; i++) ...[
                        if (i > 0) const SizedBox(width: 4),
                        CeldaDiaEbo(
                          diaSemana: i + 1,
                          letra: _iniciales[i],
                          esHoy: vm.weekdayNumber == i + 1,
                        ),
                      ],
                      const SizedBox(width: 10),
                      Container(
                        constraints: const BoxConstraints(
                          minWidth: 42,
                          minHeight: 40,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: p.primary, width: 2),
                        ),
                        child: Text(
                          '${vm.dayNumber}',
                          style: TextStyle(
                            fontSize: context.letra(Letra.normal),
                            fontWeight: FontWeight.w900,
                            color: p.textDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Semantics(
          container: true,
          button: true,
          onTap: () => vm.readAloud('Estamos en ${estacion.nombre}'),
          label: 'Estación: ${estacion.nombre}',
          excludeSemantics: true,
          child: Material(
            color: p.cardTint,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => vm.readAloud('Estamos en ${estacion.nombre}'),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 54, minHeight: 54),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: PictogramaImagen(
                    consulta: estacion.pictograma,
                    size: picto,
                    iconoReserva: estacion.icono,
                    decorativa: true,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        for (var i = 0; i < TiempoDia.values.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          _BotonTiempo(
            tiempo: TiempoDia.values[i],
            pictoSize: picto * 0.85,
            elegida: vm.tiempoHoy == TiempoDia.values[i],
            onTap: () => vm.seleccionarTiempo(TiempoDia.values[i]),
          ),
        ],
      ],
    );
  }
}

/// Celda estándar EBO para el día de la semana (forma y color de la agenda en papel).
class CeldaDiaEbo extends StatelessWidget {
  const CeldaDiaEbo({
    super.key,
    required this.diaSemana,
    required this.letra,
    required this.esHoy,
  });

  final int diaSemana;
  final String letra;
  final bool esHoy;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final esCasa = diaSemana >= DateTime.saturday;
    final tamano = esCasa ? const Size(44, 42) : const Size(38, 38);

    Widget forma = SizedBox(
      width: tamano.width,
      height: tamano.height,
      child: CustomPaint(
        painter: _FormaDiaPainter(diaSemana: diaSemana),
        child: esCasa
            ? Align(
                alignment: Alignment.topRight,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: Colors.black, width: 1),
                  ),
                  child: Text(
                    letra,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: Colors.black,
                      height: 1.0,
                    ),
                  ),
                ),
              )
            : Center(
                child: Text(
                  letra,
                  style: TextStyle(
                    fontSize: context.letra(Letra.detalle) * 0.85,
                    fontWeight: FontWeight.w900,
                    color: diaSemana == DateTime.friday
                        ? Colors.white
                        : Colors.black,
                    height: 1.0,
                  ),
                ),
              ),
      ),
    );

    if (!esHoy) {
      return Opacity(opacity: 0.55, child: forma);
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.primary, width: 3),
      ),
      child: forma,
    );
  }
}

class _FormaDiaPainter extends CustomPainter {
  const _FormaDiaPainter({required this.diaSemana});

  final int diaSemana;

  @override
  void paint(Canvas canvas, Size size) {
    final borde = Paint()
      ..color = Colors.black
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeJoin = StrokeJoin.round;

    final w = size.width;
    final h = size.height;

    switch (diaSemana) {
      case DateTime.monday:
        // L: cuadrado rosa
        final rect = Rect.fromLTWH(2, 2, w - 4, h - 4);
        final relleno = Paint()..color = const Color(0xFFF48FB1);
        canvas.drawRect(rect, relleno);
        canvas.drawRect(rect, borde);
      case DateTime.tuesday:
        // M: trapecio invertido amarillo (arriba más ancho)
        final path = Path()
          ..moveTo(2, 2)
          ..lineTo(w - 2, 2)
          ..lineTo(w * 0.80, h - 2)
          ..lineTo(w * 0.20, h - 2)
          ..close();
        canvas.drawPath(path, Paint()..color = const Color(0xFFFFEE58));
        canvas.drawPath(path, borde);
      case DateTime.wednesday:
        // X: rectángulo horizontal rojo
        final rect = Rect.fromLTWH(1, h * 0.14, w - 2, h * 0.72);
        canvas.drawRect(rect, Paint()..color = const Color(0xFFEF5350));
        canvas.drawRect(rect, borde);
      case DateTime.thursday:
        // J: óvalo horizontal verde
        final rect = Rect.fromLTWH(1, h * 0.12, w - 2, h * 0.76);
        canvas.drawOval(rect, Paint()..color = const Color(0xFF66BB6A));
        canvas.drawOval(rect, borde);
      case DateTime.friday:
        // V: octógono azul
        final dx = w * 0.28;
        final dy = h * 0.28;
        final path = Path()
          ..moveTo(dx, 2)
          ..lineTo(w - dx, 2)
          ..lineTo(w - 2, dy)
          ..lineTo(w - 2, h - dy)
          ..lineTo(w - dx, h - 2)
          ..lineTo(dx, h - 2)
          ..lineTo(2, h - dy)
          ..lineTo(2, dy)
          ..close();
        canvas.drawPath(path, Paint()..color = const Color(0xFF1976D2));
        canvas.drawPath(path, borde);
      default:
        // S y D: casita con tejado rojo, pared naranja y dos ventanas amarillas
        final techo = h * 0.44;
        final roofPath = Path()
          ..moveTo(w * 0.45, 2)
          ..lineTo(w * 0.88, techo)
          ..lineTo(2, techo)
          ..close();
        final wallRect = Rect.fromLTWH(w * 0.10, techo, w * 0.70, h - techo - 2);
        canvas.drawRect(wallRect, Paint()..color = const Color(0xFFFB8C00));
        canvas.drawRect(wallRect, borde);

        canvas.drawPath(roofPath, Paint()..color = const Color(0xFFD32F2F));
        canvas.drawPath(roofPath, borde);

        final winPaint = Paint()..color = const Color(0xFFFFF176);
        final winBorde = Paint()
          ..color = Colors.black
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2;
        final win1 = Rect.fromLTWH(
          wallRect.left + wallRect.width * 0.16,
          wallRect.top + wallRect.height * 0.24,
          wallRect.width * 0.24,
          wallRect.height * 0.44,
        );
        final win2 = Rect.fromLTWH(
          wallRect.left + wallRect.width * 0.60,
          wallRect.top + wallRect.height * 0.24,
          wallRect.width * 0.24,
          wallRect.height * 0.44,
        );
        for (final win in [win1, win2]) {
          canvas.drawRect(win, winPaint);
          canvas.drawRect(win, winBorde);
        }
    }
  }

  @override
  bool shouldRepaint(covariant _FormaDiaPainter oldDelegate) =>
      oldDelegate.diaSemana != diaSemana;
}

class _BotonTiempo extends StatelessWidget {
  const _BotonTiempo({
    required this.tiempo,
    required this.pictoSize,
    required this.elegida,
    required this.onTap,
  });

  final TiempoDia tiempo;
  final double pictoSize;
  final bool elegida;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final forma = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(
        color: elegida ? p.primary : p.divider,
        width: elegida ? 3.5 : 1,
      ),
    );

    return Semantics(
      container: true,
      button: true,
      selected: elegida,
      onTap: onTap,
      label: tiempo.etiqueta,
      excludeSemantics: true,
      child: Material(
        color: elegida ? p.selectedBg : p.cardTint,
        shape: forma,
        child: InkWell(
          customBorder: forma,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 52, minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: PictogramaImagen(
                consulta: tiempo.pictograma,
                size: pictoSize,
                iconoReserva: tiempo.icono,
                decorativa: true,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Bloque extends StatelessWidget {
  const _Bloque({required this.picto, required this.titulo});

  final Widget picto;
  final String titulo;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 20, 8),
      decoration: BoxDecoration(
        // En los temas de varios colores lleva el primer color pastel
        color: p.acentos.isEmpty ? p.chip : p.acento(0),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          picto,
          const SizedBox(width: 14),
          Text(
            titulo,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: context.letra(Letra.destacado),
              color: p.textDark,
            ),
          ),
        ],
      ),
    );
  }
}
