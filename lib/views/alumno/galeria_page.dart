import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../data/galeria_repository.dart';
import '../../models/foto_galeria.dart';
import '../../models/usuario.dart';
import '../widgets/lista_paginada.dart';
import 'subir_foto_page.dart';

String _fechaCorta(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// HU 41: galería del alumno. Sin scroll ni ventanas emergentes: las fotos se
/// reparten en páginas (flechas abajo) y los avisos salen escritos en pantalla.
///
/// - Sin [amigoId]: dos pestañas, "Mis fotos" (privadas y compartidas, las que
///   ha subido él) y "Salgo yo" (fotos de otros en las que está etiquetado).
/// - Con [amigoId]: solo las fotos de ese amigo en las que el alumno está
///   etiquetado (lo que ve al pulsar a un amigo en "Mis amigos").
class GaleriaPage extends StatefulWidget {
  const GaleriaPage({
    super.key,
    required this.yo,
    this.amigoId,
    this.amigoNombre,
    this.galeria,
  });

  final Usuario yo;
  final String? amigoId;
  final String? amigoNombre;

  /// Solo para pruebas.
  final GaleriaRepository? galeria;

  @override
  State<GaleriaPage> createState() => _GaleriaPageState();
}

class _GaleriaPageState extends State<GaleriaPage> {
  late final GaleriaRepository _galeria = widget.galeria ?? GaleriaRepository();
  final List<StreamSubscription<dynamic>> _subs = [];

  List<FotoGaleria> _mias = const [];
  List<FotoGaleria> _etiquetado = const [];
  bool _puedeSubir = false;

  bool get _esDeAmigo => widget.amigoId != null;

  @override
  void initState() {
    super.initState();
    void error(Object e) => debugPrint('Error en la galería: $e');
    if (!_esDeAmigo) {
      _subs.add(
        _galeria.streamMisFotos(widget.yo.id).listen((l) {
          if (mounted) setState(() => _mias = l);
        }, onError: error),
      );
      _galeria
          .puedeUsarGaleria(widget.yo)
          .then((v) {
            if (mounted) setState(() => _puedeSubir = v);
          })
          .catchError((Object e) => error(e));
    }
    _subs.add(
      _galeria.streamFotosEtiquetado(widget.yo.id).listen((l) {
        if (mounted) setState(() => _etiquetado = l);
      }, onError: error),
    );
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  Future<void> _subir() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SubirFotoPage(yo: widget.yo, galeria: _galeria),
      ),
    );
  }

  void _abrir(FotoGaleria foto) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) =>
            VisorFotoPage(yo: widget.yo, foto: foto, galeria: _galeria),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final titulo = _esDeAmigo
        ? 'Fotos de ${widget.amigoNombre ?? 'mi amigo'}'
        : 'Mi galería';
    final appBarTitulo = Text(
      titulo,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: p.primary,
        fontWeight: FontWeight.w800,
        fontSize: context.letra(Letra.destacado),
      ),
    );

    if (_esDeAmigo) {
      final deAmigo = _etiquetado
          .where((f) => f.propietarioId == widget.amigoId)
          .toList();
      return Scaffold(
        backgroundColor: p.background,
        appBar: AppBar(title: appBarTitulo),
        body: SafeArea(
          child: _RejillaFotos(
            fotos: deAmigo,
            alAbrir: _abrir,
            vacio: 'Todavía no te ha etiquetado en ninguna foto.',
          ),
        ),
      );
    }

    final estiloTab = TextStyle(
      fontSize: context.letra(Letra.detalle),
      fontWeight: FontWeight.w800,
    );
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: p.background,
        appBar: AppBar(
          title: appBarTitulo,
          bottom: TabBar(
            labelColor: p.primary,
            unselectedLabelColor: p.textSoft,
            indicatorColor: p.primary,
            labelStyle: estiloTab,
            unselectedLabelStyle: estiloTab,
            tabs: const [
              Tab(icon: Icon(Icons.lock_rounded), text: 'Mis fotos'),
              Tab(icon: Icon(Icons.people_alt_rounded), text: 'Salgo yo'),
            ],
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: _puedeSubir
                    ? SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _subir,
                          icon: const Icon(Icons.add_photo_alternate_rounded),
                          style: FilledButton.styleFrom(
                            minimumSize: Size(0, context.medida(60)),
                            textStyle: TextStyle(
                              fontSize: context.letra(Letra.normal),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          label: const Text('Subir una foto'),
                        ),
                      )
                    : Text(
                        'Tu familia aún no ha dado permiso para subir fotos.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: context.letra(Letra.detalle),
                          color: p.textSoft,
                        ),
                      ),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _RejillaFotos(
                      fotos: _mias,
                      alAbrir: _abrir,
                      mostrarCandado: true,
                      vacio:
                          'Todavía no tienes fotos.\nPulsa «Subir una foto» o súbelas desde un plan de la tarde.',
                    ),
                    _RejillaFotos(
                      fotos: _etiquetado,
                      alAbrir: _abrir,
                      vacio: 'Todavía nadie te ha etiquetado en una foto.',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fotos en filas de 2 (o 3 en pantallas anchas), sin scroll: se pasa de página
/// con las flechas, como en el resto de la app.
class _RejillaFotos extends StatelessWidget {
  const _RejillaFotos({
    required this.fotos,
    required this.alAbrir,
    required this.vacio,
    this.mostrarCandado = false,
  });

  final List<FotoGaleria> fotos;
  final void Function(FotoGaleria) alAbrir;
  final String vacio;
  final bool mostrarCandado;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (fotos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.photo_library_rounded, size: 80, color: p.textSoft),
              const SizedBox(height: 12),
              Text(
                vacio,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: context.letra(Letra.normal),
                  color: p.textSoft,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final ancho = MediaQuery.sizeOf(context).width;
    final columnas = ancho >= 700 ? 3 : 2;
    const hueco = 10.0;
    // Fotos algo más bajas que anchas para que quepan varias filas por página
    final lado = ((ancho - 32 - hueco * (columnas - 1)) / columnas) * 0.75;
    final filas = <ElementoPagina>[];
    for (var i = 0; i < fotos.length; i += columnas) {
      final grupo = fotos.skip(i).take(columnas).toList();
      filas.add(
        ElementoPagina(
          alto: lado + hueco,
          child: Padding(
            padding: const EdgeInsets.only(bottom: hueco),
            child: Row(
              children: [
                for (var j = 0; j < columnas; j++) ...[
                  if (j > 0) const SizedBox(width: hueco),
                  Expanded(
                    child: j < grupo.length
                        ? _Miniatura(
                            foto: grupo[j],
                            alto: lado,
                            alPulsar: () => alAbrir(grupo[j]),
                            mostrarCandado: mostrarCandado,
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }
    return ListaPaginada(
      etiquetaAnterior: 'Fotos anteriores',
      etiquetaSiguiente: 'Fotos siguientes',
      elementos: filas,
    );
  }
}

class _Miniatura extends StatelessWidget {
  const _Miniatura({
    required this.foto,
    required this.alto,
    required this.alPulsar,
    required this.mostrarCandado,
  });

  final FotoGaleria foto;
  final double alto;
  final VoidCallback alPulsar;
  final bool mostrarCandado;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      container: true,
      onTap: alPulsar,
      button: true,
      label: foto.esCompartida
          ? 'Foto compartida de ${foto.propietarioNombre}'
          : 'Foto privada de ${foto.propietarioNombre}',
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: alPulsar,
          child: SizedBox(
            height: alto,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Semantics(
                    container: true,
                    image: true,
                    label: 'Foto',
                    child: ExcludeSemantics(
                      child: Image.network(
                        foto.url,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => ColoredBox(
                          color: p.surface,
                          child: Icon(
                            Icons.broken_image_rounded,
                            color: p.textSoft,
                            size: 48,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (mostrarCandado)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: CircleAvatar(
                        radius: 18,
                        backgroundColor: p.surface,
                        child: Icon(
                          foto.esCompartida
                              ? Icons.people_alt_rounded
                              : Icons.lock_rounded,
                          size: 22,
                          color: p.primary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Una foto a pantalla completa. Quien la subió puede borrarla (con la
/// pregunta escrita en la propia pantalla, no en una ventana) y un etiquetado
/// puede quitarse de ella y dejar de verla.
class VisorFotoPage extends StatefulWidget {
  const VisorFotoPage({
    super.key,
    required this.yo,
    required this.foto,
    required this.galeria,
  });

  final Usuario yo;
  final FotoGaleria foto;
  final GaleriaRepository galeria;

  @override
  State<VisorFotoPage> createState() => _VisorFotoPageState();
}

class _VisorFotoPageState extends State<VisorFotoPage> {
  bool _confirmandoBorrado = false;
  bool _ocupado = false;
  String? _error;

  Future<void> _ejecutar(Future<void> Function() accion) async {
    if (_ocupado) return;
    setState(() {
      _ocupado = true;
      _error = null;
    });
    try {
      await accion();
      if (mounted) Navigator.of(context).pop();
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
          _error = 'No se ha podido hacer. Inténtalo otra vez.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final yo = widget.yo;
    final foto = widget.foto;
    final esMia = foto.esDe(yo.id);
    final con = [
      for (final e in foto.etiquetadosNombres.entries)
        if (e.key != yo.id) e.value,
    ];
    final detalle = StringBuffer(
      esMia
          ? 'Subida el ${_fechaCorta(foto.fecha)}'
          : 'De ${foto.propietarioNombre} · ${_fechaCorta(foto.fecha)}',
    );
    if (foto.tareaNombre.isNotEmpty) detalle.write(' · ${foto.tareaNombre}');

    final estiloBoton = TextStyle(
      fontSize: context.letra(Letra.normal),
      fontWeight: FontWeight.w800,
    );
    final alto = Size(0, context.medida(60));

    Widget acciones;
    if (esMia && _confirmandoBorrado) {
      acciones = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            foto.esCompartida
                ? '¿Borrar la foto? Los amigos etiquetados dejarán de verla.'
                : '¿Borrar la foto de tu galería?',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: context.letra(Letra.normal),
              fontWeight: FontWeight.w800,
              color: p.textDark,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _ocupado
                      ? null
                      : () => setState(() => _confirmandoBorrado = false),
                  style: OutlinedButton.styleFrom(
                    minimumSize: alto,
                    textStyle: estiloBoton,
                  ),
                  child: const Text('No, quedarme'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: _ocupado
                      ? null
                      : () => _ejecutar(
                          () => widget.galeria.borrarFoto(yo: yo, foto: foto),
                        ),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.red.shade700,
                    minimumSize: alto,
                    textStyle: estiloBoton,
                  ),
                  child: Text(_ocupado ? 'Borrando…' : 'Sí, borrar'),
                ),
              ),
            ],
          ),
        ],
      );
    } else if (esMia) {
      acciones = OutlinedButton.icon(
        onPressed: () => setState(() => _confirmandoBorrado = true),
        icon: const Icon(Icons.delete_rounded),
        style: OutlinedButton.styleFrom(
          minimumSize: alto,
          textStyle: estiloBoton,
        ),
        label: const Text('Borrar foto'),
      );
    } else if (foto.estaEtiquetado(yo.id)) {
      acciones = OutlinedButton.icon(
        onPressed: _ocupado
            ? null
            : () => _ejecutar(
                () => widget.galeria.quitarmeDeFoto(yo: yo, foto: foto),
              ),
        icon: const Icon(Icons.person_remove_rounded),
        style: OutlinedButton.styleFrom(
          minimumSize: alto,
          textStyle: estiloBoton,
        ),
        label: Text(_ocupado ? 'Quitando…' : 'Quitarme de la foto'),
      );
    } else {
      acciones = const SizedBox.shrink();
    }

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        title: Text(
          esMia
              ? (foto.esCompartida ? 'Foto compartida' : 'Foto privada')
              : 'Foto de ${foto.propietarioNombre}',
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Semantics(
                    container: true,
                    image: true,
                    label: 'Foto ampliada',
                    child: ExcludeSemantics(
                      child: Image.network(
                        foto.url,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => Icon(
                          Icons.broken_image_rounded,
                          color: p.textSoft,
                          size: 80,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                detalle.toString(),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: context.letra(Letra.detalle),
                  color: p.textSoft,
                ),
              ),
              if (con.isNotEmpty)
                Text(
                  esMia
                      ? 'Etiquetados: ${con.join(', ')}'
                      : 'También sale: ${con.join(', ')}',
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: context.letra(Letra.detalle),
                    fontWeight: FontWeight.w800,
                    color: p.textDark,
                  ),
                ),
              if (_error != null) ...[
                const SizedBox(height: 6),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: context.letra(Letra.detalle),
                    fontWeight: FontWeight.w800,
                    color: p.orange,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              acciones,
            ],
          ),
        ),
      ),
    );
  }
}
