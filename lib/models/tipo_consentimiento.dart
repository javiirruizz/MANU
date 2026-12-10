/// HU 44 y 46: permisos de privacidad que da la familia de cada alumno
/// (RGPD y LOPDGDD). Si no se han dado, cuentan como no concedidos.
enum TipoConsentimiento {
  redSocial('Red social', 'Participar en la red cerrada Mi tiempo libre.'),
  subirImagenes('Subir fotos', 'Publicar fotos suyas en las galerías.'),
  etiquetado('Etiquetado', 'Que otros usuarios le etiqueten en fotos.'),
  visibilidadDatos('Visibilidad de datos', 'Que sus compañeros vean su nombre y su foto de perfil.');

  const TipoConsentimiento(this.nombre, this.descripcion);

  final String nombre;
  final String descripcion;
}
