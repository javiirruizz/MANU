/// HU 45: mitad del día que se ve en la agenda. La tarde es el espacio de
/// "Mi tiempo libre" y solo la tienen separada los alumnos con acceso.
enum FranjaDia {
  manana('Mañana', 'mañana'),
  tarde('Tarde', 'tarde');

  const FranjaDia(this.nombre, this.pictograma);

  /// Hora a la que empieza la tarde (la misma que usa el campo "horario").
  static const horaInicioTarde = 14;

  final String nombre;
  final String pictograma;

  static FranjaDia de(DateTime hora) {
    return hora.hour < horaInicioTarde ? FranjaDia.manana : FranjaDia.tarde;
  }
}
