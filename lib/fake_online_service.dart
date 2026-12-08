import 'dart:async';
import 'dart:math';

import 'game_logic.dart';
import 'online_service.dart';

/// Phase 8 — local stand-in for the real online backend.
///
/// [FakeOnlineService] implements [OnlineService] with NO network at
/// all: quick match "finds" a simulated opponent after a short delay,
/// rooms are local objects with a generated code, and the opponent's
/// replies are produced by the game's own AI
/// ([TwinGatesGame.chooseAiAction]) on a cloned game, so every action
/// it emits is a legal action in the real game.
///
/// How the local match works: the service keeps one [TwinGatesGame]
/// per match. The local player is teal, the simulated opponent is
/// gold. [sendAction] applies the player's action to that game, then
/// after a short delay picks the opponent's reply on a clone
/// (turn == gold at that point), applies it to the real game and
/// emits it on [onOpponentAction]. The UI applies the same action to
/// its own copy of the game, so both sides stay in sync — exactly the
/// flow the real backend will use, minus the network.
///
/// TODO (Phase 8b — real backend): replace the instance passed to
/// MatchmakingPage with a Firebase implementation of [OnlineService]
/// (Firestore rooms + matchmaking, live action stream). This file
/// stays as the offline / demo mode and for tests.
class FakeOnlineService implements OnlineService {
  /// Simulated opponent names (Arabic, first names only).
  static const List<String> opponentNames = [
    'يوسف',
    'سارة',
    'عمر',
    'ليلى',
    'أمين',
    'خديجة',
    'حمزة',
    'نور',
    'مريم',
    'إلياس',
    'سلمى',
    'طارق',
  ];

  /// Character ids the simulated opponent can play as.
  static const List<String> opponentCharacters = [
    'wolf',
    'cat',
    'owl',
    'panda',
    'robot',
    'fox',
  ];

  final Random _rng;

  /// Delay range for "searching" before an opponent is found.
  final Duration searchDelayMin;
  final Duration searchDelayMax;

  /// Delay before the simulated opponent replies to a sent action.
  final Duration opponentDelayMin;
  final Duration opponentDelayMax;

  FakeOnlineService({
    Random? random,
    this.searchDelayMin = const Duration(milliseconds: 1500),
    this.searchDelayMax = const Duration(milliseconds: 3000),
    this.opponentDelayMin = const Duration(milliseconds: 600),
    this.opponentDelayMax = const Duration(milliseconds: 1200),
  }) : _rng = random ?? Random();

  final _stateController = StreamController<MatchmakingState>.broadcast();
  final _opponentController = StreamController<GameAction>.broadcast();

  MatchmakingState _state = MatchmakingState.idle;
  Match? _match;

  /// The local game mirroring this match (teal = local player,
  /// gold = simulated opponent). Null when there is no active match.
  /// Exposed for tests so they can check the emitted actions are legal.
  TwinGatesGame? get localGame => _localGame;
  TwinGatesGame? _localGame;

  /// The active match, if any.
  Match? get currentMatch => _match;

  MatchmakingState get currentState => _state;

  @override
  Stream<MatchmakingState> get state => _stateController.stream;

  @override
  Stream<GameAction> get onOpponentAction => _opponentController.stream;

  void _emit(MatchmakingState next) {
    _state = next;
    if (!_stateController.isClosed) _stateController.add(next);
  }

  Duration _randomDelay(Duration min, Duration max) {
    final span = max.inMilliseconds - min.inMilliseconds;
    return Duration(milliseconds: min.inMilliseconds + _rng.nextInt(span + 1));
  }

  Match _randomMatch({required bool isHost, String? roomCode, int difficulty = 1}) {
    final name = opponentNames[_rng.nextInt(opponentNames.length)];
    final character =
        opponentCharacters[_rng.nextInt(opponentCharacters.length)];
    return Match(
      matchId: 'fake-${DateTime.now().millisecondsSinceEpoch}',
      opponentName: name,
      opponentCharacter: character,
      isHost: isHost,
      roomCode: roomCode,
      difficulty: difficulty,
    );
  }

  String _randomRoomCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    return List.generate(6, (_) => chars[_rng.nextInt(chars.length)]).join();
  }

  @override
  Future<Match> findOpponent({
    required String playerName,
    required int difficulty,
  }) async {
    _localGame = TwinGatesGame();
    _emit(MatchmakingState.searching);
    await Future.delayed(_randomDelay(searchDelayMin, searchDelayMax));
    // The user may have cancelled while "searching".
    if (_state == MatchmakingState.cancelled ||
        _state == MatchmakingState.idle) {
      throw StateError('البحث عن خصم أُلغي.');
    }
    _match = _randomMatch(isHost: false, difficulty: difficulty);
    _emit(MatchmakingState.found);
    return _match!;
  }

  @override
  Future<Match> createRoom() async {
    _localGame = TwinGatesGame();
    final code = _randomRoomCode();
    _match = _randomMatch(isHost: true, roomCode: code);
    // The host waits in the room: the simulated opponent "joins"
    // after a short delay, which flips the state to found.
    _emit(MatchmakingState.searching);
    unawaited(
      Future.delayed(_randomDelay(searchDelayMin, searchDelayMax)).then((_) {
        if (_state == MatchmakingState.searching && _match != null) {
          _emit(MatchmakingState.found);
        }
      }),
    );
    return _match!;
  }

  @override
  Future<Match> joinRoom(String code) async {
    final trimmed = code.trim().toUpperCase();
    if (trimmed.isEmpty) {
      _emit(MatchmakingState.error);
      throw ArgumentError('أدخل رمز الغرفة.');
    }
    if (trimmed.length < 4) {
      _emit(MatchmakingState.error);
      throw ArgumentError('رمز الغرفة غير صحيح.');
    }
    _localGame = TwinGatesGame();
    _emit(MatchmakingState.searching);
    await Future.delayed(_randomDelay(searchDelayMin, searchDelayMax));
    if (_state == MatchmakingState.cancelled ||
        _state == MatchmakingState.idle) {
      throw StateError('الانضمام أُلغي.');
    }
    _match = _randomMatch(isHost: false, roomCode: trimmed);
    _emit(MatchmakingState.found);
    return _match!;
  }

  @override
  Future<void> sendAction(GameAction action) async {
    final game = _localGame;
    final match = _match;
    if (game == null || match == null) {
      throw StateError('لا توجد مباراة نشطة لإرسال الحركة إليها.');
    }
    if (game.winner != null) return;
    // Apply the player's action to the local mirror game.
    if (!game.applyAction(action)) return;
    if (game.winner != null) return;
    // The opponent replies after a short "thinking" delay. The reply
    // is chosen on a clone so choosing never mutates the mirror game;
    // only the chosen action is applied to it.
    await Future.delayed(
      _randomDelay(opponentDelayMin, opponentDelayMax),
    );
    if (_localGame != game || game.winner != null) return;
    final reply = game.clone().chooseAiAction(difficulty: match.difficulty);
    if (reply == null) return;
    game.applyAction(reply);
    if (!_opponentController.isClosed) _opponentController.add(reply);
  }

  @override
  Future<void> cancelSearch() async {
    if (_state == MatchmakingState.searching) {
      _emit(MatchmakingState.cancelled);
    }
    _match = null;
    _localGame = null;
    _emit(MatchmakingState.idle);
  }

  @override
  Future<void> disconnect() async {
    _match = null;
    _localGame = null;
    _emit(MatchmakingState.idle);
    await _stateController.close();
    await _opponentController.close();
  }
}
