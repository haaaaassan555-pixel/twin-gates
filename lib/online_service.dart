import 'dart:async';

import 'game_logic.dart';

/// Phase 8 — online foundation (interface only, no network yet).
///
/// [OnlineService] is the contract every online backend must fulfil.
/// Today only [FakeOnlineService] (see fake_online_service.dart)
/// implements it, with a fully local simulated opponent, so the whole
/// matchmaking flow is testable now.
///
/// TODO (Phase 8b — real backend): add a Firebase implementation
/// (e.g. `FirebaseOnlineService` using Cloud Firestore for rooms +
/// matchmaking and Realtime Database / Firestore snapshots for live
/// actions) that implements this same interface. Nothing that uses
/// [OnlineService] — MatchmakingPage, GameScreen's future online mode
/// — needs to change when the swap happens; only the instance passed
/// in changes.

/// Where matchmaking currently stands. Emitted on [OnlineService.state].
enum MatchmakingState {
  /// No search or room active.
  idle,

  /// Looking for an opponent (quick match) or waiting for someone to
  /// join the room.
  searching,

  /// An opponent was found / joined; the match can start.
  found,

  /// The user cancelled the search before a match was found.
  cancelled,

  /// Something went wrong (bad room code, search failed, ...).
  error,
}

/// One online match: who the opponent is and which room it lives in.
class Match {
  /// Unique id of the match (local id for the fake service, Firestore
  /// document id for the real one).
  final String matchId;

  /// Display name of the opponent.
  final String opponentName;

  /// Character id of the opponent (one of [allCharacters] ids, e.g.
  /// 'wolf', 'cat', 'robot'). See characters.dart.
  final String opponentCharacter;

  /// True when this device created the room / match.
  final bool isHost;

  /// Room code for private rooms (null for quick match).
  final String? roomCode;

  /// Difficulty the simulated / matched opponent plays at
  /// (0 easy, 1 medium, 2 hard) — used by the fake service's AI.
  final int difficulty;

  const Match({
    required this.matchId,
    required this.opponentName,
    required this.opponentCharacter,
    required this.isHost,
    this.roomCode,
    this.difficulty = 1,
  });
}

/// Contract for online play. All methods are async; implementations
/// must never throw synchronously — failures surface as
/// [MatchmakingState.error] on [state] (or a Future error for
/// [joinRoom] with an invalid code).
abstract class OnlineService {
  /// Current matchmaking state; emits every transition.
  Stream<MatchmakingState> get state;

  /// Opponent actions, in the order they happen. The UI applies each
  /// one to its local [TwinGatesGame] with `applyAction`.
  Stream<GameAction> get onOpponentAction;

  /// Quick match: search for an opponent at [difficulty] (0 easy,
  /// 1 medium, 2 hard) and return the match when one is found.
  /// Emits [MatchmakingState.searching] then [MatchmakingState.found].
  Future<Match> findOpponent({
    required String playerName,
    required int difficulty,
  });

  /// Creates a private room and returns the match (with [Match.roomCode]).
  /// The caller shows the code; the match becomes `found` when an
  /// opponent joins (emitted on [state]).
  Future<Match> createRoom();

  /// Joins a private room by its [code]. Throws [ArgumentError] when
  /// the code is empty / malformed.
  Future<Match> joinRoom(String code);

  /// Sends the local player's [action] to the opponent.
  /// Throws [StateError] when there is no active match.
  Future<void> sendAction(GameAction action);

  /// Cancels an in-progress search. The state becomes
  /// [MatchmakingState.cancelled] and then [MatchmakingState.idle].
  Future<void> cancelSearch();

  /// Leaves the current match / room and releases all resources.
  /// After this the service is idle and can be used again.
  Future<void> disconnect();
}
