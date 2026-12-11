import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/usuario_repository.dart';
import '../models/ajustes_motricidad.dart';
import '../models/usuario.dart';

/// Ajustes de movimiento del alumno que ha iniciado sesión. Se escuchan en
/// tiempo real: si el profesor los cambia, se aplican al momento.
class MotricidadViewModel extends ChangeNotifier {
  MotricidadViewModel(this._repo);

  /// Solo para pruebas: ajustes fijos, sin escuchar a nadie.
  MotricidadViewModel.fijo(AjustesMotricidad ajustes)
    : _repo = null,
      _ajustes = ajustes;

  final UsuarioRepository? _repo;
  AjustesMotricidad _ajustes = const AjustesMotricidad();
  String? _uid;
  StreamSubscription<Usuario?>? _sub;
  bool _disposed = false;

  AjustesMotricidad get ajustes => _ajustes;

  /// Se llama cada vez que cambia el usuario con sesión iniciada.
  void seguirA(Usuario? usuario) {
    final repo = _repo;
    if (repo == null) return;
    final uid = usuario != null && usuario.tieneAgenda ? usuario.id : null;
    if (uid == _uid) return;
    _uid = uid;
    _sub?.cancel();
    _sub = null;
    _cambiar(usuario?.ajustesMotricidad ?? const AjustesMotricidad());
    if (uid == null) {
      // Profesorado, familias y administración no usan estos ajustes
      _cambiar(const AjustesMotricidad());
      return;
    }
    _sub = repo.streamUsuario(uid).listen((u) {
      if (u != null) _cambiar(u.ajustesMotricidad);
    });
  }

  /// Guarda los ajustes de cualquier alumno (el propio o, si es profesor,
  /// uno de su clase). Devuelve si se ha podido guardar.
  Future<bool> guardar(String alumnoId, AjustesMotricidad nuevos) async {
    final esPropio = alumnoId == _uid;
    final anteriores = _ajustes;
    if (esPropio) _cambiar(nuevos);
    try {
      await (_repo ?? UsuarioRepository()).guardarAjustesMotricidad(
        alumnoId,
        nuevos,
      );
      return true;
    } catch (e) {
      debugPrint('No se han podido guardar los ajustes de movimiento: $e');
      if (esPropio) _cambiar(anteriores);
      return false;
    }
  }

  void _cambiar(AjustesMotricidad nuevos) {
    if (nuevos == _ajustes) return;
    _ajustes = nuevos;
    // seguirA() se llama mientras se construye la app: avisar después
    scheduleMicrotask(() {
      if (!_disposed) notifyListeners();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _sub?.cancel();
    super.dispose();
  }
}
