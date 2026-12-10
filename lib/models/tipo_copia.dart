/// HU 47: cómo se ha hecho una copia de seguridad.
enum TipoCopia {
  manual('Manual'),
  automatica('Automática');

  const TipoCopia(this.nombre);

  final String nombre;
}
