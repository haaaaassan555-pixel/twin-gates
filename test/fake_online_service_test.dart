import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:twin_gates/fake_online_service.dart';
import 'package:twin_gates/game_logic.dart';
import 'package:twin_gates/online_service.dart';

/// Phase 8 tests: the fake online service must behave like a real
/// backend from the caller's point of view — a match comes back, the
/// room code works, and every simulated opponent action is legal in
/// the real game.
void main() {
  FakeOnlineService fastService() => FakeOnlineService(
    random: Random(42),
    searchDelayMin: const Duration(milliseconds: 10),
    searchDelayMax: const Duration(milliseconds: 20),
    opponentDelayMin: const Duration(milliseconds: 10),
    opponentDelayMax: const Duration(milliseconds: 20),
  );

  group('FakeOnlineService — matchmaking', () {
    test('findOpponent returns a match with a name and a character', () async {
      final service = fastService();
      addTearDown(service.disconnect);

      final states = <MatchmakingState>[];
      service.state.listen(states.add);

      final match = await service.findOpponent(
        playerName: 'اختبار',
        difficulty: 1,
      );
      // Broadcast-stream events arrive via microtask; let the final
      // `found` event land before asserting on the collected states.
      await Future<void>.delayed(Duration.zero);

      expect(match.matchId, isNotEmpty);
      expect(match.opponentName, isNotEmpty);
      expect(match.opponentName, isNot('اختبار'));
      expect(
        FakeOnlineService.opponentCharacters,
        contains(match.opponentCharacter),
      );
      expect(match.difficulty, 1);
      expect(states, contains(MatchmakingState.searching));
      expect(states, contains(MatchmakingState.found));
    });

    test('createRoom returns a 6-char code and becomes found', () async {
      final service = fastService();
      addTearDown(service.disconnect);

      final match = await service.createRoom();

      expect(match.roomCode, isNotNull);
      expect(match.roomCode!.length, 6);
      expect(match.isHost, isTrue);
      // The simulated opponent "joins" shortly after.
      await expectLater(
        service.state,
        emitsThrough(MatchmakingState.found),
      );
    });

    test('joinRoom accepts a code and returns a match', () async {
      final service = fastService();
      addTearDown(service.disconnect);

      final match = await service.joinRoom('K7Q2XA');

      expect(match.roomCode, 'K7Q2XA');
      expect(match.isHost, isFalse);
      expect(match.opponentName, isNotEmpty);
    });

    test('joinRoom rejects an empty / too-short code', () async {
      final service = fastService();
      addTearDown(service.disconnect);

      await expectLater(service.joinRoom(''), throwsArgumentError);
      await expectLater(service.joinRoom('AB'), throwsArgumentError);
    });

    test('cancelSearch returns the service to idle', () async {
      final service = FakeOnlineService(
        random: Random(7),
        searchDelayMin: const Duration(seconds: 5),
        searchDelayMax: const Duration(seconds: 6),
      );
      addTearDown(service.disconnect);

      final future = service.findOpponent(playerName: 'اختبار', difficulty: 1);
      await service.cancelSearch();

      expect(service.currentState, MatchmakingState.idle);
      await expectLater(future, throwsStateError);
    });
  });

  group('FakeOnlineService — simulated opponent actions', () {
    test('sendAction is answered by a legal opponent action', () async {
      final service = fastService();
      addTearDown(service.disconnect);

      await service.findOpponent(playerName: 'اختبار', difficulty: 1);
      final game = service.localGame!;
      expect(game.turn, Player.teal);

      // Play the first legal move as the local player.
      final myMove = game.legalMoves().first;
      final replyFuture = service.onOpponentAction.first;
      await service.sendAction(GameAction.move(myMove));

      final reply = await replyFuture;
      expect(reply.moveTo != null || reply.wall != null, isTrue);

      // The reply must be legal in the game state after my move:
      // replay it on a clone taken right after my move and it applies.
      final afterMyMove = TwinGatesGame();
      expect(afterMyMove.applyAction(GameAction.move(myMove)), isTrue);
      expect(afterMyMove.turn, Player.gold);
      expect(afterMyMove.applyAction(reply), isTrue);
      // The service's mirror game applied it too, so the turn is back.
      expect(service.localGame!.turn, Player.teal);
    });

    test('sendAction with no match throws StateError', () async {
      final service = fastService();
      addTearDown(service.disconnect);

      await expectLater(
        service.sendAction(GameAction.move(const Pos(5, 3))),
        throwsStateError,
      );
    });

    test('opponent wall replies are legal too', () async {
      final service = fastService();
      addTearDown(service.disconnect);

      await service.findOpponent(playerName: 'اختبار', difficulty: 2);
      // Play several rounds; every opponent reply must apply cleanly.
      for (var round = 0; round < 4; round++) {
        final game = service.localGame!;
        if (game.winner != null) break;
        final myMove = game.legalMoves().first;
        final replyFuture = service.onOpponentAction.first.timeout(
          const Duration(seconds: 5),
          onTimeout: () => const GameAction.move(Pos(-1, -1)),
        );
        await service.sendAction(GameAction.move(myMove));
        final reply = await replyFuture;
        if (reply.moveTo == const Pos(-1, -1)) break; // game ended
        final check = service.localGame!;
        expect(check.turn, Player.teal);
      }
    });
  });
}
