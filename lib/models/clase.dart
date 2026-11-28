import 'package:cloud_firestore/cloud_firestore.dart';

class Clase {
  const Clase({
    required this.id,
    required this.nombre,
    this.descripcion = '',
    this.creadoEn,
  });

  final String id;
  final String nombre;
  final String descripcion;
  final DateTime? creadoEn;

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
      creadoEn: parseFecha(m['creadoEn']),
    );
  }

  Map<String, dynamic> toMap() => {
    'nombre': nombre,
    'descripcion': descripcion,
    if (creadoEn != null)
      'creadoEn': Timestamp.fromDate(creadoEn!)
    else
      'creadoEn': FieldValue.serverTimestamp(),
  };
}
