import 'package:material_ui/material_ui.dart';

import '../core/app_theme.dart';
import '../data/usuario_repository.dart';
import '../models/ajustes_letra.dart';
import '../models/usuario.dart';

/// Colores, contraste y letra de la interfaz. Se guardan en el perfil de cada
/// usuario, así al entrar en cualquier tablet ve sus colores de siempre.
class ThemeViewModel extends ChangeNotifier {
  ThemeViewModel({UsuarioRepository? usuarios}) : _usuarios = usuarios;

  static const temaPorDefecto = TemaColor.azul;

  UsuarioRepository? _usuarios;
  TemaColor _temaActual = temaPorDefecto;
  bool _altoContraste = false;
  AjustesLetra _letra = const AjustesLetra();

  /// Usuario cuyas preferencias se están mostrando (null = sin sesión).
  String? _usuarioId;

  TemaColor get temaActual => _temaActual;
  bool get altoContraste => _altoContraste;
  AjustesLetra get letra => _letra;

  /// Al entrar o salir de la sesión: pone los colores guardados del usuario
  /// (o los de siempre si no hay nadie). No hace nada si ya son los suyos.
  void usarPreferenciasDe(Usuario? usuario) {
    if (usuario?.id == _usuarioId) {
      return;
    }
    _usuarioId = usuario?.id;
    _temaActual =
        TemaColor.values.asNameMap()[usuario?.temaInterfaz] ?? temaPorDefecto;
    _altoContraste = usuario?.altoContraste ?? false;
    _letra = usuario?.ajustesLetra ?? const AjustesLetra();
    notifyListeners();
  }

  void cambiarTema(TemaColor nuevoTema) {
    if (_temaActual != nuevoTema) {
      _temaActual = nuevoTema;
      notifyListeners(); // Avisa a main.dart para que redibuje la app
      _guardar();
    }
  }

  void toggleAltoContraste(bool valor) {
    if (_altoContraste != valor) {
      _altoContraste = valor;
      notifyListeners();
      _guardar();
    }
  }

  /// Tamaño y tipo de letra del usuario con sesión iniciada.
  Future<void> cambiarLetra(AjustesLetra nueva) async {
    if (_letra == nueva) {
      return;
    }
    _letra = nueva;
    notifyListeners();
    final id = _usuarioId;
    if (id == null) {
      return;
    }
    try {
      _usuarios ??= UsuarioRepository();
      await _usuarios!.guardarAjustesLetra(id, nueva);
    } catch (e) {
      debugPrint('No se ha podido guardar la letra: $e');
    }
  }

  Future<void> _guardar() async {
    final id = _usuarioId;
    if (id == null) {
      return;
    }
    try {
      _usuarios ??= UsuarioRepository();
      await _usuarios!.guardarPreferenciaTema(
        id,
        tema: _temaActual.name,
        altoContraste: _altoContraste,
      );
    } catch (e) {
      // Los colores ya se ven cambiados; si no se guardan, se pierden al salir
      debugPrint('No se han podido guardar los colores: $e');
    }
  }
}
