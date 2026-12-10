/// HU 45: estado de un alumno o exalumno en la red "Mi tiempo libre".
/// Lo decide siempre el profesorado o la administración.
enum EstadoAccesoTiempoLibre {
  sinSolicitar('Sin acceso'),
  aprobado('Con acceso'),
  denegado('Bloqueado');

  const EstadoAccesoTiempoLibre(this.nombre);

  final String nombre;

  static EstadoAccesoTiempoLibre desdeTexto(Object? valor) {
    return EstadoAccesoTiempoLibre.values.asNameMap()[valor?.toString()] ?? EstadoAccesoTiempoLibre.sinSolicitar;
  }
}
