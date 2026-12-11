import 'tamano_letra.dart';
import 'tipo_letra.dart';

/// Cómo quiere ver la letra un alumno: tamaño y tipo.
/// Los cambia él desde "Mi espacio" → Preferencias, o su profesor.
class AjustesLetra {
  const AjustesLetra({
    this.tamano = TamanoLetra.normal,
    this.tipo = TipoLetra.normal,
  });

  final TamanoLetra tamano;
  final TipoLetra tipo;

  AjustesLetra copyWith({TamanoLetra? tamano, TipoLetra? tipo}) =>
      AjustesLetra(tamano: tamano ?? this.tamano, tipo: tipo ?? this.tipo);

  factory AjustesLetra.fromMap(Object? m) {
    if (m is! Map) return const AjustesLetra();
    return AjustesLetra(
      tamano: TamanoLetra.values.asNameMap()[m['tamano']] ?? TamanoLetra.normal,
      tipo: TipoLetra.values.asNameMap()[m['tipo']] ?? TipoLetra.normal,
    );
  }

  Map<String, dynamic> toMap() => {'tamano': tamano.name, 'tipo': tipo.name};

  @override
  bool operator ==(Object other) =>
      other is AjustesLetra && other.tamano == tamano && other.tipo == tipo;

  @override
  int get hashCode => Object.hash(tamano, tipo);
}
