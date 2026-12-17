import 'tamano_letra.dart';
import 'tipo_letra.dart';

/// Cómo quiere ver la letra y los pictogramas un alumno.
/// Los cambia él desde "Mi espacio" → Preferencias, o su profesor.
class AjustesLetra {
  const AjustesLetra({
    this.tamano = TamanoLetra.normal,
    this.tipo = TipoLetra.normal,
    this.soloPictogramas = false,
  });

  final TamanoLetra tamano;
  final TipoLetra tipo;
  final bool soloPictogramas;

  AjustesLetra copyWith({
    TamanoLetra? tamano,
    TipoLetra? tipo,
    bool? soloPictogramas,
  }) => AjustesLetra(
    tamano: tamano ?? this.tamano,
    tipo: tipo ?? this.tipo,
    soloPictogramas: soloPictogramas ?? this.soloPictogramas,
  );

  factory AjustesLetra.fromMap(Object? m) {
    if (m is! Map) return const AjustesLetra();
    return AjustesLetra(
      tamano: TamanoLetra.values.asNameMap()[m['tamano']] ?? TamanoLetra.normal,
      tipo: TipoLetra.values.asNameMap()[m['tipo']] ?? TipoLetra.normal,
      soloPictogramas: m['soloPictogramas'] == true,
    );
  }

  Map<String, dynamic> toMap() => {
    'tamano': tamano.name,
    'tipo': tipo.name,
    'soloPictogramas': soloPictogramas,
  };

  @override
  bool operator ==(Object other) =>
      other is AjustesLetra &&
      other.tamano == tamano &&
      other.tipo == tipo &&
      other.soloPictogramas == soloPictogramas;

  @override
  int get hashCode => Object.hash(tamano, tipo, soloPictogramas);
}
