import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../core/tamanos.dart';

import '../core/app_colors.dart';
import '../models/pictograma_clave.dart';
import '../viewmodels/auth_view_model.dart';
import 'widgets/pictograma_imagen.dart';
import 'widgets/pictograma_password_pad.dart';

/// Se muestra en el primer acceso, cuando la contraseña o secuencia es temporal.
class CambiarPasswordPage extends StatefulWidget {
  const CambiarPasswordPage({super.key});

  @override
  State<CambiarPasswordPage> createState() => _CambiarPasswordPageState();
}

class _CambiarPasswordPageState extends State<CambiarPasswordPage> {
  final _nuevaCtrl = TextEditingController();
  final _repetirCtrl = TextEditingController();
  List<PictogramaClave> _nuevaSecuencia = const [];
  List<PictogramaClave> _repetirSecuencia = const [];
  bool _confirmandoSecuencia = false;
  String? _errorLocal;

  @override
  void dispose() {
    _nuevaCtrl.dispose();
    _repetirCtrl.dispose();
    super.dispose();
  }

  bool _secuenciasIguales(List<PictogramaClave> a, List<PictogramaClave> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id) return false;
    }
    return true;
  }

  Future<void> _guardar(bool usaPictos) async {
    if (usaPictos) {
      if (!_confirmandoSecuencia) {
        if (_nuevaSecuencia.length < PictogramaClave.longitudSecuencia) {
          setState(
            () => _errorLocal =
                'Selecciona ${PictogramaClave.longitudSecuencia} pictogramas.',
          );
          return;
        }
        setState(() {
          _errorLocal = null;
          _repetirSecuencia = const [];
          _confirmandoSecuencia = true;
        });
        return;
      }

      if (_repetirSecuencia.length < PictogramaClave.longitudSecuencia) {
        setState(
          () => _errorLocal =
              'Repite los ${PictogramaClave.longitudSecuencia} pictogramas para confirmar.',
        );
        return;
      }

      if (!_secuenciasIguales(_nuevaSecuencia, _repetirSecuencia)) {
        setState(() {
          _errorLocal =
              'Los pictogramas no coinciden con los anteriores. Inténtalo de nuevo.';
          _repetirSecuencia = const [];
        });
        return;
      }

      setState(() => _errorLocal = null);
      await context.read<AuthViewModel>().cambiarPassword(
        PictogramaClave.secuenciaAPassword(_nuevaSecuencia),
      );
      return;
    }

    final nueva = _nuevaCtrl.text;
    if (nueva.length < 6) {
      setState(() => _errorLocal = 'Mínimo 6 caracteres.');
      return;
    }
    if (nueva != _repetirCtrl.text) {
      setState(() => _errorLocal = 'Las contraseñas no coinciden.');
      return;
    }
    setState(() => _errorLocal = null);
    await context.read<AuthViewModel>().cambiarPassword(nueva);
  }

  InputDecoration _decoracion(String etiqueta) => InputDecoration(
    labelText: etiqueta,
    labelStyle: TextStyle(fontSize: context.letra(Letra.normal)),
    prefixIcon: const Icon(Icons.lock_outline, size: 32),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
  );

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final usaPictos = auth.usuario?.usaLoginPictogramas ?? false;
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
                            consulta: 'contraseña',
                            size: 56,
                            iconoReserva: Icons.lock_outline,
                          ),
                          const SizedBox(width: 14),
                          Flexible(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _confirmandoSecuencia
                                      ? 'Repite tus 4 pictogramas'
                                      : 'Elige tus 4 pictogramas',
                                  style: TextStyle(
                                    fontSize: context.letra(Letra.destacado),
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  _confirmandoSecuencia
                                      ? 'Pulsa otra vez los mismos 4 dibujos para confirmar.'
                                      : 'Elige 4 dibujos fáciles de recordar para entrar en tu agenda.',
                                  style: TextStyle(
                                    fontSize: context.letra(Letra.detalle),
                                    color: AppColors.textSoft,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      )
                    else ...[
                      const Center(
                        child: PictogramaImagen(
                          consulta: 'contraseña',
                          size: 110,
                          iconoReserva: Icons.lock_outline,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Crea tu contraseña',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: context.letra(Letra.titulo),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Es tu primer acceso. Cambia la contraseña temporal por una tuya.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: context.letra(Letra.normal),
                          color: AppColors.textSoft,
                        ),
                      ),
                    ],
                    SizedBox(height: usaPictos ? 14 : 28),
                    if (usaPictos)
                      PictogramaPasswordPad(
                        secuencia: _confirmandoSecuencia
                            ? _repetirSecuencia
                            : _nuevaSecuencia,
                        onChanged: (s) => setState(() {
                          if (_confirmandoSecuencia) {
                            _repetirSecuencia = s;
                          } else {
                            _nuevaSecuencia = s;
                          }
                          _errorLocal = null;
                        }),
                      )
                    else ...[
                      TextField(
                        controller: _nuevaCtrl,
                        obscureText: true,
                        style: TextStyle(
                          fontSize: context.letra(Letra.destacado),
                        ),
                        decoration: _decoracion('Nueva contraseña'),
                      ),
                      const SizedBox(height: 20),
                      TextField(
                        controller: _repetirCtrl,
                        obscureText: true,
                        onSubmitted: (_) => _guardar(false),
                        style: TextStyle(
                          fontSize: context.letra(Letra.destacado),
                        ),
                        decoration: _decoracion('Repite la contraseña'),
                      ),
                    ],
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
                    SizedBox(height: usaPictos ? 14 : 28),
                    FilledButton(
                      onPressed: auth.cargando
                          ? null
                          : () => _guardar(usaPictos),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        minimumSize: Size.fromHeight(usaPictos ? 62 : 76),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      child: Text(
                        usaPictos
                            ? (_confirmandoSecuencia
                                  ? 'GUARDAR MIS PICTOGRAMAS'
                                  : 'SIGUIENTE')
                            : 'GUARDAR CONTRASEÑA',
                        style: TextStyle(
                          fontSize: usaPictos ? 22 : 26,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (usaPictos && _confirmandoSecuencia) ...[
                          TextButton.icon(
                            onPressed: auth.cargando
                                ? null
                                : () => setState(() {
                                    _confirmandoSecuencia = false;
                                    _repetirSecuencia = const [];
                                    _errorLocal = null;
                                  }),
                            icon: const Icon(Icons.arrow_back),
                            label: Text(
                              'Volver a elegir',
                              style: TextStyle(
                                fontSize: context.letra(Letra.detalle),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                        ],
                        TextButton(
                          onPressed: () =>
                              context.read<AuthViewModel>().cerrarSesion(),
                          child: Text(
                            'Cerrar sesión',
                            style: TextStyle(
                              fontSize: context.letra(Letra.detalle),
                            ),
                          ),
                        ),
                      ],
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
