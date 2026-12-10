import 'paso.dart';
import 'tarea.dart';

/// HU 21.1: tarea que el alumno ha marcado con el corazón. Se guarda como
/// plantilla (nombre, dibujo, pasos y duración) y no por id, porque cada día
/// la misma tarea es un documento distinto.
class TareaFavorita {
  const TareaFavorita({
    required this.nombre,
    this.pictogramaId,
    this.pasos = const [],
    this.duracionMinutos = duracionPorDefecto,
  });

  static const duracionPorDefecto = 30;

  final String nombre;
  final String? pictogramaId;
  final List<Paso> pasos;
  final int duracionMinutos;

  /// Sirve para reconocer la misma tarea en días distintos.
  String get clave => claveDe(nombre);

  static String claveDe(String nombre) {
    return nombre.trim().toLowerCase();
  }

  bool corresponde(Tarea tarea) {
    return claveDe(tarea.nombre) == clave;
  }

  factory TareaFavorita.desdeTarea(Tarea tarea) {
    final minutos = tarea.duracion.inMinutes;
    return TareaFavorita(
      nombre: tarea.nombre.trim(),
      pictogramaId: tarea.pictogramaId,
      pasos: tarea.pasos,
      duracionMinutos: minutos > 0 ? minutos : duracionPorDefecto,
    );
  }

  factory TareaFavorita.fromMap(Map<String, dynamic> m) {
    final pasos = (m['pasos'] as List<dynamic>? ?? []).map((p) => Paso.fromMap(p['id']?.toString() ?? '', Map<String, dynamic>.from(p))).toList();
    return TareaFavorita(
      nombre: m['nombre']?.toString() ?? '',
      pictogramaId: m['pictogramaId']?.toString(),
      pasos: pasos,
      duracionMinutos: (m['duracionMinutos'] as num?)?.toInt() ?? duracionPorDefecto,
    );
  }

  Map<String, dynamic> toMap() => {
    'nombre': nombre,
    'pictogramaId': pictogramaId,
    'pasos': pasos.map((p) => p.toMap()).toList(),
    'duracionMinutos': duracionMinutos,
  };
}
