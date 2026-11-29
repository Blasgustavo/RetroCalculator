// Reproductor de sonidos del catálogo (V10 T58-T59).
//
// Aislado en lib/platform/audio/. Un fallo de audio nunca retrasa ni altera
// el cálculo.

import 'package:audioplayers/audioplayers.dart';

class SoundPlayer {
  SoundPlayer({AudioPlayer? player}) : _player = player ?? AudioPlayer();

  final AudioPlayer _player;
  bool enabled = true;

  Future<void> play(String asset) async {
    if (!enabled) return;
    try {
      await _player.play(AssetSource(asset));
    } catch (_) {
      // Fallo de audio ignorado: la calculadora sigue funcionando.
    }
  }

  Future<void> keyTap() => play('sounds/key_tap.wav');
  Future<void> equals() => play('sounds/equals.wav');
  Future<void> error() => play('sounds/error.wav');
  Future<void> skinChange() => play('sounds/skin_change.wav');

  Future<void> dispose() async {
    await _player.dispose();
  }
}
