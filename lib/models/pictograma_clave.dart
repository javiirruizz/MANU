import 'dart:math';
import 'package:flutter/material.dart';

enum ModoLogin {
  texto,
  pictogramas;

  String get etiqueta => switch (this) {
    ModoLogin.texto => 'Contraseña tradicional (texto)',
    ModoLogin.pictogramas => 'Secuencia de 4 pictogramas',
  };
}

class PictogramaClave {
  const PictogramaClave({
    required this.id,
    required this.nombre,
    required this.consultaArasaac,
    required this.iconoReserva,
  });

  final String id;
  final String nombre;
  final String consultaArasaac;
  final IconData iconoReserva;

  static const int longitudSecuencia = 4;

  /// Catálogo de 10 pictogramas pensado para cuadrícula 5x2 sin scroll.
  static const List<PictogramaClave> catalogo = [
    PictogramaClave(
      id: 'sol',
      nombre: 'Sol',
      consultaArasaac: 'sol',
      iconoReserva: Icons.wb_sunny_rounded,
    ),
    PictogramaClave(
      id: 'casa',
      nombre: 'Casa',
      consultaArasaac: 'casa',
      iconoReserva: Icons.home_rounded,
    ),
    PictogramaClave(
      id: 'perro',
      nombre: 'Perro',
      consultaArasaac: 'perro',
      iconoReserva: Icons.pets_rounded,
    ),
    PictogramaClave(
      id: 'pelota',
      nombre: 'Pelota',
      consultaArasaac: 'pelota',
      iconoReserva: Icons.sports_soccer_rounded,
    ),
    PictogramaClave(
      id: 'coche',
      nombre: 'Coche',
      consultaArasaac: 'coche',
      iconoReserva: Icons.directions_car_rounded,
    ),
    PictogramaClave(
      id: 'manzana',
      nombre: 'Manzana',
      consultaArasaac: 'manzana',
      iconoReserva: Icons.apple_rounded,
    ),
    PictogramaClave(
      id: 'libro',
      nombre: 'Libro',
      consultaArasaac: 'libro',
      iconoReserva: Icons.menu_book_rounded,
    ),
    PictogramaClave(
      id: 'flor',
      nombre: 'Flor',
      consultaArasaac: 'flor',
      iconoReserva: Icons.local_florist_rounded,
    ),
    PictogramaClave(
      id: 'estrella',
      nombre: 'Estrella',
      consultaArasaac: 'estrella',
      iconoReserva: Icons.star_rounded,
    ),
    PictogramaClave(
      id: 'arbol',
      nombre: 'Árbol',
      consultaArasaac: 'árbol',
      iconoReserva: Icons.park_rounded,
    ),
  ];

  /// Convierte la lista de 4 pictogramas en una contraseña válida para Firebase Auth.
  static String secuenciaAPassword(List<PictogramaClave> secuencia) {
    return 'picto_${secuencia.map((p) => p.id).join('_')}';
  }

  /// Genera una secuencia aleatoria de 4 pictogramas.
  static List<PictogramaClave> generarSecuenciaAleatoria() {
    final r = Random.secure();
    return List.generate(
      longitudSecuencia,
      (_) => catalogo[r.nextInt(catalogo.length)],
    );
  }
}