/// Tamaño de la letra de toda la agenda.
enum TamanoLetra {
  normal('Normal', 1.0),
  grande('Grande', 1.15),
  muyGrande('Muy grande', 1.3);

  const TamanoLetra(this.etiqueta, this.factor);
  final String etiqueta;
  final double factor;
}
