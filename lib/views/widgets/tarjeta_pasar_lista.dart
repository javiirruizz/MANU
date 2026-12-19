import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/tamanos.dart';

import '../../core/app_theme.dart';
import '../../data/asistencia_repository.dart';
import '../../models/usuario.dart';
import '../../viewmodels/auth_view_model.dart';
import '../alumno/pasar_lista_page.dart';

/// Aviso en la agenda del alumno encargado: a qué aula ir primero.
class TarjetaPasarLista extends StatefulWidget {
  const TarjetaPasarLista({super.key});

  static bool puede(Usuario? u) =>
      u != null &&
      u.rol == RolUsuario.alumno &&
      u.tienePermiso(PermisoUsuario.pasarLista);

  @override
  State<TarjetaPasarLista> createState() => _TarjetaPasarListaState();
}

class _TarjetaPasarListaState extends State<TarjetaPasarLista> {
  Future<List<GrupoAula>>? _futuro;

  @override
  void initState() {
    super.initState();
    final yo = context.read<AuthViewModel>().usuario;
    if (TarjetaPasarLista.puede(yo)) {
      _futuro = AsistenciaRepository().gruposDelDia(DateTime.now());
    }
  }

  @override
  Widget build(BuildContext context) {
    final yo = context.watch<AuthViewModel>().usuario;
    if (_futuro == null || !TarjetaPasarLista.puede(yo)) {
      return const SizedBox.shrink();
    }
    final p = context.palette;

    return FutureBuilder<List<GrupoAula>>(
      future: _futuro,
      builder: (context, snap) {
        final grupos = snap.data ?? const <GrupoAula>[];
        final primera = grupos.where((g) => g.inicio != null).firstOrNull;
        final detalle = snap.connectionState != ConnectionState.done
            ? 'Preparando la lista...'
            : primera == null
            ? 'Hoy no hay aulas con alumnos'
            : 'Ve primero a: ${primera.aula} (${primera.alumnos.length} alumnos)';

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Material(
            color: p.primary,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => PasarListaPage(yo: yo!)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: const BoxDecoration(
                        color: Colors.white24,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.fact_check_outlined,
                        size: 34,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Te toca pasar lista',
                            style: TextStyle(
                              fontSize: context.letra(Letra.normal),
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            detalle,
                            style: TextStyle(
                              fontSize: context.letra(Letra.detalle),
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right,
                      color: Colors.white,
                      size: 32,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
