import 'package:audioplayers/audioplayers.dart';

import 'profile_store.dart';

/// Professional sound effects for Twin Gates.
///
/// All sounds are small WAV files generated locally in
/// `assets/sounds/` (no download, no copyrighted audio):
/// tap, move, wall, star, gate, win, lose, invalid.
/// Every call respects the sound setting (Settings page / top bar)
/// and never throws: a missing file or a failed player just stays
/// silent instead of crashing the game.
class GameSounds {
  GameSounds._();
  static final GameSounds instance = GameSounds._();

  final AudioPlayer _player = AudioPlayer();

  bool get _enabled => PlayerProfile.instance.soundOn;

  Future<void> _play(String file) async {
    if (!_enabled) return;
    try {
      await _player.stop();
      await _player.play(AssetSource('sounds/$file'));
    } catch (_) {
      // Sound is decoration: never let it break the game.
    }
  }

  Future<void> tap() => _play('tap.wav');
  Future<void> move() => _play('move.wav');
  Future<void> wall() => _play('wall.wav');
  Future<void> star() => _play('star.wav');
  Future<void> gate() => _play('gate.wav');
  Future<void> win() => _play('win.wav');
  Future<void> lose() => _play('lose.wav');
  Future<void> invalid() => _play('invalid.wav');
}
