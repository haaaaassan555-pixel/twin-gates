import 'package:flutter_test/flutter_test.dart';
import 'package:twin_gates/game_logic.dart';

void main() {
  group('dark play-screen defaults (v1.1)', () {
    final fresh = TwinGatesGame();

    test('10 walls per player by default', () {
      expect(fresh.tealWalls, 10);
      expect(fresh.goldWalls, 10);
    });

    test('four stars on the inner corners', () {
      expect(fresh.stars.length, 4);
      expect(
        fresh.stars,
        containsAll(const [Pos(1, 1), Pos(1, 5), Pos(5, 1), Pos(5, 5)]),
      );
    });

    test('two teleport gates beside the middle row', () {
      expect(fresh.gates.length, 2);
      expect(fresh.gates, containsAll(const [Pos(3, 0), Pos(3, 6)]));
    });

    test('centre wall is pre-placed and blocks crossing it', () {
      expect(fresh.walls, contains(TwinGatesGame.centreWall));
      expect(fresh.blocked(const Pos(3, 2), const Pos(4, 2)), isTrue);
    });

    test('starting scores are 120 / 90', () {
      expect(fresh.tealScore, 120);
      expect(fresh.goldScore, 90);
    });
  });

  group('movement and walls', () {
    test('shortest path is 7, not 6: the centre wall forces a detour', () {
      // The pre-placed centre wall blocks the straight column-3 crossing
      // between rows 3 and 4, so the shortest path detours one square
      // sideways (e.g. through column 4). Verified by BFS.
      final game = TwinGatesGame();
      expect(game.distanceToGoal(Player.teal), 7);
      expect(game.distanceToGoal(Player.gold), 7);
    });

    test('move forward and turn switches', () {
      final game = TwinGatesGame();
      expect(game.legalMoves(), contains(const Pos(5, 3)));
      expect(game.applyMove(const Pos(5, 3)), isTrue);
      expect(game.turn, Player.gold);
    });

    test('placing a wall decreases the wall count and crossing walls are rejected', () {
      final game = TwinGatesGame();
      game.applyMove(const Pos(5, 3));
      expect(game.applyWall(const Wall(4, 2, true)), isTrue);
      expect(game.goldWalls, 9);
      expect(game.wallError(const Wall(4, 2, false)), isNotNull);
    });
  });

  group('AI', () {
    test('AI chooses a legal action', () {
      final aiGame = TwinGatesGame(turn: Player.gold);
      final action = aiGame.chooseAiAction(difficulty: 2);
      expect(action, isNotNull);
      expect(aiGame.applyAction(action!), isTrue);
    });
  });

  group('stars, gates and passing', () {
    test('star grants an extra wall and +10 points', () {
      final starGame = TwinGatesGame(teal: const Pos(5, 2), turn: Player.teal);
      expect(starGame.applyMove(const Pos(5, 1)), isTrue);
      expect(starGame.tealWalls, 11);
      expect(starGame.tealScore, 130);
    });

    test('gate teleports the pawn, is consumed, and grants +5 points', () {
      final gateGame = TwinGatesGame(teal: const Pos(3, 1), turn: Player.teal);
      expect(gateGame.applyMove(const Pos(3, 0)), isTrue);
      expect(gateGame.teal, const Pos(3, 6));
      expect(gateGame.gates, isEmpty);
      expect(gateGame.tealScore, 125);
    });

    test('passing the turn (90-second timer expiry) switches the turn without moving', () {
      final passGame = TwinGatesGame();
      expect(passGame.passTurn(), isTrue);
      expect(passGame.turn, Player.gold);
      expect(passGame.teal, const Pos(6, 3));
    });
  });
}
