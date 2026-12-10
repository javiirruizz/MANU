/// HU 47: cada cuánto se hace la copia automática y cuánto se guarda.
/// Cada 15 días para no saturar la base de datos, y se borran al año.
class PoliticaCopias {
  const PoliticaCopias._();

  static const intervalo = Duration(days: 15);
  static const conservacion = Duration(days: 365);

  /// Toca copia automática si está activada y no hay ninguna correcta en
  /// los últimos 15 días.
  static bool tocaCopiaAutomatica({required bool activada, required DateTime? ultimaCorrecta, required DateTime ahora}) {
    if (!activada) {
      return false;
    }
    return ultimaCorrecta == null || !ahora.isBefore(ultimaCorrecta.add(intervalo));
  }

  static bool estaCaducada(DateTime fecha, DateTime ahora) {
    return fecha.isBefore(ahora.subtract(conservacion));
  }

  static DateTime fechaLimite(DateTime ahora) {
    return ahora.subtract(conservacion);
  }
}
