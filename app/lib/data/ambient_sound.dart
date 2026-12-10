import 'package:audioplayers/audioplayers.dart';

/// Looping background noise for the focus timer. All sounds are generated
/// noise bundled with the app, so they work offline.
enum AmbientSound {
  off('Off', null),
  rain('Rain', 'sounds/rain.wav'),
  fan('Fan', 'sounds/fan.wav'),
  brown('Deep noise', 'sounds/brown.wav');

  const AmbientSound(this.label, this.asset);
  final String label;
  final String? asset;
}

class AmbientPlayer {
  AmbientPlayer([AudioPlayer? player]) : _player = player ?? AudioPlayer();
  final AudioPlayer _player;
  AmbientSound _current = AmbientSound.off;

  AmbientSound get current => _current;

  Future<void> select(AmbientSound s) async {
    _current = s;
    await stop();
  }

  /// Starts the selected sound (no-op for [AmbientSound.off]). Never throws:
  /// audio is a nicety and must not break the timer.
  Future<void> play() async {
    final asset = _current.asset;
    if (asset == null) return;
    try {
      await _player.setReleaseMode(ReleaseMode.loop);
      await _player.setVolume(0.6);
      await _player.play(AssetSource(asset));
    } catch (_) {}
  }

  Future<void> stop() async {
    try {
      await _player.stop();
    } catch (_) {}
  }

  Future<void> dispose() async {
    try {
      await _player.dispose();
    } catch (_) {}
  }
}
