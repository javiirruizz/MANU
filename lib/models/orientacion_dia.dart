import 'package:material_ui/material_ui.dart';

/// Estación del año para la tira de orientación visual de la agenda EBO.
enum EstacionAnio {
  invierno(
    nombre: 'Invierno',
    pictograma: 'invierno',
    icono: Icons.ac_unit_rounded,
  ),
  primavera(
    nombre: 'Primavera',
    pictograma: 'primavera',
    icono: Icons.local_florist_rounded,
  ),
  verano(
    nombre: 'Verano',
    pictograma: 'verano',
    icono: Icons.wb_sunny_rounded,
  ),
  otono(
    nombre: 'Otoño',
    pictograma: 'otoño',
    icono: Icons.eco_rounded,
  );

  const EstacionAnio({
    required this.nombre,
    required this.pictograma,
    required this.icono,
  });

  final String nombre;
  final String pictograma;
  final IconData icono;

  /// Estación astronómica aproximada en el hemisferio norte para [fecha].
  static EstacionAnio de(DateTime fecha) {
    final mmdd = fecha.month * 100 + fecha.day;
    if (mmdd >= 321 && mmdd < 621) return EstacionAnio.primavera;
    if (mmdd >= 621 && mmdd < 923) return EstacionAnio.verano;
    if (mmdd >= 923 && mmdd < 1221) return EstacionAnio.otono;
    return EstacionAnio.invierno;
  }
}

/// Tiempo meteorológico que elige el alumno en su tira visual diaria.
enum TiempoDia {
  soleado(
    etiqueta: 'Soleado',
    pictograma: 'sol',
    fraseVoz: 'Hoy hace sol',
    icono: Icons.wb_sunny_rounded,
  ),
  nublado(
    etiqueta: 'Nublado',
    pictograma: 'nublado',
    fraseVoz: 'Hoy está nublado',
    icono: Icons.cloud_rounded,
  ),
  lluvioso(
    etiqueta: 'Lluvioso',
    pictograma: 'lluvia',
    fraseVoz: 'Hoy llueve',
    icono: Icons.umbrella_rounded,
  ),
  ventoso(
    etiqueta: 'Ventoso',
    pictograma: 'viento',
    fraseVoz: 'Hoy hace viento',
    icono: Icons.air_rounded,
  );

  const TiempoDia({
    required this.etiqueta,
    required this.pictograma,
    required this.fraseVoz,
    required this.icono,
  });

  final String etiqueta;
  final String pictograma;
  final String fraseVoz;
  final IconData icono;
}
