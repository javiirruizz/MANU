import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../data/copia_seguridad_repository.dart';
import '../../data/descarga_archivo.dart';
import '../../data/elegir_archivo.dart';
import '../../models/politica_copias.dart';
import '../../models/registro_copia.dart';
import '../../models/tipo_copia.dart';
import '../../models/usuario.dart';

/// HU 47: copias de seguridad. Copia manual, copia automática cada 15 días,
/// registro de copias (log) y descarga del archivo. Se borran al año.
class CopiasSeguridadPage extends StatefulWidget {
  const CopiasSeguridadPage({
    super.key,
    required this.solicitante,
    this.repositorio,
    this.guardarArchivo = guardarArchivoTexto,
    this.elegirArchivo = elegirArchivoCopia,
  });

  final Usuario solicitante;

  /// Solo para pruebas: repositorio y descarga alternativos.
  final CopiaSeguridadRepository? repositorio;
  final Future<bool> Function(String nombre, String contenido) guardarArchivo;
  final Future<String?> Function() elegirArchivo;

  @override
  State<CopiasSeguridadPage> createState() => _CopiasSeguridadPageState();
}

class _CopiasSeguridadPageState extends State<CopiasSeguridadPage> {
  late final CopiaSeguridadRepository _repo =
      widget.repositorio ?? CopiaSeguridadRepository();
  late final Stream<List<RegistroCopia>> _registros = _repo.streamRegistros();
  late final Stream<bool> _automatica = _repo.streamAutomaticaActivada();
  bool _trabajando = false;

  Future<void> _hacerCopia() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _trabajando = true);
    final registro = await _repo.hacerCopia(
      solicitante: widget.solicitante,
      tipo: TipoCopia.manual,
    );
    if (!mounted) {
      return;
    }
    setState(() => _trabajando = false);

    if (!registro.correcta) {
      messenger.showSnackBar(
        SnackBar(content: Text('La copia ha fallado: ${registro.error}')),
      );
      return;
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Copia hecha y comprobada: ${registro.documentos} documentos.',
        ),
        action: SnackBarAction(
          label: 'Descargar',
          onPressed: () => _descargar(registro),
        ),
      ),
    );
  }

  Future<void> _descargar(RegistroCopia registro) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final contenido = await _repo.leerContenido(
        solicitante: widget.solicitante,
        registro: registro,
      );
      final guardado = await widget.guardarArchivo(
        registro.nombreArchivo,
        contenido,
      );
      if (guardado) {
        messenger.showSnackBar(
          SnackBar(content: Text('Guardada como ${registro.nombreArchivo}.')),
        );
      }
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('No se ha podido descargar: $e')),
      );
    }
  }

  Future<void> _cambiarAutomatica(bool activar) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _repo.activarAutomatica(
        solicitante: widget.solicitante,
        activar: activar,
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('No se ha podido guardar: $e')),
      );
    }
  }

  // ---- Restaurar ----

  Future<bool> _confirmar(String titulo, String texto) async {
    final si = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(titulo),
        content: Text(texto),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Sí, restaurar'),
          ),
        ],
      ),
    );
    return si ?? false;
  }

  static const _avisoRestaurar =
      'Los datos actuales se sustituirán por los de la copia. Antes se guardará una copia de lo que hay ahora, '
      'por si necesitas deshacerlo. Lo que se haya creado después de la copia se mantiene.';

  Future<void> _restaurarUltima() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final ultima = await _repo.ultimaCopiaCorrecta(widget.solicitante);
      if (ultima == null) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Todavía no hay ninguna copia correcta.'),
          ),
        );
        return;
      }
      final ok = await _confirmar(
        '¿Restaurar la copia del ${_FilaRegistro._fecha(ultima.fecha)}?',
        _avisoRestaurar,
      );
      if (ok) {
        await _restaurarCon(() => _repo.restaurarUltima(widget.solicitante));
      }
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('No se ha podido restaurar: $e')),
      );
    }
  }

  Future<void> _restaurarArchivo() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final contenido = await widget.elegirArchivo();
      if (contenido == null || !mounted) {
        return;
      }
      final ok = await _confirmar(
        '¿Restaurar desde el archivo?',
        _avisoRestaurar,
      );
      if (ok) {
        await _restaurarCon(
          () => _repo.restaurar(
            solicitante: widget.solicitante,
            contenido: contenido,
          ),
        );
      }
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('No se ha podido restaurar: $e')),
      );
    }
  }

  Future<void> _restaurarCon(Future<int> Function() restaurar) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _trabajando = true);
    try {
      final documentos = await restaurar();
      messenger.showSnackBar(
        SnackBar(content: Text('Datos restaurados: $documentos documentos.')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('No se ha podido restaurar: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _trabajando = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final dias = PoliticaCopias.intervalo.inDays;

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        title: Text(
          'Copias de seguridad',
          style: TextStyle(color: p.primary, fontWeight: FontWeight.w800),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'La copia automática se hace cada $dias días, cuando entra un administrador. Las copias con más de un año se borran solas. '
                'Contienen datos personales de menores: guarda los archivos descargados solo en equipos del centro.',
                style: TextStyle(color: p.textSoft),
              ),
              const SizedBox(height: 12),
              StreamBuilder<bool>(
                stream: _automatica,
                builder: (context, snap) => SwitchListTile(
                  title: Text('Copia automática cada $dias días'),
                  value: snap.data ?? true,
                  onChanged: snap.hasData ? _cambiarAutomatica : null,
                ),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _trabajando ? null : _hacerCopia,
                icon: _trabajando
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.backup_outlined),
                label: Text(
                  _trabajando ? 'Haciendo la copia...' : 'Hacer copia ahora',
                ),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Restaurar',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: p.textDark,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Si se pierden o se estropean datos, vuelve a dejarlos como estaban en una copia.',
                style: TextStyle(color: p.textSoft),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  OutlinedButton.icon(
                    onPressed: _trabajando ? null : _restaurarUltima,
                    icon: const Icon(Icons.restore),
                    label: const Text('Restaurar la última copia'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _trabajando ? null : _restaurarArchivo,
                    icon: const Icon(Icons.upload_file),
                    label: const Text('Restaurar desde archivo'),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Text(
                'Registro de copias',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: p.textDark,
                ),
              ),
              const SizedBox(height: 8),
              StreamBuilder<List<RegistroCopia>>(
                stream: _registros,
                builder: (context, snap) {
                  if (snap.hasError) {
                    return const Text('No se ha podido cargar el registro.');
                  }
                  if (!snap.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snap.data!.isEmpty) {
                    return const Text('Todavía no hay ninguna copia.');
                  }
                  return Column(
                    children: [
                      for (final r in snap.data!)
                        _FilaRegistro(
                          registro: r,
                          onDescargar: () => _descargar(r),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Una línea del registro: tipo, fecha, tamaño y resultado.
class _FilaRegistro extends StatelessWidget {
  const _FilaRegistro({required this.registro, required this.onDescargar});

  final RegistroCopia registro;
  final VoidCallback onDescargar;

  static String _fecha(DateTime f) {
    String dos(int n) => n.toString().padLeft(2, '0');
    return '${dos(f.day)}/${dos(f.month)}/${f.year} ${dos(f.hour)}:${dos(f.minute)}';
  }

  static String _tamano(int bytes) {
    const kb = 1024;
    if (bytes < kb * kb) {
      return '${(bytes / kb).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (kb * kb)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = registro;
    final detalle = r.correcta
        ? '${r.documentos} documentos · ${_tamano(r.bytes)} · comprobada (SHA-256 ${r.checksum.substring(0, 8)}…)'
        : 'Error: ${r.error}';

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(
          r.correcta ? Icons.check_circle : Icons.error_outline,
          color: r.correcta ? p.greenDark : Colors.red.shade400,
        ),
        title: Text('${r.tipo.nombre} · ${_fecha(r.fecha)}'),
        subtitle: Text(detalle),
        trailing: r.correcta
            ? IconButton(
                tooltip: 'Descargar',
                onPressed: onDescargar,
                icon: const Icon(Icons.download),
              )
            : null,
      ),
    );
  }
}
