import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../data/asistencia_repository.dart';
import '../../models/asistencia.dart';

/// Avisa con un mensaje cuando se registra una ausencia nueva hoy.
class EscuchaAusencias extends StatefulWidget {
  const EscuchaAusencias({super.key, required this.child});

  final Widget child;

  @override
  State<EscuchaAusencias> createState() => _EscuchaAusenciasState();
}

class _EscuchaAusenciasState extends State<EscuchaAusencias> {
  StreamSubscription<Map<String, RegistroAsistencia>>? _sub;
  Set<String>? _conocidas; // null hasta recibir la primera carga

  @override
  void initState() {
    super.initState();
    _sub = AsistenciaRepository()
        .streamDia(DateTime.now())
        .listen(_alCambiar, onError: (_) {});
  }

  void _alCambiar(Map<String, RegistroAsistencia> m) {
    final ausentes = {
      for (final r in m.values)
        if (r.estado == EstadoAsistencia.ausente) r.alumnoId: r,
    };
    final previas = _conocidas;
    _conocidas = ausentes.keys.toSet();
    if (previas == null || !mounted) return; // la primera carga no avisa

    for (final id in ausentes.keys.where((k) => !previas.contains(k))) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 8),
          content: Text(
            'Ausencia: ${ausentes[id]!.alumnoNombre}',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
