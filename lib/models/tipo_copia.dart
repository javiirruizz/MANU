/// HU 47: cómo se ha hecho una copia de seguridad.
enum TipoCopia {
  manual('Manual'),
  automatica('Automática'),

  /// La que se hace sola justo antes de restaurar, por si hay que deshacerlo.
  previaRestauracion('Antes de restaurar');

  const TipoCopia(this.nombre);

  final String nombre;
}
