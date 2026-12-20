import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../data/amistad_repository.dart';
import '../../data/galeria_repository.dart';
import '../../data/storage_repositoty.dart';
import '../../data/usuario_repository.dart';
import '../../models/foto_galeria.dart';
import '../../models/tarea.dart';
import '../../models/usuario.dart';
import '../../viewmodels/auth_view_model.dart';
import '../widgets/avatar_usuario.dart';
import '../widgets/lista_paginada.dart';

/// HU 41: justo después de valorar un plan de tiempo libre se ofrece (de forma
/// opcional) guardar una foto. Solo sale si el alumno tiene acceso a Mi tiempo
/// libre y su familia le deja subir fotos. Nunca impide terminar la tarea.
Future<void> ofrecerFotoTrasTarea(
  BuildContext context, {
  required Tarea tarea,
}) async {
  try {
    final yo = context.read<AuthViewModel>().usuario;
    if (yo == null || !yo.puedeUsarTiempoLibre) {
      debugPrint('Galería: sin sesión o sin acceso a Mi tiempo libre');
      return;
    }
    final galeria = GaleriaRepository();
    if (!await galeria.puedeUsarGaleria(yo)) {
      debugPrint('Galería: la familia no ha dado el permiso «Subir fotos»');
      return;
    }
    if (!context.mounted) return;
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SubirFotoPage(
          yo: yo,
          tareaId: tarea.id,
          tareaNombre: tarea.nombre,
          galeria: galeria,
        ),
      ),
    );
  } catch (e) {
    // La foto es opcional: si algo falla (o no hay sesión), la tarea sigue hecha
    debugPrint('Galería: no se pudo ofrecer la foto: $e');
  }
}

enum _Paso { ofrecer, vista, etiquetar, listo }

/// HU 41: subir una foto en pasos, cada uno en una pantalla entera, sin
/// ventanas emergentes ni scroll (los avisos salen escritos en la propia
/// pantalla y los amigos se reparten en páginas):
/// 1. ofrecer y elegir la foto, 2. ver cómo queda, 3. etiquetar (opcional),
/// 4. confirmación. Sin etiquetas, la foto es privada.
class SubirFotoPage extends StatefulWidget {
  const SubirFotoPage({
    super.key,
    required this.yo,
    this.tareaId = '',
    this.tareaNombre = '',
    this.galeria,
    this.amistades,
    this.usuarios,
    this.almacenamiento,
  });

  final Usuario yo;
  final String tareaId;
  final String tareaNombre;

  /// Solo para pruebas: repositorios alternativos.
  final GaleriaRepository? galeria;
  final AmistadRepository? amistades;
  final UsuarioRepository? usuarios;
  final StorageRepository? almacenamiento;

  @override
  State<SubirFotoPage> createState() => _SubirFotoPageState();
}

class _SubirFotoPageState extends State<SubirFotoPage> {
  late final GaleriaRepository _galeria = widget.galeria ?? GaleriaRepository();
  late final AmistadRepository _amistades =
      widget.amistades ?? AmistadRepository();
  late final UsuarioRepository _usuarios =
      widget.usuarios ?? UsuarioRepository();
  late final StorageRepository _almacenamiento =
      widget.almacenamiento ?? StorageRepository();

  _Paso _paso = _Paso.ofrecer;
  ArchivoFoto? _foto;
  List<Usuario> _amigos = const [];
  final Set<String> _elegidos = {};
  ResultadoSubida? _resultado;
  bool _ocupado = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargarAmigos();
  }

  /// Solo se pueden etiquetar amigos con acceso y con el permiso de etiquetado.
  Future<void> _cargarAmigos() async {
    try {
      final solicitudes = await _amistades
          .streamSolicitudes(widget.yo.id)
          .first;
      final ids = AmistadRepository.amigosDe(solicitudes, widget.yo.id);
      if (ids.isEmpty) return;
      final todos = await _usuarios.streamUsuariosConAgenda().first;
      final candidatos = <Usuario>[];
      for (final u in todos.where((u) => ids.contains(u.id))) {
        // Si falla la comprobación de un amigo, los demás siguen saliendo
        try {
          if (await _galeria.puedeEtiquetar(autor: widget.yo, amigo: u)) {
            candidatos.add(u);
          } else {
            debugPrint('No se puede etiquetar a ${u.nombre}');
          }
        } catch (e) {
          debugPrint('No se pudo comprobar a ${u.nombre}: $e');
        }
      }
      candidatos.sort((a, b) => a.nombre.compareTo(b.nombre));
      if (mounted) setState(() => _amigos = candidatos);
    } catch (e) {
      debugPrint('No se pudieron cargar los amigos: $e');
    }
  }

  Future<void> _elegir() async {
    if (_ocupado) return;
    try {
      final archivo = await _almacenamiento.elegirFotoGaleria();
      if (archivo == null) return;
      // Se rechaza ya, antes de enseñarla o subirla
      GaleriaRepository.validarArchivo(
        nombre: archivo.nombre,
        bytes: archivo.bytes,
      );
      if (!mounted) return;
      setState(() {
        _foto = archivo;
        _paso = _Paso.vista;
        _error = null;
      });
    } on GaleriaException catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No se ha podido abrir la foto. Inténtalo otra vez.',
        );
      }
    }
  }

  Future<void> _guardar({required bool conEtiquetas}) async {
    final foto = _foto;
    if (foto == null || _ocupado) return;
    setState(() {
      _ocupado = true;
      _error = null;
    });
    try {
      final url = await _almacenamiento.subirFotoGaleria(
        foto,
        alumnoId: widget.yo.id,
      );
      final resultado = await _galeria.subirFoto(
        autor: widget.yo,
        url: url,
        tareaId: widget.tareaId,
        tareaNombre: widget.tareaNombre,
        etiquetar: conEtiquetas
            ? [
                for (final u in _amigos)
                  if (_elegidos.contains(u.id)) u,
              ]
            : const [],
      );
      if (!mounted) return;
      setState(() {
        _resultado = resultado;
        _paso = _Paso.listo;
        _ocupado = false;
      });
    } on GaleriaException catch (e) {
      if (mounted) {
        setState(() {
          _ocupado = false;
          _error = e.mensaje;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _ocupado = false;
          _error = 'No se ha podido guardar. Inténtalo otra vez.';
        });
      }
    }
  }

  void _salir(bool guardada) => Navigator.of(context).pop(guardada);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final titulo = widget.tareaNombre.isEmpty
        ? 'Subir una foto'
        : widget.tareaNombre;

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        title: Text(
          titulo,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: p.primary,
            fontWeight: FontWeight.w800,
            fontSize: context.letra(Letra.destacado),
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: switch (_paso) {
            _Paso.ofrecer => _ofrecer(context),
            _Paso.vista => _vista(context),
            _Paso.etiquetar => _etiquetar(context),
            _Paso.listo => _listo(context),
          },
        ),
      ),
    );
  }

  // ------------------------------------------------------------- piezas

  TextStyle _texto(
    BuildContext context,
    double tam, {
    bool negrita = false,
    Color? color,
  }) => TextStyle(
    fontSize: context.letra(tam),
    fontWeight: negrita ? FontWeight.w800 : FontWeight.w500,
    color: color ?? context.palette.textDark,
  );

  TextStyle _estiloBoton(BuildContext context) => TextStyle(
    fontSize: context.letra(Letra.normal),
    fontWeight: FontWeight.w800,
  );

  Size _tamBoton(BuildContext context) => Size(0, context.medida(64));

  /// Aviso escrito en la propia pantalla (nada de ventanas emergentes).
  Widget _avisoError(BuildContext context) {
    final e = _error;
    if (e == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: context.palette.orangeSoft,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(Icons.info_rounded, color: context.palette.orange),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                e,
                style: _texto(context, Letra.detalle, negrita: true),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _boton(
    BuildContext context, {
    required String texto,
    required IconData icono,
    required VoidCallback? alPulsar,
    bool lleno = true,
    Color? color,
  }) {
    final estilo = _estiloBoton(context);
    return lleno
        ? FilledButton.icon(
            onPressed: alPulsar,
            icon: Icon(icono),
            style: FilledButton.styleFrom(
              backgroundColor: color,
              minimumSize: _tamBoton(context),
              textStyle: estilo,
            ),
            label: Text(texto),
          )
        : OutlinedButton.icon(
            onPressed: alPulsar,
            icon: Icon(icono),
            style: OutlinedButton.styleFrom(
              minimumSize: _tamBoton(context),
              textStyle: estilo,
            ),
            label: Text(texto),
          );
  }

  // -------------------------------------------------------- paso 1: ofrecer

  Widget _ofrecer(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '¿Quieres guardar una foto de este plan?',
          textAlign: TextAlign.center,
          style: _texto(context, Letra.destacado, negrita: true),
        ),
        const SizedBox(height: 6),
        Text(
          'Es opcional. Si no etiquetas a nadie, solo la verás tú.',
          textAlign: TextAlign.center,
          style: _texto(context, Letra.detalle, color: p.textSoft),
        ),
        Expanded(
          child: Center(
            child: Icon(
              Icons.photo_camera_back_rounded,
              size: context.medida(120),
              color: p.textSoft,
            ),
          ),
        ),
        _avisoError(context),
        Row(
          children: [
            Expanded(
              child: _boton(
                context,
                texto: 'Ahora no',
                icono: Icons.close_rounded,
                lleno: false,
                alPulsar: () => _salir(false),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: _boton(
                context,
                texto: 'Elegir foto',
                icono: Icons.add_photo_alternate_rounded,
                alPulsar: _elegir,
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ---------------------------------------------------------- paso 2: vista

  Widget _vista(BuildContext context) {
    final p = context.palette;
    final foto = _foto!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Así se verá tu foto',
          textAlign: TextAlign.center,
          style: _texto(context, Letra.destacado, negrita: true),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Image.memory(foto.bytes, fit: BoxFit.contain),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _amigos.isEmpty
              ? 'No hay amigos que puedas etiquetar ahora mismo. Solo la verás tú.'
              : 'Si no etiquetas a nadie, solo la verás tú.',
          textAlign: TextAlign.center,
          style: _texto(context, Letra.detalle, color: p.textSoft),
        ),
        const SizedBox(height: 8),
        _avisoError(context),
        Row(
          children: [
            Expanded(
              child: _boton(
                context,
                texto: _ocupado ? 'Guardando…' : 'Guardar para mí',
                icono: Icons.lock_rounded,
                color: p.greenDark,
                alPulsar: _ocupado ? null : () => _guardar(conEtiquetas: false),
              ),
            ),
            if (_amigos.isNotEmpty) ...[
              const SizedBox(width: 12),
              Expanded(
                child: _boton(
                  context,
                  texto: 'Etiquetar amigos',
                  icono: Icons.people_alt_rounded,
                  alPulsar: _ocupado
                      ? null
                      : () => setState(() {
                          _paso = _Paso.etiquetar;
                          _error = null;
                        }),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _boton(
                context,
                texto: 'Otra foto',
                icono: Icons.refresh_rounded,
                lleno: false,
                alPulsar: _ocupado ? null : _elegir,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _boton(
                context,
                texto: 'Ahora no',
                icono: Icons.close_rounded,
                lleno: false,
                alPulsar: _ocupado ? null : () => _salir(false),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ------------------------------------------------------- paso 3: etiquetar

  Widget _etiquetar(BuildContext context) {
    final p = context.palette;
    final altoFila = math.max(context.medida(60), 56.0) + 22;
    final n = _elegidos.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '¿A quién quieres etiquetar?',
          textAlign: TextAlign.center,
          style: _texto(context, Letra.destacado, negrita: true),
        ),
        const SizedBox(height: 4),
        Text(
          'Solo ellos verán esta foto, además de ti.',
          textAlign: TextAlign.center,
          style: _texto(context, Letra.detalle, color: p.textSoft),
        ),
        Expanded(
          child: ListaPaginada(
            padding: const EdgeInsets.symmetric(vertical: 8),
            etiquetaAnterior: 'Amigos anteriores',
            etiquetaSiguiente: 'Amigos siguientes',
            elementos: [
              for (final amigo in _amigos)
                ElementoPagina(
                  alto: altoFila,
                  child: _FilaEtiqueta(
                    usuario: amigo,
                    elegido: _elegidos.contains(amigo.id),
                    alPulsar: _ocupado
                        ? null
                        : () => setState(
                            () => _elegidos.contains(amigo.id)
                                ? _elegidos.remove(amigo.id)
                                : _elegidos.add(amigo.id),
                          ),
                  ),
                ),
            ],
          ),
        ),
        _avisoError(context),
        Row(
          children: [
            Expanded(
              child: _boton(
                context,
                texto: 'Atrás',
                icono: Icons.arrow_back_rounded,
                lleno: false,
                alPulsar: _ocupado
                    ? null
                    : () => setState(() {
                        _paso = _Paso.vista;
                        _error = null;
                      }),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: _boton(
                context,
                texto: _ocupado
                    ? 'Guardando…'
                    : n == 0
                    ? 'Guardar para mí'
                    : 'Guardar y compartir ($n)',
                icono: n == 0 ? Icons.lock_rounded : Icons.check_rounded,
                color: p.greenDark,
                alPulsar: _ocupado ? null : () => _guardar(conEtiquetas: true),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ----------------------------------------------------------- paso 4: listo

  Widget _listo(BuildContext context) {
    final p = context.palette;
    final r = _resultado!;
    final nombres = r.foto.etiquetadosNombres.values.toList();
    final texto = r.foto.esCompartida
        ? '¡Foto guardada y compartida con ${nombres.join(', ')}!'
        : '¡Foto guardada! Solo la ves tú.';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.check_circle_rounded,
                  size: context.medida(120),
                  color: p.greenDark,
                ),
                const SizedBox(height: 12),
                Text(
                  texto,
                  textAlign: TextAlign.center,
                  style: _texto(context, Letra.destacado, negrita: true),
                ),
                if (r.sinPermiso.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    'No se ha podido etiquetar a: ${r.sinPermiso.join(', ')}.',
                    textAlign: TextAlign.center,
                    style: _texto(context, Letra.detalle, color: p.textSoft),
                  ),
                ],
              ],
            ),
          ),
        ),
        _boton(
          context,
          texto: 'Listo',
          icono: Icons.check_rounded,
          color: p.greenDark,
          alPulsar: () => _salir(true),
        ),
      ],
    );
  }
}

class _FilaEtiqueta extends StatelessWidget {
  const _FilaEtiqueta({
    required this.usuario,
    required this.elegido,
    required this.alPulsar,
  });

  final Usuario usuario;
  final bool elegido;
  final VoidCallback? alPulsar;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final estilo = TextStyle(
      fontSize: context.letra(Letra.normal),
      fontWeight: FontWeight.w800,
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: elegido ? p.selectedBg : p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: elegido ? p.greenDark : p.divider,
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          AvatarUsuario(
            nombre: usuario.nombre,
            fotoUrl: usuario.fotoUrl,
            size: context.medida(60),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              usuario.nombre,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: context.letra(Letra.normal),
                fontWeight: FontWeight.w800,
                color: p.textDark,
              ),
            ),
          ),
          elegido
              ? FilledButton.icon(
                  onPressed: alPulsar,
                  icon: const Icon(Icons.check_rounded),
                  style: FilledButton.styleFrom(
                    backgroundColor: p.greenDark,
                    minimumSize: const Size(0, 56),
                    textStyle: estilo,
                  ),
                  label: const Text('Etiquetado'),
                )
              : OutlinedButton.icon(
                  onPressed: alPulsar,
                  icon: const Icon(Icons.person_add_alt_1_rounded),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 56),
                    textStyle: estilo,
                  ),
                  label: const Text('Etiquetar'),
                ),
        ],
      ),
    );
  }
}
