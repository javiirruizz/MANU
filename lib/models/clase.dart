import 'package:cloud_firestore/cloud_firestore.dart';

import 'animal_clase.dart';

class Clase {
  const Clase({
    required this.id,
    required this.nombre,
    this.descripcion = '',
    this.animal = '',
    this.creadoEn,
  });

  final String id;
  final String nombre;
  final String descripcion;

  /// Id de su [AnimalClase] (vacío = sin animal todavía).
  final String animal;
  final DateTime? creadoEn;

  AnimalClase? get animalClase => AnimalClase.desde(animal);

  factory Clase.fromMap(String id, Map<String, dynamic> m) {
    DateTime? parseFecha(dynamic val) {
      if (val is Timestamp) return val.toDate();
      if (val is DateTime) return val;
      if (val is String) return DateTime.tryParse(val);
      return null;
    }

    return Clase(
      id: id,
      nombre: m['nombre'] ?? '',
      descripcion: m['descripcion'] ?? '',
      animal: m['animal'] as String? ?? '',
      creadoEn: parseFecha(m['creadoEn']),
    );
  }

  Map<String, dynamic> toMap() => {
    'nombre': nombre,
    'descripcion': descripcion,
    'animal': animal,
    if (creadoEn != null)
      'creadoEn': Timestamp.fromDate(creadoEn!)
    else
      'creadoEn': FieldValue.serverTimestamp(),
  };
}
