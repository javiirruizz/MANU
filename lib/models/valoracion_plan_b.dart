import 'package:cloud_firestore/cloud_firestore.dart';

/// HU 28: ficha con la que el tutor o la familia valoran cómo funcionó un
/// Plan B con un alumno, para saber si conviene volver a usarlo.
class ValoracionPlanB {
  const ValoracionPlanB({
    required this.puntuacion,
    this.observaciones = '',
    required this.autorId,
    required this.autorNombre,
    required this.autorRol,
    required this.planBNombre,
    required this.fecha,
  });

  /// De 1 (no funcionó) a 5 (funcionó muy bien).
  final int puntuacion;

  /// Cómo se adaptó el alumno al cambio.
  final String observaciones;
  final String autorId;
  final String autorNombre;

  /// 'profesor', 'familiar' o 'administrador'.
  final String autorRol;

  /// Nombre del Plan B valorado: se guarda por si después se cambia.
  final String planBNombre;
  final DateTime fecha;

  bool get esDeFamilia => autorRol == 'familiar';

  static const etiquetas = {
    1: 'No funcionó',
    2: 'Funcionó poco',
    3: 'Regular',
    4: 'Funcionó bien',
    5: 'Funcionó muy bien',
  };

  String get etiqueta => etiquetas[puntuacion] ?? '';

  factory ValoracionPlanB.fromMap(Map<String, dynamic> m) => ValoracionPlanB(
    puntuacion: ((m['puntuacion'] as num?)?.toInt() ?? 0).clamp(0, 5),
    observaciones: (m['observaciones'] ?? '').toString(),
    autorId: (m['autorId'] ?? '').toString(),
    autorNombre: (m['autorNombre'] ?? '').toString(),
    autorRol: (m['autorRol'] ?? '').toString(),
    planBNombre: (m['planBNombre'] ?? '').toString(),
    fecha: m['fecha'] is Timestamp
        ? (m['fecha'] as Timestamp).toDate()
        : DateTime.now(),
  );

  Map<String, dynamic> toMap() => {
    'puntuacion': puntuacion,
    'observaciones': observaciones,
    'autorId': autorId,
    'autorNombre': autorNombre,
    'autorRol': autorRol,
    'planBNombre': planBNombre,
    'fecha': Timestamp.fromDate(fecha),
  };
}
