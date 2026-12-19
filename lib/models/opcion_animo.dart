import 'package:material_ui/material_ui.dart';

/// Una opción del registro de estado de ánimo.
class OpcionAnimo {
  const OpcionAnimo({
    required this.id,
    required this.etiqueta,
    required this.icono,
  });

  final String id;
  final String etiqueta;
  final IconData icono;
}
