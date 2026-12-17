import 'package:material_ui/material_ui.dart';

/// Animal que identifica a una clase (la clase de las hormigas, de las
/// abejas...). Para que los alumnos no se líen, son animales distintos de
/// los avatares de [AvatarAnimal]: estos solo se pueden poner a una clase, y
/// cada clase tiene el suyo.
class AnimalClase {
  const AnimalClase(this.id, this.nombre, this.dibujo, this.fondo);

  final String id;

  /// En plural, como se llama a la clase: "Hormigas".
  final String nombre;
  final String dibujo; // emoji del animal
  final Color fondo;

  static const todos = [
    AnimalClase('hormiga', 'Hormigas', '🐜', Color(0xFFFFCCBC)),
    AnimalClase('abeja', 'Abejas', '🐝', Color(0xFFFFF59D)),
    AnimalClase('tortuga', 'Tortugas', '🐢', Color(0xFFC8E6C9)),
    AnimalClase('mariposa', 'Mariposas', '🦋', Color(0xFFB3E5FC)),
    AnimalClase('mariquita', 'Mariquitas', '🐞', Color(0xFFFFCDD2)),
    AnimalClase('caracol', 'Caracoles', '🐌', Color(0xFFD7CCC8)),
    AnimalClase('pez', 'Peces', '🐟', Color(0xFFB2EBF2)),
    AnimalClase('pulpo', 'Pulpos', '🐙', Color(0xFFE1BEE7)),
    AnimalClase('ballena', 'Ballenas', '🐳', Color(0xFFBBDEFB)),
    AnimalClase('buho', 'Búhos', '🦉', Color(0xFFFFE0B2)),
    AnimalClase('erizo', 'Erizos', '🦔', Color(0xFFEFEBE9)),
    AnimalClase('jirafa', 'Jirafas', '🦒', Color(0xFFFFECB3)),
    AnimalClase('elefante', 'Elefantes', '🐘', Color(0xFFCFD8DC)),
    AnimalClase('delfin', 'Delfines', '🐬', Color(0xFFB3E5FC)),
  ];

  /// Animal guardado con ese [id], o null si la clase aún no tiene.
  static AnimalClase? desde(String? id) {
    for (final a in todos) {
      if (a.id == id) return a;
    }
    return null;
  }
}
