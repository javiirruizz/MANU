/// Tipo de letra de la agenda. Las familias están en assets/fonts
/// (licencia OFL); [familia] null es la letra de siempre.
enum TipoLetra {
  normal('La de siempre', null),
  clara('Muy clara', 'AtkinsonHyperlegible'),
  escolar('De cole', 'Andika'),
  dislexia('Para dislexia', 'OpenDyslexic');

  const TipoLetra(this.etiqueta, this.familia);
  final String etiqueta;
  final String? familia;
}
