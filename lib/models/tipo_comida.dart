/// Tipo de menú que come cada alumno en el comedor ese día.
enum TipoComida {
  normal('Normal'),
  vegetariano('Vegetariano'),
  sinCerdo('Sin cerdo'),
  sinGluten('Sin gluten'),
  sinLactosa('Sin lactosa'),
  triturado('Triturado');

  const TipoComida(this.etiqueta);
  final String etiqueta;

  static TipoComida desde(Object? nombre) =>
      TipoComida.values.asNameMap()[nombre] ?? TipoComida.normal;
}
