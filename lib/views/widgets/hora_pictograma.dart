import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../models/tarea.dart';
import 'pictograma_imagen.dart';

/// Muestra un tramo horario (`horaInicio` → `horaFinal`) sin texto para el modo
/// «Solo pictogramas»: pictograma de momento del día + dos relojes analógicos.
class TramoHorarioPictograma extends StatelessWidget {
  const TramoHorarioPictograma({
    super.key,
    required this.horaInicio,
    required this.horaFinal,
    this.tamano = 44,
    this.mostrarMomento = true,
    this.mostrarDigital = false,
    this.onTap,
  });

  final DateTime horaInicio;
  final DateTime horaFinal;
  final double tamano;
  final bool mostrarMomento;

  /// Por si en algún perfil se desea mostrar también `09:00` bajo cada reloj.
  final bool mostrarDigital;

  /// Si se indica, el tramo es pulsable (p. ej. para leer la hora en voz alta).
  final VoidCallback? onTap;

  /// Formato natural en español para TTS y lectores de pantalla.
  static String horaHablada(DateTime d) {
    if (d.minute == 0) return '${d.hour} en punto';
    if (d.minute == 15) return '${d.hour} y cuarto';
    if (d.minute == 30) return '${d.hour} y media';
    return '${d.hour} y ${d.minute}';
  }

  static String textoHablado(DateTime inicio, DateTime fin) =>
      'De ${horaHablada(inicio)} a ${horaHablada(fin)}';

  (String consulta, IconData icono) _momentoDelDia(DateTime d) {
    if (d.hour >= 6 && d.hour < 14) {
      return ('mañana', Icons.wb_sunny_rounded);
    }
    if (d.hour >= 14 && d.hour < 21) {
      return ('tarde', Icons.wb_twilight_rounded);
    }
    return ('noche', Icons.nights_stay_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (consultaMomento, iconoMomento) = _momentoDelDia(horaInicio);
    final etiqueta = textoHablado(horaInicio, horaFinal);

    final fila = FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (mostrarMomento) ...[
            PictogramaImagen(
              consulta: consultaMomento,
              size: tamano,
              iconoReserva: iconoMomento,
              decorativa: true,
            ),
            SizedBox(width: tamano * 0.18),
          ],
          RelojPictograma(
            hora: horaInicio,
            tamano: tamano,
            mostrarDigital: mostrarDigital,
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: tamano * 0.12),
            child: Icon(
              Icons.arrow_forward_rounded,
              size: tamano * 0.55,
              color: p.primary,
            ),
          ),
          RelojPictograma(
            hora: horaFinal,
            tamano: tamano,
            mostrarDigital: mostrarDigital,
          ),
        ],
      ),
    );

    if (onTap == null) {
      return Semantics(
        container: true,
        label: etiqueta,
        excludeSemantics: true,
        child: fila,
      );
    }

    return Semantics(
      container: true,
      button: true,
      onTap: onTap,
      label: etiqueta,
      excludeSemantics: true,
      child: Material(
        color: p.cardTint,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: fila,
            ),
          ),
        ),
      ),
    );
  }
}

/// Esfera analógica de alto contraste: aguja roja (hora) y aguja azul (minutos).
class RelojPictograma extends StatelessWidget {
  const RelojPictograma({
    super.key,
    required this.hora,
    this.tamano = 44,
    this.mostrarDigital = false,
  });

  final DateTime hora;
  final double tamano;
  final bool mostrarDigital;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final esfera = SizedBox(
      width: tamano,
      height: tamano,
      child: CustomPaint(
        painter: _RelojPainter(
          hora: hora.hour,
          minuto: hora.minute,
          colorBorde: p.primary,
        ),
      ),
    );

    if (!mostrarDigital) return esfera;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        esfera,
        const SizedBox(height: 2),
        Text(
          Tarea.hhmm(hora),
          style: TextStyle(
            fontSize: (tamano * 0.28).clamp(11.0, 18.0),
            fontWeight: FontWeight.w900,
            color: p.textDark,
          ),
        ),
      ],
    );
  }
}

class _RelojPainter extends CustomPainter {
  const _RelojPainter({
    required this.hora,
    required this.minuto,
    required this.colorBorde,
  });

  final int hora;
  final int minuto;
  final Color colorBorde;

  @override
  void paint(Canvas canvas, Size size) {
    final centro = Offset(size.width / 2, size.height / 2);
    final radio = math.min(size.width, size.height) / 2 - 2;

    // Fondo blanco y borde nítido
    canvas.drawCircle(centro, radio, Paint()..color = Colors.white);
    canvas.drawCircle(
      centro,
      radio,
      Paint()
        ..color = colorBorde
        ..style = PaintingStyle.stroke
        ..strokeWidth = (size.width * 0.055).clamp(1.8, 3.0),
    );

    // 12 marcas de horas (12, 3, 6 y 9 más marcadas)
    for (var i = 0; i < 12; i++) {
      final angulo = (i * 30 - 90) * math.pi / 180;
      final principal = i % 3 == 0;
      final rExterior = radio - 2.5;
      final rInterior = radio - (principal ? radio * 0.28 : radio * 0.16);

      final p1 = Offset(
        centro.dx + rInterior * math.cos(angulo),
        centro.dy + rInterior * math.sin(angulo),
      );
      final p2 = Offset(
        centro.dx + rExterior * math.cos(angulo),
        centro.dy + rExterior * math.sin(angulo),
      );
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = Colors.black87
          ..strokeWidth = principal
              ? (size.width * 0.055).clamp(1.6, 3.0)
              : (size.width * 0.03).clamp(1.0, 1.8)
          ..strokeCap = StrokeCap.round,
      );
    }

    // Aguja de la hora (corta, gruesa, roja)
    final anguloHora =
        (((hora % 12) + minuto / 60.0) * 30 - 90) * math.pi / 180;
    canvas.drawLine(
      centro,
      Offset(
        centro.dx + radio * 0.48 * math.cos(anguloHora),
        centro.dy + radio * 0.48 * math.sin(anguloHora),
      ),
      Paint()
        ..color = const Color(0xFFD32F2F)
        ..strokeWidth = (size.width * 0.095).clamp(2.6, 5.0)
        ..strokeCap = StrokeCap.round,
    );

    // Aguja de los minutos (larga, azul)
    final anguloMin = (minuto * 6 - 90) * math.pi / 180;
    canvas.drawLine(
      centro,
      Offset(
        centro.dx + radio * 0.72 * math.cos(anguloMin),
        centro.dy + radio * 0.72 * math.sin(anguloMin),
      ),
      Paint()
        ..color = const Color(0xFF1976D2)
        ..strokeWidth = (size.width * 0.068).clamp(2.0, 3.8)
        ..strokeCap = StrokeCap.round,
    );

    // Eje central
    canvas.drawCircle(
      centro,
      (size.width * 0.07).clamp(2.2, 4.0),
      Paint()..color = Colors.black,
    );
  }

  @override
  bool shouldRepaint(covariant _RelojPainter oldDelegate) =>
      oldDelegate.hora != hora ||
      oldDelegate.minuto != minuto ||
      oldDelegate.colorBorde != colorBorde;
}