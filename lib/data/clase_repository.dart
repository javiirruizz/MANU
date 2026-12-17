import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/clase.dart';

class ClaseRepository {
  ClaseRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _clasesRef =>
      _firestore.collection('clases');

  /// Devuelve el listado de clases en tiempo real.
  Stream<List<Clase>> getClasesStream() {
    return _clasesRef
        .orderBy('nombre')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => Clase.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  /// Devuelve las clases como Future.
  Future<List<Clase>> getClases() async {
    final snapshot = await _clasesRef.orderBy('nombre').get();
    return snapshot.docs
        .map((doc) => Clase.fromMap(doc.id, doc.data()))
        .toList();
  }

  /// Crea una nueva clase en Firestore.
  Future<String> crearClase({
    required String nombre,
    String descripcion = '',
    String animal = '',
  }) async {
    final docRef = await _clasesRef.add({
      'nombre': nombre.trim(),
      'descripcion': descripcion.trim(),
      'animal': animal,
      'creadoEn': FieldValue.serverTimestamp(),
    });
    return docRef.id;
  }

  /// Elimina una clase por su ID.
  Future<void> eliminarClase(String id) async {
    await _clasesRef.doc(id).delete();
  }
}
