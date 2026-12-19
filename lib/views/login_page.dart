import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/tamanos.dart';
import '../data/audio_service.dart';
import '../data/auth_repository.dart';
import '../models/animal_clase.dart';
import '../models/clase.dart';
import '../models/perfil_acceso.dart';
import '../models/pictograma_clave.dart';
import '../viewmodels/auth_view_model.dart';
import 'widgets/avatar_usuario.dart';
import 'widgets/pictograma_imagen.dart';
import 'widgets/pictograma_password_pad.dart';
import 'widgets/routine_section.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, this.authRepository, this.audioService});

  /// Opcionales para pruebas sin Firebase ni canales nativos de audio.
  final AuthRepository? authRepository;
  final AudioService? audioService;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _usuarioCtrl = TextEditingController();
  final _passCtrl = TextEditingController();

  AudioService? _audio;
  bool _ocultar = true;
  Timer? _debounce;
  List<PictogramaClave> _secuencia = const [];
  String? _errorLocal;
  bool _mostrarErrorAuth = false;

  // Estado del inicio de sesión accesible por avatares
  bool _cargandoPerfiles = true;
  String? _errorCargaPerfiles;
  List<PerfilAcceso> _perfiles = const [];
  List<Clase> _clases = const [];

  /// Clase elegida al entrar: null = aún no, '' = alumnos sin clase.
  String? _claseElegida;
  int _pagina = 0;
  PerfilAcceso? _perfilSeleccionado;
  bool _modoManual = false;

  AudioService get _audioService =>
      _audio ??= widget.audioService ?? AudioService();

  @override
  void initState() {
    super.initState();
    _cargarPerfiles();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _usuarioCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _cargarPerfiles() async {
    setState(() {
      _cargandoPerfiles = true;
      _errorCargaPerfiles = null;
    });
    try {
      final repo = widget.authRepository ?? AuthRepository();
      final lista = await repo.listarPerfilesAlumnos();
      final clases = await repo.listarClasesLogin();
      if (!mounted) return;
      setState(() {
        _perfiles = lista;
        _clases = clases;
        _claseElegida = null;
        _cargandoPerfiles = false;
        _pagina = 0;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorCargaPerfiles =
            'No se pudieron cargar los avatares de los alumnos.';
        _cargandoPerfiles = false;
      });
    }
  }

  bool _sinClaseValida(PerfilAcceso p) =>
      p.claseId == null || !_clases.any((c) => c.id == p.claseId);

  /// Solo las clases que tienen algún alumno para entrar.
  List<Clase> get _clasesConAlumnos =>
      _clases.where((c) => _perfiles.any((p) => p.claseId == c.id)).toList();

  bool get _hayAlumnosSinClase => _perfiles.any(_sinClaseValida);

  /// Primero se elige la clase (si el centro tiene clases con alumnos).
  bool get _eligiendoClase =>
      _claseElegida == null && _clasesConAlumnos.isNotEmpty;

  /// Alumnos que se ven: los de la clase elegida, o todos si no hay clases.
  List<PerfilAcceso> get _perfilesVisibles {
    final clase = _claseElegida;
    if (clase == null || _clasesConAlumnos.isEmpty) return _perfiles;
    if (clase.isEmpty) return _perfiles.where(_sinClaseValida).toList();
    return _perfiles.where((p) => p.claseId == clase).toList();
  }

  Clase? get _claseActual {
    for (final c in _clases) {
      if (c.id == _claseElegida) return c;
    }
    return null;
  }

  void _elegirClase(String id) => setState(() {
    _claseElegida = id;
    _pagina = 0;
  });

  void _cambiarClase() => setState(() {
    _claseElegida = null;
    _pagina = 0;
  });

  void _seleccionarPerfil(PerfilAcceso perfil) {
    setState(() {
      _perfilSeleccionado = perfil;
      _modoManual = false;
      _secuencia = const [];
      _passCtrl.clear();
      _errorLocal = null;
      _mostrarErrorAuth = false;
    });
  }

  void _volverASeleccionAvatar() {
    setState(() {
      _perfilSeleccionado = null;
      _modoManual = false;
      _secuencia = const [];
      _passCtrl.clear();
      _errorLocal = null;
      _mostrarErrorAuth = false;
    });
  }

  void _irAModoManual() {
    setState(() {
      _modoManual = true;
      _perfilSeleccionado = null;
      _secuencia = const [];
      _passCtrl.clear();
      _errorLocal = null;
      _mostrarErrorAuth = false;
    });
  }

  void _onUsuarioChanged(String valor) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      setState(() {
        _secuencia = const [];
        _errorLocal = null;
        _mostrarErrorAuth = false;
      });
      context.read<AuthViewModel>().comprobarModoUsuario(valor);
    });
  }

  Future<void> _entrarConPerfil(PerfilAcceso perfil) async {
    final auth = context.read<AuthViewModel>();
    if (perfil.usaLoginPictogramas) {
      if (_secuencia.length < PictogramaClave.longitudSecuencia) {
        setState(() {
          _errorLocal =
              'Pulsa ${PictogramaClave.longitudSecuencia} pictogramas para entrar.';
        });
        return;
      }
      setState(() {
        _errorLocal = null;
        _mostrarErrorAuth = true;
      });
      final pass = PictogramaClave.secuenciaAPassword(_secuencia);
      await auth.iniciarSesion(perfil.nombreUsuario, pass);
      return;
    }

    final pass = _passCtrl.text;
    if (pass.isEmpty) {
      setState(() => _errorLocal = 'Escribe tu contraseña para entrar.');
      return;
    }
    setState(() {
      _errorLocal = null;
      _mostrarErrorAuth = true;
    });
    await auth.iniciarSesion(perfil.nombreUsuario, pass);
  }

  Future<void> _entrarManual() async {
    final usuario = _usuarioCtrl.text.trim();
    if (usuario.isEmpty) {
      setState(() => _errorLocal = 'Escribe tu nombre de usuario.');
      return;
    }

    final auth = context.read<AuthViewModel>();
    final modo = await auth.comprobarModoUsuario(usuario);

    if (modo == ModoLogin.pictogramas) {
      if (_secuencia.length < PictogramaClave.longitudSecuencia) {
        setState(() {
          _errorLocal =
              'Pulsa ${PictogramaClave.longitudSecuencia} pictogramas para entrar.';
        });
        return;
      }
      setState(() {
        _errorLocal = null;
        _mostrarErrorAuth = true;
      });
      final pass = PictogramaClave.secuenciaAPassword(_secuencia);
      await auth.iniciarSesion(usuario, pass);
    } else {
      final pass = _passCtrl.text;
      if (pass.isEmpty) {
        setState(() => _errorLocal = 'Escribe tu contraseña.');
        return;
      }
      setState(() {
        _errorLocal = null;
        _mostrarErrorAuth = true;
      });
      await auth.iniciarSesion(usuario, pass);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final p = context.palette;

    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: _modoManual
              ? _buildLoginManual(context, auth)
              : _perfilSeleccionado != null
              ? _buildLoginPerfil(context, auth, _perfilSeleccionado!)
              : _buildSeleccionAvatar(context),
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Paso 1: Selección visual de avatar del alumno (sin scroll, con flechas)
  // -------------------------------------------------------------------------
  Widget _buildSeleccionAvatar(BuildContext context) {
    final p = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CabeceraSeleccion(
          // Al elegir clase la pregunta va grande encima de los animales
          subtitulo: _eligiendoClase ? null : '¿Quién eres? Pulsa tu avatar',
          onEscuchar: () => _audioService.leerTexto(
            _eligiendoClase
                ? '¿De qué clase eres? Pulsa el animal de tu clase.'
                : '¿Quién eres? Elige tu dibujo para entrar en tu agenda.',
          ),
          claseActual: _eligiendoClase ? null : _claseActual,
          sinClase: !_eligiendoClase && _claseElegida == '',
          onCambiarClase: !_eligiendoClase && _claseElegida != null
              ? _cambiarClase
              : null,
          onAccesoManual: _irAModoManual,
        ),
        const SizedBox(height: 12),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(28),
              border: p.borderWidth > 0
                  ? Border.all(color: p.borderColor, width: p.borderWidth)
                  : null,
            ),
            child: _cuerpoAvatares(context),
          ),
        ),
      ],
    );
  }

  Widget _cuerpoAvatares(BuildContext context) {
    final p = context.palette;

    if (_cargandoPerfiles) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(
              'Cargando avatares...',
              style: TextStyle(
                fontSize: context.letra(Letra.normal),
                fontWeight: FontWeight.w700,
                color: p.textSoft,
              ),
            ),
          ],
        ),
      );
    }

    if (_errorCargaPerfiles != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_rounded,
              size: context.medida(64),
              color: p.primary,
            ),
            const SizedBox(height: 12),
            Text(
              _errorCargaPerfiles!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: context.letra(Letra.normal),
                fontWeight: FontWeight.w700,
                color: p.textDark,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: _cargarPerfiles,
                  icon: const Icon(Icons.refresh),
                  label: Text(
                    'Reintentar',
                    style: TextStyle(fontSize: context.letra(Letra.detalle)),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _irAModoManual,
                  icon: const Icon(Icons.person_outline),
                  label: Text(
                    'Acceso con usuario',
                    style: TextStyle(fontSize: context.letra(Letra.detalle)),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    if (_perfiles.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const PictogramaImagen(
              consulta: 'alumno',
              size: 110,
              iconoReserva: Icons.school_outlined,
            ),
            const SizedBox(height: 16),
            Text(
              'Todavía no hay alumnos registrados.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: context.letra(Letra.destacado),
                fontWeight: FontWeight.w800,
                color: p.textDark,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _irAModoManual,
              icon: const Icon(Icons.person_outline),
              style: FilledButton.styleFrom(
                backgroundColor: p.primary,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
              ),
              label: Text(
                'Entrar con usuario',
                style: TextStyle(
                  fontSize: context.letra(Letra.normal),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (_eligiendoClase) {
      return _GridClases(
        clases: _clasesConAlumnos,
        conSinClase: _hayAlumnosSinClase,
        onElegir: _elegirClase,
      );
    }

    final perfiles = _perfilesVisibles;
    return LayoutBuilder(
      builder: (context, c) {
        final separacion = context.medida(14);
        final minAncho = context.medida(180);
        final minAlto = context.medida(210);
        final altoNavegacion = context.medida(68);
        const huecoNavegacion = 12.0;

        final maxCols = ((c.maxWidth + separacion) / (minAncho + separacion))
            .floor()
            .clamp(1, 5);
        final maxRowsSinFlechas =
            ((c.maxHeight + separacion) / (minAlto + separacion)).floor().clamp(
              1,
              3,
            );

        final cabeTodoSinFlechas =
            perfiles.length <= maxCols * maxRowsSinFlechas;
        final altoDisponibleGrid = cabeTodoSinFlechas
            ? c.maxHeight
            : math.max(minAlto, c.maxHeight - altoNavegacion - huecoNavegacion);
        final maxRows =
            ((altoDisponibleGrid + separacion) / (minAlto + separacion))
                .floor()
                .clamp(1, 3);

        final porPagina = (maxCols * maxRows).clamp(1, 15);
        final totalPaginas = (perfiles.length / porPagina).ceil();
        final pagina = _pagina.clamp(0, totalPaginas - 1);
        final inicio = pagina * porPagina;
        final visibles = perfiles.sublist(
          inicio,
          math.min(inicio + porPagina, perfiles.length),
        );

        final usaGridCompacto = totalPaginas == 1 && visibles.length <= maxCols;
        final cols = usaGridCompacto ? visibles.length : maxCols;
        final rows = usaGridCompacto ? 1 : maxRows;

        Widget grid;
        if (usaGridCompacto) {
          final maxAnchoTarjeta = math.min(
            (c.maxWidth - separacion * (cols - 1)) / cols,
            context.medida(300),
          );
          final maxAltoTarjeta = math.min(
            altoDisponibleGrid,
            context.medida(360),
          );
          grid = Center(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < visibles.length; i++) ...[
                  if (i > 0) SizedBox(width: separacion),
                  SizedBox(
                    width: maxAnchoTarjeta,
                    height: maxAltoTarjeta,
                    child: _TarjetaAvatarAlumno(
                      perfil: visibles[i],
                      indice: inicio + i,
                      onTap: () => _seleccionarPerfil(visibles[i]),
                    ),
                  ),
                ],
              ],
            ),
          );
        } else {
          grid = Column(
            children: [
              for (var r = 0; r < rows; r++) ...[
                if (r > 0) SizedBox(height: separacion),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var col = 0; col < cols; col++) ...[
                        if (col > 0) SizedBox(width: separacion),
                        Expanded(
                          child: _celdaAlumno(visibles, r * cols + col, inicio),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          );
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragEnd: totalPaginas <= 1
              ? null
              : (d) {
                  final v = d.primaryVelocity ?? 0;
                  if (v < -200 && pagina < totalPaginas - 1) {
                    setState(() => _pagina = pagina + 1);
                  }
                  if (v > 200 && pagina > 0) {
                    setState(() => _pagina = pagina - 1);
                  }
                },
          child: Column(
            children: [
              Expanded(child: grid),
              if (totalPaginas > 1) ...[
                const SizedBox(height: huecoNavegacion),
                SizedBox(
                  height: altoNavegacion,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FlechaPagina(
                        key: const Key('login_flecha_anterior'),
                        icono: Icons.chevron_left_rounded,
                        etiqueta: 'Página anterior de alumnos',
                        onTap: pagina > 0
                            ? () => setState(() => _pagina = pagina - 1)
                            : null,
                      ),
                      Expanded(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: PuntosPagina(
                                total: totalPaginas,
                                actual: pagina,
                                onTap: (idx) => setState(() => _pagina = idx),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Text(
                              '${pagina + 1} / $totalPaginas',
                              style: TextStyle(
                                fontSize: context.letra(Letra.normal),
                                fontWeight: FontWeight.w800,
                                color: p.textSoft,
                              ),
                            ),
                          ],
                        ),
                      ),
                      FlechaPagina(
                        key: const Key('login_flecha_siguiente'),
                        icono: Icons.chevron_right_rounded,
                        etiqueta: 'Página siguiente de alumnos',
                        onTap: pagina < totalPaginas - 1
                            ? () => setState(() => _pagina = pagina + 1)
                            : null,
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _celdaAlumno(List<PerfilAcceso> visibles, int idx, int inicioGlobal) {
    if (idx >= visibles.length) return const SizedBox.shrink();
    final perfil = visibles[idx];
    return _TarjetaAvatarAlumno(
      perfil: perfil,
      indice: inicioGlobal + idx,
      onTap: () => _seleccionarPerfil(perfil),
    );
  }

  // -------------------------------------------------------------------------
  // Paso 2: Introducir contraseña (pictogramas o texto) tras elegir avatar
  // -------------------------------------------------------------------------
  Widget _buildLoginPerfil(
    BuildContext context,
    AuthViewModel auth,
    PerfilAcceso perfil,
  ) {
    final p = context.palette;
    final usaPictos = perfil.usaLoginPictogramas;
    final error = _errorLocal ?? (_mostrarErrorAuth ? auth.error : null);

    return Center(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxAncho = math.min(
            constraints.maxWidth,
            usaPictos ? 880.0 : 620.0,
          );
          final compacto = constraints.maxHeight < 680;

          return SizedBox(
            width: maxAncho,
            height: constraints.maxHeight,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(
                  width: maxAncho,
                  child: Card(
                    color: p.surface,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
                      side: p.borderWidth > 0
                          ? BorderSide(
                              color: p.borderColor,
                              width: p.borderWidth,
                            )
                          : BorderSide.none,
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: usaPictos ? 28 : 36,
                        vertical: compacto ? 16 : 24,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              _BotonVolver(
                                key: const Key('login_volver_avatares'),
                                etiqueta: 'Volver',
                                onTap: auth.cargando
                                    ? null
                                    : _volverASeleccionAvatar,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    AvatarUsuario(
                                      nombre: perfil.nombre,
                                      fotoUrl: perfil.fotoUrl,
                                      size: compacto ? 56 : 72,
                                    ),
                                    const SizedBox(width: 14),
                                    Flexible(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            perfil.nombre,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: context.letra(
                                                compacto
                                                    ? Letra.normal
                                                    : Letra.destacado,
                                              ),
                                              fontWeight: FontWeight.w800,
                                              color: p.textDark,
                                            ),
                                          ),
                                          Text(
                                            usaPictos
                                                ? 'Elige tus 4 pictogramas secretos'
                                                : 'Escribe tu contraseña',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize:
                                                  context.letra(Letra.detalle) *
                                                  0.82,
                                              color: p.textSoft,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              _BotonAudioLogin(
                                tooltip: 'Escuchar instrucciones',
                                onTap: () => _audioService.leerTexto(
                                  usaPictos
                                      ? 'Hola ${perfil.nombre}. Elige tus cuatro pictogramas secretos para entrar.'
                                      : 'Hola ${perfil.nombre}. Escribe tu contraseña para entrar.',
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: compacto ? 12 : 18),
                          if (usaPictos)
                            PictogramaPasswordPad(
                              compacto: compacto,
                              secuencia: _secuencia,
                              onChanged: (nueva) => setState(() {
                                _secuencia = nueva;
                                _errorLocal = null;
                                _mostrarErrorAuth = false;
                              }),
                            )
                          else
                            TextField(
                              controller: _passCtrl,
                              obscureText: _ocultar,
                              onSubmitted: (_) => _entrarConPerfil(perfil),
                              style: TextStyle(
                                fontSize: context.letra(Letra.destacado),
                              ),
                              decoration: _decoracion(
                                'Contraseña',
                                Icons.lock_outline,
                                sufijo: IconButton(
                                  iconSize: 32,
                                  tooltip: _ocultar
                                      ? 'Mostrar contraseña'
                                      : 'Ocultar contraseña',
                                  icon: Icon(
                                    _ocultar
                                        ? Icons.visibility
                                        : Icons.visibility_off,
                                  ),
                                  onPressed: () =>
                                      setState(() => _ocultar = !_ocultar),
                                ),
                              ),
                            ),
                          if (error != null) ...[
                            const SizedBox(height: 10),
                            Text(
                              error,
                              style: TextStyle(
                                color: Colors.red,
                                fontSize: context.letra(Letra.detalle),
                                fontWeight: FontWeight.w600,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                          SizedBox(height: compacto ? 12 : 18),
                          FilledButton(
                            key: const Key('login_boton_entrar'),
                            onPressed: auth.cargando
                                ? null
                                : () => _entrarConPerfil(perfil),
                            style: FilledButton.styleFrom(
                              backgroundColor: p.primary,
                              minimumSize: Size.fromHeight(compacto ? 58 : 66),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                            child: auth.cargando
                                ? const SizedBox(
                                    height: 28,
                                    width: 28,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 3,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(
                                    'ENTRAR',
                                    style: TextStyle(
                                      fontSize: compacto ? 22 : 26,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Modo manual para profesorado, familias y administración (sin scroll)
  // -------------------------------------------------------------------------
  Widget _buildLoginManual(BuildContext context, AuthViewModel auth) {
    final p = context.palette;
    final usaPictos = auth.modoLoginDetectado == ModoLogin.pictogramas;
    final error = _errorLocal ?? (_mostrarErrorAuth ? auth.error : null);

    return Center(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxAncho = math.min(
            constraints.maxWidth,
            usaPictos ? 880.0 : 620.0,
          );
          final compacto = constraints.maxHeight < 680;

          return SizedBox(
            width: maxAncho,
            height: constraints.maxHeight,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(
                  width: maxAncho,
                  child: Card(
                    color: p.surface,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
                      side: p.borderWidth > 0
                          ? BorderSide(
                              color: p.borderColor,
                              width: p.borderWidth,
                            )
                          : BorderSide.none,
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: usaPictos ? 28 : 36,
                        vertical: compacto ? 16 : 28,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: _BotonVolver(
                              key: const Key('login_volver_desde_manual'),
                              etiqueta: 'Elegir avatar',
                              onTap: auth.cargando
                                  ? null
                                  : _volverASeleccionAvatar,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              PictogramaImagen(
                                consulta: 'agenda',
                                size: usaPictos ? 56 : 76,
                                iconoReserva: Icons.menu_book_outlined,
                              ),
                              const SizedBox(width: 14),
                              Flexible(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Mi Agenda',
                                      style: TextStyle(
                                        fontSize: usaPictos ? 32 : 38,
                                        fontWeight: FontWeight.w800,
                                        color: p.primary,
                                      ),
                                    ),
                                    Text(
                                      usaPictos
                                          ? 'Elige tus 4 pictogramas secretos para entrar'
                                          : 'Escribe tu nombre de usuario y tu contraseña',
                                      style: TextStyle(
                                        fontSize: usaPictos ? 16 : 19,
                                        color: p.textSoft,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: usaPictos ? 14 : 24),
                          TextField(
                            controller: _usuarioCtrl,
                            onChanged: _onUsuarioChanged,
                            textInputAction: TextInputAction.next,
                            autocorrect: false,
                            style: TextStyle(fontSize: usaPictos ? 22 : 24),
                            decoration: _decoracion(
                              'Nombre de usuario',
                              Icons.person_outline,
                              compacto: usaPictos || compacto,
                            ),
                          ),
                          SizedBox(height: usaPictos ? 12 : 18),
                          if (usaPictos)
                            PictogramaPasswordPad(
                              compacto: compacto,
                              secuencia: _secuencia,
                              onChanged: (nueva) => setState(() {
                                _secuencia = nueva;
                                _errorLocal = null;
                                _mostrarErrorAuth = false;
                              }),
                            )
                          else
                            TextField(
                              controller: _passCtrl,
                              obscureText: _ocultar,
                              onSubmitted: (_) => _entrarManual(),
                              style: TextStyle(
                                fontSize: context.letra(Letra.normal),
                              ),
                              decoration: _decoracion(
                                'Contraseña',
                                Icons.lock_outline,
                                compacto: compacto,
                                sufijo: IconButton(
                                  iconSize: 30,
                                  tooltip: _ocultar
                                      ? 'Mostrar contraseña'
                                      : 'Ocultar contraseña',
                                  icon: Icon(
                                    _ocultar
                                        ? Icons.visibility
                                        : Icons.visibility_off,
                                  ),
                                  onPressed: () =>
                                      setState(() => _ocultar = !_ocultar),
                                ),
                              ),
                            ),
                          if (error != null) ...[
                            const SizedBox(height: 10),
                            Text(
                              error,
                              style: TextStyle(
                                color: Colors.red,
                                fontSize: context.letra(Letra.detalle),
                                fontWeight: FontWeight.w600,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                          SizedBox(height: usaPictos ? 14 : 22),
                          FilledButton(
                            onPressed: auth.cargando ? null : _entrarManual,
                            style: FilledButton.styleFrom(
                              backgroundColor: p.primary,
                              minimumSize: Size.fromHeight(
                                usaPictos || compacto ? 60 : 68,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                            child: auth.cargando
                                ? const SizedBox(
                                    height: 28,
                                    width: 28,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 3,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(
                                    'ENTRAR',
                                    style: TextStyle(
                                      fontSize: usaPictos ? 24 : 26,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  InputDecoration _decoracion(
    String etiqueta,
    IconData icono, {
    Widget? sufijo,
    bool compacto = false,
  }) {
    return InputDecoration(
      labelText: etiqueta,
      labelStyle: TextStyle(fontSize: compacto ? 19 : 22),
      prefixIcon: Icon(icono, size: compacto ? 28 : 32),
      suffixIcon: sufijo,
      contentPadding: EdgeInsets.symmetric(
        horizontal: 16,
        vertical: compacto ? 14 : 22,
      ),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
    );
  }
}

class _CabeceraSeleccion extends StatelessWidget {
  const _CabeceraSeleccion({
    this.subtitulo,
    required this.onEscuchar,
    required this.onAccesoManual,
    this.claseActual,
    this.sinClase = false,
    this.onCambiarClase,
  });

  final String? subtitulo;
  final Clase? claseActual;
  final bool sinClase;
  final VoidCallback? onCambiarClase;

  final VoidCallback onEscuchar;
  final VoidCallback onAccesoManual;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
        border: p.borderWidth > 0
            ? Border.all(color: p.borderColor, width: p.borderWidth)
            : null,
      ),
      child: Row(
        children: [
          PictogramaImagen(
            consulta: 'agenda',
            size: context.medida(56),
            iconoReserva: Icons.menu_book_outlined,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Mi Agenda',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: context.letra(Letra.destacado),
                    fontWeight: FontWeight.w800,
                    color: p.primary,
                    height: 1.1,
                  ),
                ),
                if (subtitulo != null)
                  Text(
                    subtitulo!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: context.letra(Letra.detalle) * 0.9,
                      fontWeight: FontWeight.w600,
                      color: p.textSoft,
                    ),
                  ),
              ],
            ),
          ),
          if (onCambiarClase != null) ...[
            _BotonCambiarClase(
              clase: claseActual,
              sinClase: sinClase,
              onTap: onCambiarClase!,
            ),
            const SizedBox(width: 10),
          ],
          _BotonAudioLogin(tooltip: 'Escuchar ayuda', onTap: onEscuchar),
          const SizedBox(width: 10),
          OutlinedButton.icon(
            key: const Key('login_boton_manual'),
            onPressed: onAccesoManual,
            icon: const Icon(Icons.person_outline, size: 22),
            style: OutlinedButton.styleFrom(
              foregroundColor: p.primary,
              side: BorderSide(color: p.primary.withAlpha(120), width: 1.5),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              minimumSize: const Size(0, 52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            label: Text(
              'Entrar con usuario',
              style: TextStyle(
                fontSize: context.letra(Letra.detalle) * 0.82,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TarjetaAvatarAlumno extends StatelessWidget {
  const _TarjetaAvatarAlumno({
    required this.perfil,
    required this.indice,
    required this.onTap,
  });

  final PerfilAcceso perfil;
  final int indice;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fondo = p.acento(indice);

    return Semantics(
      container: true,
      onTap: onTap,
      button: true,
      label: 'Entrar como ${perfil.nombre}',
      excludeSemantics: true,
      child: Material(
        color: fondo,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: p.borderWidth > 0
                    ? p.borderColor
                    : p.primary.withAlpha(80),
                width: p.borderWidth > 0 ? p.borderWidth : 2,
              ),
            ),
            child: LayoutBuilder(
              builder: (context, c) {
                final sizeAvatar = math
                    .min(c.maxWidth * 0.72, c.maxHeight * 0.65)
                    .clamp(56.0, 160.0);

                return Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AvatarUsuario(
                      nombre: perfil.nombre,
                      fotoUrl: perfil.fotoUrl,
                      size: sizeAvatar,
                    ),
                    SizedBox(height: math.max(6, c.maxHeight * 0.05)),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: c.maxWidth),
                          child: Text(
                            perfil.nombre,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: context.letra(Letra.normal),
                              fontWeight: FontWeight.w800,
                              color: p.textDark,
                            ),
                          ),
                        ),
                      ),
                    ),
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

class _BotonVolver extends StatelessWidget {
  const _BotonVolver({super.key, required this.etiqueta, this.onTap});

  final String etiqueta;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      container: true,
      onTap: onTap,
      button: true,
      label: etiqueta,
      excludeSemantics: true,
      child: Material(
        color: p.tabTrack,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minWidth: 110, minHeight: 54),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.arrow_back_rounded, size: 28, color: p.primary),
                const SizedBox(width: 6),
                Text(
                  etiqueta,
                  style: TextStyle(
                    fontSize: context.letra(Letra.detalle) * 0.85,
                    fontWeight: FontWeight.w800,
                    color: p.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BotonAudioLogin extends StatelessWidget {
  const _BotonAudioLogin({required this.tooltip, required this.onTap});

  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      container: true,
      onTap: onTap,
      button: true,
      label: tooltip,
      excludeSemantics: true,
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: p.green,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: context.medida(54),
              height: context.medida(54),
              child: Icon(
                Icons.volume_up_rounded,
                color: Colors.white,
                size: context.medida(30),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Paso 0 del inicio de sesión: el alumno pulsa el animal de su clase.
class _GridClases extends StatelessWidget {
  const _GridClases({
    required this.clases,
    required this.conSinClase,
    required this.onElegir,
  });

  final List<Clase> clases;

  /// Hay alumnos sin clase: se añade una tarjeta para ellos.
  final bool conSinClase;
  final ValueChanged<String> onElegir;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tarjetas = <Widget>[
      for (final c in clases)
        _TarjetaClase(
          dibujo: c.animalClase?.dibujo,
          nombre: c.nombre,
          fondo: c.animalClase?.fondo ?? p.cardTint,
          onTap: () => onElegir(c.id),
        ),
      if (conSinClase)
        _TarjetaClase(
          dibujo: null,
          nombre: 'Sin clase',
          fondo: p.tabTrack,
          onTap: () => onElegir(''),
        ),
    ];

    return LayoutBuilder(
      builder: (context, c) {
        const sep = 18.0;
        final n = tarjetas.length;
        // Hasta 4 por fila; con muchas clases se pasa a otra fila (y si no
        // caben, se baja con el dedo)
        final cols = math.min(n, 4);
        final ancho = math.min(
          (c.maxWidth - sep * (cols - 1)) / cols,
          context.medida(250),
        );
        final alto = math.min(ancho * 1.05, context.medida(260));
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: c.maxHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '¿De qué clase eres?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: context.letra(Letra.titulo) * 1.15,
                    fontWeight: FontWeight.w800,
                    color: p.textDark,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Pulsa el animal de tu clase',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: context.letra(Letra.normal),
                    fontWeight: FontWeight.w600,
                    color: p.textSoft,
                  ),
                ),
                const SizedBox(height: 28),
                Wrap(
                  spacing: sep,
                  runSpacing: sep,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final t in tarjetas)
                      SizedBox(width: ancho, height: alto, child: t),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TarjetaClase extends StatelessWidget {
  const _TarjetaClase({
    required this.dibujo,
    required this.nombre,
    required this.fondo,
    required this.onTap,
  });

  final String? dibujo;
  final String nombre;
  final Color fondo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      container: true,
      button: true,
      onTap: onTap,
      label: 'Clase $nombre',
      excludeSemantics: true,
      child: Material(
        color: fondo,
        borderRadius: BorderRadius.circular(28),
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: p.borderWidth > 0
                    ? p.borderColor
                    : p.primary.withAlpha(60),
                width: p.borderWidth > 0 ? p.borderWidth : 2,
              ),
            ),
            child: Column(
              children: [
                Expanded(
                  child: FittedBox(
                    child: dibujo != null
                        ? Text(dibujo!, style: const TextStyle(fontSize: 90))
                        : Icon(
                            Icons.groups_rounded,
                            size: 90,
                            color: p.textSoft,
                          ),
                  ),
                ),
                const SizedBox(height: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    nombre,
                    style: TextStyle(
                      fontSize: context.letra(Letra.destacado),
                      fontWeight: FontWeight.w800,
                      color: p.textDark,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// En la lista de alumnos: muestra la clase elegida y deja volver a elegir.
class _BotonCambiarClase extends StatelessWidget {
  const _BotonCambiarClase({
    required this.clase,
    required this.sinClase,
    required this.onTap,
  });

  final Clase? clase;
  final bool sinClase;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final AnimalClase? animal = clase?.animalClase;
    final nombre = sinClase ? 'Sin clase' : (clase?.nombre ?? '');
    return Semantics(
      container: true,
      button: true,
      onTap: onTap,
      label: 'Estás en la clase $nombre. Pulsa para cambiar de clase',
      excludeSemantics: true,
      child: Material(
        color: animal?.fondo ?? p.tabTrack,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: const Key('login_cambiar_clase'),
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.arrow_back_rounded, color: p.textDark),
                const SizedBox(width: 6),
                if (animal != null)
                  Text(
                    animal.dibujo,
                    style: TextStyle(fontSize: context.letra(Letra.destacado)),
                  )
                else
                  Icon(Icons.groups_rounded, color: p.textSoft, size: 30),
                const SizedBox(width: 8),
                Text(
                  nombre,
                  style: TextStyle(
                    fontSize: context.letra(Letra.detalle),
                    fontWeight: FontWeight.w800,
                    color: p.textDark,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
