import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/tamanos.dart';
import '../data/audio_service.dart';
import '../data/auth_repository.dart';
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
      if (!mounted) return;
      setState(() {
        _perfiles = lista;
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
          onEscuchar: () => _audioService.leerTexto(
            '¿Quién eres? Elige tu dibujo para entrar en tu agenda.',
          ),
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
            _perfiles.length <= maxCols * maxRowsSinFlechas;
        final altoDisponibleGrid = cabeTodoSinFlechas
            ? c.maxHeight
            : math.max(minAlto, c.maxHeight - altoNavegacion - huecoNavegacion);
        final maxRows =
            ((altoDisponibleGrid + separacion) / (minAlto + separacion))
                .floor()
                .clamp(1, 3);

        final porPagina = (maxCols * maxRows).clamp(1, 15);
        final totalPaginas = (_perfiles.length / porPagina).ceil();
        final pagina = _pagina.clamp(0, totalPaginas - 1);
        final inicio = pagina * porPagina;
        final visibles = _perfiles.sublist(
          inicio,
          math.min(inicio + porPagina, _perfiles.length),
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
                              style: const TextStyle(fontSize: 26),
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
                              style: const TextStyle(
                                color: Colors.red,
                                fontSize: 18,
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
                              style: const TextStyle(fontSize: 24),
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
                              style: const TextStyle(
                                color: Colors.red,
                                fontSize: 18,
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
    required this.onEscuchar,
    required this.onAccesoManual,
  });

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
                Text(
                  '¿Quién eres? Pulsa tu avatar',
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
