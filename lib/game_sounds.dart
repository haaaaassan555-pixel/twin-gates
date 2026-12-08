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
///
/// Background music (Phase 15): an original 19.2 s loop generated
/// with Python (`assets/music/background_loop.wav`, Am-F-C-G,
/// pad + bass + melody, no copyrighted audio).
///
/// UI WIRING (for the agent that owns main.dart / home.dart — do NOT
/// wire it here):
///   - Call `GameSounds.instance.startMusic()` once in the home
///     screen's initState (music keeps playing across screens).
///   - Call `GameSounds.instance.stopMusic()` when the app is closed
///     or the user turns sound off for good.
///   - When the sound toggle changes, call
///     `GameSounds.instance.setMusicEnabled(PlayerProfile.instance.soundOn)`
///     so music follows the same setting as the sound effects.
class GameSounds {
  GameSounds._();
  static final GameSounds instance = GameSounds._();

  final AudioPlayer _player = AudioPlayer();

  /// Dedicated player for the looping background music, kept separate
  /// from [_player] so sound effects never cut the music off.
  final AudioPlayer _musicPlayer = AudioPlayer();
  bool _musicPlaying = false;

  /// Music volume (0.0-1.0): quiet enough to sit under sound effects.
  static const double musicVolume = 0.35;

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

  /// Starts the background music loop. Safe to call repeatedly: if
  /// music is already playing it does nothing. Does nothing when
  /// sound is off ([PlayerProfile.soundOn]).
  Future<void> startMusic() async {
    if (_musicPlaying || !_enabled) return;
    try {
      await _musicPlayer.setReleaseMode(ReleaseMode.loop);
      await _musicPlayer.setVolume(musicVolume);
      await _musicPlayer.play(AssetSource('music/background_loop.wav'));
      _musicPlaying = true;
    } catch (_) {
      // Music is decoration: never let it break the game.
      _musicPlaying = false;
    }
  }

  /// Stops the background music loop. Safe to call when not playing.
  Future<void> stopMusic() async {
    if (!_musicPlaying) return;
    try {
      await _musicPlayer.stop();
    } catch (_) {
      // Already stopped / player gone: nothing to do.
    }
    _musicPlaying = false;
  }

  /// Follows the sound setting: `true` starts the music (if not
  /// already playing), `false` stops it. Call this from the sound
  /// toggle so music and sound effects stay in sync.
  Future<void> setMusicEnabled(bool enabled) async {
    if (enabled) {
      await startMusic();
    } else {
      await stopMusic();
    }
  }
}
