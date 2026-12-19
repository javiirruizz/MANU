import 'package:material_ui/material_ui.dart';

import '../../data/copia_seguridad_repository.dart';
import '../../models/usuario.dart';

/// HU 47: al abrir el panel un administrador, se borran las copias de más de
/// un año y, si toca (cada 15 días), se hace la copia automática sin esperar.
class ComprobadorCopiaAutomatica extends StatefulWidget {
  const ComprobadorCopiaAutomatica({
    super.key,
    required this.usuario,
    required this.child,
    this.repositorio,
  });

  final Usuario usuario;
  final Widget child;

  /// Solo para pruebas: repositorio alternativo.
  final CopiaSeguridadRepository? repositorio;

  @override
  State<ComprobadorCopiaAutomatica> createState() =>
      _ComprobadorCopiaAutomaticaState();
}

class _ComprobadorCopiaAutomaticaState
    extends State<ComprobadorCopiaAutomatica> {
  @override
  void initState() {
    super.initState();
    if (widget.usuario.esAdministrador) {
      _comprobar();
    }
  }

  Future<void> _comprobar() async {
    try {
      final repo = widget.repositorio ?? CopiaSeguridadRepository();
      await repo.comprobarCopiaAutomatica(widget.usuario);
    } catch (e) {
      // No debe impedir usar el panel; el fallo de la copia queda en su registro
      debugPrint('No se ha podido comprobar la copia automática: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}
