/// Cómo se mueve el resaltado por los botones cuando el alumno usa un
/// pulsador (conmutador) en vez de tocar la pantalla.
enum ModoBarrido {
  apagado('Apagado'),

  /// El resaltado avanza solo; el pulsador elige el botón resaltado.
  automatico('Automático (1 pulsador)'),

  /// Un pulsador avanza y otro elige.
  manual('Con 2 pulsadores');

  const ModoBarrido(this.etiqueta);
  final String etiqueta;
}

enum VelocidadBarrido {
  lenta('Lenta', Duration(seconds: 3)),
  normal('Normal', Duration(seconds: 2)),
  rapida('Rápida', Duration(milliseconds: 1500));

  const VelocidadBarrido(this.etiqueta, this.intervalo);
  final String etiqueta;
  final Duration intervalo;
}

enum TamanoBotones {
  normal('Normal', 1.0),
  grande('Grande', 1.25),
  muyGrande('Muy grande', 1.5);

  const TamanoBotones(this.etiqueta, this.factor);
  final String etiqueta;
  final double factor;
}

/// Ajustes de movimiento de un alumno. Los puede cambiar él desde
/// "Mi espacio" o su profesor desde el panel de seguimiento.
class AjustesMotricidad {
  const AjustesMotricidad({
    this.barrido = ModoBarrido.apagado,
    this.velocidad = VelocidadBarrido.normal,
    this.tamano = TamanoBotones.normal,
    this.botonesIzquierda = false,
  });

  final ModoBarrido barrido;
  final VelocidadBarrido velocidad;
  final TamanoBotones tamano;

  /// Columna de botones (Nueva tarea, Menú, Día completado) a la izquierda.
  final bool botonesIzquierda;

  bool get barridoActivo => barrido != ModoBarrido.apagado;

  AjustesMotricidad copyWith({
    ModoBarrido? barrido,
    VelocidadBarrido? velocidad,
    TamanoBotones? tamano,
    bool? botonesIzquierda,
  }) {
    return AjustesMotricidad(
      barrido: barrido ?? this.barrido,
      velocidad: velocidad ?? this.velocidad,
      tamano: tamano ?? this.tamano,
      botonesIzquierda: botonesIzquierda ?? this.botonesIzquierda,
    );
  }

  factory AjustesMotricidad.fromMap(dynamic m) {
    if (m is! Map) return const AjustesMotricidad();
    return AjustesMotricidad(
      barrido:
          ModoBarrido.values.asNameMap()[m['barrido']] ?? ModoBarrido.apagado,
      velocidad:
          VelocidadBarrido.values.asNameMap()[m['velocidad']] ??
          VelocidadBarrido.normal,
      tamano:
          TamanoBotones.values.asNameMap()[m['tamano']] ?? TamanoBotones.normal,
      botonesIzquierda: m['botonesIzquierda'] == true,
    );
  }

  Map<String, dynamic> toMap() => {
    'barrido': barrido.name,
    'velocidad': velocidad.name,
    'tamano': tamano.name,
    'botonesIzquierda': botonesIzquierda,
  };

  @override
  bool operator ==(Object other) =>
      other is AjustesMotricidad &&
      other.barrido == barrido &&
      other.velocidad == velocidad &&
      other.tamano == tamano &&
      other.botonesIzquierda == botonesIzquierda;

  @override
  int get hashCode => Object.hash(barrido, velocidad, tamano, botonesIzquierda);
}
