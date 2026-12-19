import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/app_theme.dart';
import '../core/tamanos.dart';
import '../models/opcion_animo.dart';
import '../models/tarea.dart';
import '../viewmodels/agenda_view_model.dart';
import 'alumno/subir_foto_page.dart';
import 'widgets/pictograma_imagen.dart';

/// HU 40 / HU 22: al pulsar \"hecha\" en una actividad de ocio se abre esta
/// pantalla para decir cómo se ha sentido el alumno (pictogramas de emociones
/// y estrellas). Es una pantalla entera, sin ventanas emergentes ni scroll.
///
/// Como la pantalla nueva no ve los providers de la agenda, se le pasa el
/// ViewModel. Devuelve true si la tarea ha quedado hecha (con su valoración o
/// con \"Ahora no\"), y false si se vuelve atrás sin terminarla.
Future<bool> abrirValoracionTarea(
  BuildContext context, {
  required AgendaViewModel vm,
  required Tarea tarea,
}) async {
  final hecha = await Navigator.of(context).push<bool>(
    MaterialPageRoute(
      builder: (_) => ValoracionTareaPage(vm: vm, tarea: tarea),
    ),
  );
  // HU 41: ya valorada la tarea, se ofrece (opcional) guardar una foto
  if (hecha == true && context.mounted) {
    await ofrecerFotoTrasTarea(context, tarea: tarea);
  }
  return hecha ?? false;
}

class ValoracionTareaPage extends StatefulWidget {
  const ValoracionTareaPage({super.key, required this.vm, required this.tarea});

  final AgendaViewModel vm;
  final Tarea tarea;

  @override
  State<ValoracionTareaPage> createState() => _ValoracionTareaPageState();
}

class _ValoracionTareaPageState extends State<ValoracionTareaPage> {
  String? _emocion;
  int _estrellas = 0;
  bool _guardando = false;
  String? _error;

  Future<void> _guardar() async {
    final e = _emocion;
    if (e == null || _guardando) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    final ok = await widget.vm.guardarValoracion(
      widget.tarea.id,
      e,
      _estrellas,
    );
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _guardando = false;
        _error = 'No se ha podido guardar. Inténtalo otra vez.';
      });
    }
  }

  /// Sin decir cómo se ha sentido: la tarea queda hecha igualmente.
  Future<void> _ahoraNo() async {
    if (_guardando) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    final ok = await widget.vm.completarTarea(widget.tarea.id);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _guardando = false;
        _error = 'No se ha podido guardar. Inténtalo otra vez.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final soloPicto = context.soloPictogramas;
    final animos = widget.vm.animos;
    final ancho = MediaQuery.sizeOf(context).width;
    // En pantallas estrechas las emociones van en dos filas
    final filas = ancho >= 700 || animos.length <= 3 ? 1 : 2;
    final porFila = (animos.length / filas).ceil();

    TextStyle pregunta() => TextStyle(
      fontSize: context.letra(Letra.destacado),
      fontWeight: FontWeight.w800,
      color: p.textDark,
    );

    final urlPicto = widget.tarea.pictogramas.isNotEmpty
        ? widget.tarea.pictogramas.first.urlResuelta
        : null;
    final preguntaEmocion = '¿Cómo te has sentido en ${widget.tarea.nombre}?';

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        title: soloPicto
            ? Row(
                children: [
                  PictogramaImagen(
                    url: urlPicto,
                    id: widget.tarea.pictogramaId,
                    consulta: widget.tarea.nombre,
                    size: 44,
                    iconoReserva: Icons.event_note_outlined,
                    decorativa: true,
                  ),
                  const SizedBox(width: 10),
                  Semantics(
                    container: true,
                    button: true,
                    onTap: () => widget.vm.readAloud(widget.tarea.nombre),
                    label: 'Escuchar ${widget.tarea.nombre}',
                    excludeSemantics: true,
                    child: Material(
                      color: p.green,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => widget.vm.readAloud(widget.tarea.nombre),
                        child: const SizedBox(
                          width: 48,
                          height: 48,
                          child: Icon(
                            Icons.volume_up_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : Text(
                widget.tarea.nombre,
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
              if (soloPicto)
                Center(
                  child: Semantics(
                    container: true,
                    button: true,
                    onTap: () => widget.vm.readAloud(preguntaEmocion),
                    label: preguntaEmocion,
                    excludeSemantics: true,
                    child: Material(
                      color: p.green,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => widget.vm.readAloud(preguntaEmocion),
                        child: const SizedBox(
                          width: 56,
                          height: 56,
                          child: Icon(
                            Icons.volume_up_rounded,
                            color: Colors.white,
                            size: 32,
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              else
                Text(
                  '¿Cómo te has sentido en esta actividad?',
                  textAlign: TextAlign.center,
                  style: pregunta(),
                ),
              const SizedBox(height: 10),
              Expanded(
                flex: 5,
                child: Column(
                  children: [
                    for (var f = 0; f < filas; f++) ...[
                      if (f > 0) const SizedBox(height: 10),
                      Expanded(
                        child: Row(
                          children: [
                            for (
                              var i = f * porFila;
                              i < math.min((f + 1) * porFila, animos.length);
                              i++
                            ) ...[
                              if (i > f * porFila) const SizedBox(width: 10),
                              Expanded(
                                child: _Emocion(
                                  animo: animos[i],
                                  seleccionada: _emocion == animos[i].id,
                                  onTap: () {
                                    setState(() => _emocion = animos[i].id);
                                    if (soloPicto) {
                                      widget.vm.readAloud(animos[i].etiqueta);
                                    }
                                  },
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
              if (!soloPicto)
                Text(
                  '¿Te ha gustado esta actividad?',
                  textAlign: TextAlign.center,
                  style: pregunta(),
                ),
              SizedBox(
                height: context.medida(72),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 1; i <= 5; i++)
                        // El nombre va en el propio botón
                        IconButton(
                          tooltip: i == 1 ? '1 estrella' : '$i estrellas',
                          iconSize: 54,
                          onPressed: () => setState(
                            () => _estrellas = _estrellas == i ? 0 : i,
                          ),
                          icon: Icon(
                            i <= _estrellas ? Icons.star : Icons.star_border,
                            color: p.amber,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: context.letra(Letra.detalle),
                      fontWeight: FontWeight.w700,
                      color: p.orange,
                    ),
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: soloPicto
                        ? Semantics(
                            container: true,
                            button: true,
                            enabled: !_guardando,
                            onTap: _guardando ? null : _ahoraNo,
                            label: 'Ahora no',
                            excludeSemantics: true,
                            child: OutlinedButton(
                              onPressed: _guardando ? null : _ahoraNo,
                              style: OutlinedButton.styleFrom(
                                minimumSize: Size.fromHeight(
                                  context.medida(64),
                                ),
                              ),
                              child: const Icon(Icons.close, size: 32),
                            ),
                          )
                        : OutlinedButton(
                            onPressed: _guardando ? null : _ahoraNo,
                            style: OutlinedButton.styleFrom(
                              minimumSize: Size.fromHeight(context.medida(64)),
                            ),
                            child: Text(
                              'Ahora no',
                              style: TextStyle(
                                fontSize: context.letra(Letra.normal),
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: soloPicto
                        ? Semantics(
                            container: true,
                            button: true,
                            enabled: _emocion != null && !_guardando,
                            onTap: _emocion == null || _guardando
                                ? null
                                : _guardar,
                            label: 'Guardar',
                            excludeSemantics: true,
                            child: FilledButton(
                              onPressed: _emocion == null || _guardando
                                  ? null
                                  : _guardar,
                              style: FilledButton.styleFrom(
                                backgroundColor: p.greenDark,
                                foregroundColor: Colors.white,
                                minimumSize: Size.fromHeight(
                                  context.medida(64),
                                ),
                              ),
                              child: const Icon(Icons.check, size: 34),
                            ),
                          )
                        : FilledButton.icon(
                            onPressed: _emocion == null || _guardando
                                ? null
                                : _guardar,
                            icon: const Icon(Icons.check, size: 28),
                            label: Text(
                              'GUARDAR',
                              style: TextStyle(
                                fontSize: context.letra(Letra.normal),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: p.greenDark,
                              foregroundColor: Colors.white,
                              minimumSize: Size.fromHeight(context.medida(64)),
                            ),
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Una emoción grande: el pictograma ocupa todo el hueco que le queda.
class _Emocion extends StatelessWidget {
  const _Emocion({
    required this.animo,
    required this.seleccionada,
    required this.onTap,
  });

  final OpcionAnimo animo;
  final bool seleccionada;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final soloPicto = context.soloPictogramas;
    final forma = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(
        color: seleccionada ? p.green : Colors.transparent,
        width: 4,
      ),
    );
    final alturaTexto = soloPicto ? 0.0 : context.letra(Letra.detalle) * 1.6;
    return Semantics(
      container: true,
      onTap: onTap,
      button: true,
      selected: seleccionada,
      label: animo.etiqueta,
      excludeSemantics: true,
      child: Material(
        color: seleccionada ? p.selectedBg : p.cardTint,
        shape: forma,
        child: InkWell(
          customBorder: forma,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: LayoutBuilder(
              builder: (context, c) {
                final lado = math.max(
                  24.0,
                  math.min(c.maxWidth, c.maxHeight - alturaTexto - 4),
                );
                return Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    PictogramaImagen(
                      consulta: animo.etiqueta.toLowerCase(),
                      size: lado,
                      iconoReserva: animo.icono,
                    ),
                    if (!soloPicto) ...[
                      const SizedBox(height: 4),
                      Text(
                        animo.etiqueta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: context.letra(Letra.detalle),
                          fontWeight: FontWeight.w800,
                          color: p.textDark,
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
