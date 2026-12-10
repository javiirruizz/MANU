/// HU 45: estado de un alumno o exalumno en la red "Mi tiempo libre".
enum EstadoAccesoTiempoLibre {
  sinSolicitar('Sin solicitar'),
  pendiente('Pendiente'),
  aprobado('Con acceso'),
  denegado('Bloqueado');

  const EstadoAccesoTiempoLibre(this.nombre);

  final String nombre;

  static EstadoAccesoTiempoLibre desdeTexto(Object? valor) {
    return EstadoAccesoTiempoLibre.values.asNameMap()[valor?.toString()] ?? EstadoAccesoTiempoLibre.sinSolicitar;
  }
}
