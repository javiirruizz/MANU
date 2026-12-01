import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_colors.dart';
import '../models/pictograma_clave.dart';
import '../viewmodels/auth_view_model.dart';
import 'widgets/pictograma_imagen.dart';
import 'widgets/pictograma_password_pad.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _usuarioCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _ocultar = true;
  Timer? _debounce;
  List<PictogramaClave> _secuencia = const [];
  String? _errorLocal;

  @override
  void dispose() {
    _debounce?.cancel();
    _usuarioCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  void _onUsuarioChanged(String valor) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      setState(() {
        _secuencia = const [];
        _errorLocal = null;
      });
      context.read<AuthViewModel>().comprobarModoUsuario(valor);
    });
  }

  Future<void> _entrar() async {
    final usuario = _usuarioCtrl.text.trim();
    if (usuario.isEmpty) return;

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
      setState(() => _errorLocal = null);
      final pass = PictogramaClave.secuenciaAPassword(_secuencia);
      await auth.iniciarSesion(usuario, pass);
    } else {
      final pass = _passCtrl.text;
      if (pass.isEmpty) return;
      setState(() => _errorLocal = null);
      await auth.iniciarSesion(usuario, pass);
    }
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
        vertical: compacto ? 14 : 24,
      ),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final usaPictos = auth.modoLoginDetectado == ModoLogin.pictogramas;
    final error = _errorLocal ?? auth.error;

    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(usaPictos ? 12 : 24),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: usaPictos ? 880 : 640),
            child: Card(
              color: AppColors.surface,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: usaPictos ? 28 : 40,
                  vertical: usaPictos ? 20 : 40,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (usaPictos)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const PictogramaImagen(
                            consulta: 'agenda',
                            size: 56,
                            iconoReserva: Icons.menu_book_outlined,
                          ),
                          const SizedBox(width: 14),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: const [
                              Text(
                                'Mi Agenda',
                                style: TextStyle(
                                  fontSize: 32,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primary,
                                ),
                              ),
                              Text(
                                'Elige tus 4 pictogramas secretos para entrar',
                                style: TextStyle(
                                  fontSize: 17,
                                  color: AppColors.textSoft,
                                ),
                              ),
                            ],
                          ),
                        ],
                      )
                    else ...[
                      const Center(
                        child: PictogramaImagen(
                          consulta: 'agenda',
                          size: 120,
                          iconoReserva: Icons.menu_book_outlined,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Mi Agenda',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 48,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Escribe tu nombre de usuario y tu contraseña',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 22,
                          color: AppColors.textSoft,
                        ),
                      ),
                    ],
                    SizedBox(height: usaPictos ? 14 : 32),
                    TextField(
                      controller: _usuarioCtrl,
                      onChanged: _onUsuarioChanged,
                      textInputAction: TextInputAction.next,
                      autocorrect: false,
                      style: TextStyle(fontSize: usaPictos ? 22 : 26),
                      decoration: _decoracion(
                        'Nombre de usuario',
                        Icons.person_outline,
                        compacto: usaPictos,
                      ),
                    ),
                    SizedBox(height: usaPictos ? 12 : 20),
                    if (usaPictos)
                      PictogramaPasswordPad(
                        secuencia: _secuencia,
                        onChanged: (nueva) => setState(() {
                          _secuencia = nueva;
                          _errorLocal = null;
                        }),
                      )
                    else
                      TextField(
                        controller: _passCtrl,
                        obscureText: _ocultar,
                        onSubmitted: (_) => _entrar(),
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
                    SizedBox(height: usaPictos ? 14 : 28),
                    FilledButton(
                      onPressed: auth.cargando ? null : _entrar,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        minimumSize: Size.fromHeight(usaPictos ? 62 : 76),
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
                                fontSize: usaPictos ? 24 : 28,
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
  }
}