/// Tarea del centro que ya viene hecha, con sus pasos escritos.
///
/// El profesor la elige en el planificador y solo tiene que decir a quién se
/// asigna, qué día y a qué hora; no hace falta escribir los pasos.
class TareaPredefinida {
  const TareaPredefinida({
    required this.nombre,
    required this.descripcion,
    required this.aula,
    required this.pasos,
  });

  final String nombre;
  final String descripcion;
  final String aula;
  final List<String> pasos;

  /// Reprografía: el alumno que está en ese taller los días que le toca.
  static const reprografia = TareaPredefinida(
    nombre: 'Reprografía',
    descripcion: 'Hacer las fotocopias que han pedido los profesores.',
    aula: 'Sala de reprografía',
    pasos: [
      'Ir a la sala de reprografía',
      'Recoger los encargos de fotocopias',
      'Encender la fotocopiadora',
      'Poner la hoja en la fotocopiadora',
      'Elegir cuántas copias hay que hacer',
      'Pulsar el botón verde',
      'Recoger las copias y ordenarlas',
      'Entregar las copias a quien las pidió',
      'Apagar la fotocopiadora y dejar la sala ordenada',
    ],
  );

  /// Guía de la visita: los alumnos encargados enseñan el centro.
  static const guiaVisita = TareaPredefinida(
    nombre: 'Guía de la visita',
    descripcion: 'Enseñar el centro a las personas que vienen de visita.',
    aula: 'Entrada del centro',
    pasos: [
      'Ir a la entrada a la hora de la visita',
      'Saludar y decir tu nombre',
      'Enseñar las aulas',
      'Enseñar el comedor y el patio',
      'Responder a las preguntas',
      'Acompañar a la salida y despedirse',
    ],
  );

  /// Pasar lista: el alumno encargado va por las aulas apuntando quién se
  /// queda al comedor. Dentro de la tarea le sale el botón "Pasar lista".
  static const pasarLista = TareaPredefinida(
    nombre: 'Pasar lista',
    descripcion: 'Ir por las clases apuntando quién se queda al comedor.',
    aula: 'Aulas',
    pasos: [
      'Pulsar el botón "Pasar lista"',
      'Ir a la primera clase y saludar',
      'Marcar quién se queda al comedor y su menú',
      'Ir a la clase siguiente hasta terminar',
    ],
  );

  static const todas = [reprografia, guiaVisita, pasarLista];

  /// Si [nombre] es el de la tarea del centro [t] (sin mirar mayúsculas).
  static bool es(TareaPredefinida t, String nombre) =>
      nombre.trim().toLowerCase() == t.nombre.toLowerCase();
}
