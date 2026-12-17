import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

class AudioService {
  FlutterTts? _tts;
  Future<FlutterTts>? _ttsFuture;
  AudioPlayer? _audioPlayer;
  AudioPlayer? _completed;

  Future<FlutterTts> _getTts() {
    if (_tts != null) return Future.value(_tts!);
    return _ttsFuture ??= () async {
      final tts = FlutterTts();
      try {
        await tts.setLanguage('es-ES'); // Español por defecto
      } catch (e) {
        debugPrint('Error configurando idioma TTS: $e');
      }
      try {
        await tts.setVolume(1.0);
      } catch (e) {
        debugPrint('Error configurando volumen TTS: $e');
      }
      try {
        await tts.setPitch(1.0);
      } catch (e) {
        debugPrint('Error configurando tono TTS: $e');
      }
      try {
        // En web `speechRate` usa otra escala (0.85 ~= velocidad clara)
        await tts.setSpeechRate(kIsWeb ? 0.85 : 0.45);
      } catch (e) {
        debugPrint('Error configurando velocidad TTS: $e');
      }
      _tts = tts;
      return tts;
    }();
  }

  AudioPlayer _getAudioPlayer() => _audioPlayer ??= AudioPlayer();

  AudioPlayer _getCompletedPlayer() => _completed ??= AudioPlayer();

  Future<void> leerTexto(String texto) async {
    if (texto.trim().isEmpty) return;
    try {
      await _audioPlayer?.stop(); // Detiene cualquier audio previo
    } catch (_) {}
    try {
      final tts = await _getTts();
      try {
        await tts.stop();
      } catch (_) {}
      await tts.speak(texto);
    } catch (e) {
      debugPrint('Error al leer texto con TTS: $e');
    }
  }

  Future<void> reproducirAudio(String url) async {
    await _tts?.stop(); // Detiene la voz robótica si estaba hablando
    await _getAudioPlayer().play(UrlSource(url));
  }

  Future<void> detenerTodo() async {
    await _tts?.stop();
    await _audioPlayer?.stop();
  }

  Future<void> reproducirExito() async {
    final player = _getCompletedPlayer();
    await player.stop();
    await player.play(AssetSource('audio/exito.mp3'));
  }
}
