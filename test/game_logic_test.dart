import 'dart:math';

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

  group('shortest path (BFS) and AI strategy', () {
    test('shortest path from the start is 7 steps and every step is valid', () {
      final game = TwinGatesGame();
      for (final player in [Player.teal, Player.gold]) {
        final path = game.shortestPath(player);
        expect(path, isNotNull);
        expect(path!.length - 1, 7);
        expect(path.first, game.posOf(player));
        expect(path.last.r, player.goalRow);
        for (var i = 0; i < path.length - 1; i++) {
          final a = path[i];
          final b = path[i + 1];
          expect(
            (a.r - b.r).abs() + (a.c - b.c).abs(),
            1,
            reason: 'path steps must be orthogonal neighbours',
          );
          expect(game.blocked(a, b), isFalse);
        }
        expect(game.distanceToGoal(player), path.length - 1);
      }
    });

    test('no legal wall ever fully blocks a player', () {
      final game = TwinGatesGame();
      for (final action in game.allLegalActions()) {
        if (action.wall == null) continue;
        final trial = game.clone()..walls.add(action.wall!);
        expect(trial.distanceToGoal(Player.teal), isNotNull);
        expect(trial.distanceToGoal(Player.gold), isNotNull);
      }
    });

    test('medium AI takes the immediate winning move', () {
      final game = TwinGatesGame(
        teal: const Pos(1, 3),
        gold: const Pos(4, 3),
        turn: Player.teal,
      );
      final action = game.chooseAiAction(difficulty: 1, random: Random(42));
      expect(action?.moveTo, const Pos(0, 3));
    });

    test('hard AI takes the immediate winning move', () {
      final game = TwinGatesGame(
        teal: const Pos(1, 3),
        gold: const Pos(4, 3),
        turn: Player.teal,
      );
      final action = game.chooseAiAction(difficulty: 2, random: Random(42));
      expect(action?.moveTo, const Pos(0, 3));
    });

    test('medium AI blocks the opponent with a wall instead of losing next turn', () {
      final game = TwinGatesGame(
        teal: const Pos(1, 3),
        gold: const Pos(4, 3),
        turn: Player.gold,
      );
      final action = game.chooseAiAction(difficulty: 1, random: Random(1));
      expect(action, isNotNull);
      expect(action!.wall, isNotNull, reason: 'medium AI should block, not move');
      final trial = game.clone();
      expect(trial.applyAction(action), isTrue);
      expect(trial.distanceToGoal(Player.teal), 2);
    });

    test('hard AI blocks the opponent with a wall instead of losing next turn', () {
      // Teal is one step from winning; gold must block the (0,3)
      // crossing with a wall or it loses on the next move. Moving
      // forward would let teal win immediately.
      final game = TwinGatesGame(
        teal: const Pos(1, 3),
        gold: const Pos(4, 3),
        turn: Player.gold,
      );
      final action = game.chooseAiAction(difficulty: 2, random: Random(1));
      expect(action, isNotNull);
      expect(action!.wall, isNotNull, reason: 'hard AI should block, not move');
      final trial = game.clone();
      expect(trial.applyAction(action), isTrue);
      expect(trial.distanceToGoal(Player.teal), 2);
    });

    test('AI returns a legal action at every difficulty', () {
      for (final difficulty in [0, 1, 2]) {
        final game = TwinGatesGame(turn: Player.gold);
        final action =
            game.chooseAiAction(difficulty: difficulty, random: Random(7));
        expect(action, isNotNull);
        final trial = game.clone();
        expect(trial.applyAction(action!), isTrue);
      }
    });

    test('easy AI with the same seed always picks the same action', () {
      final first = TwinGatesGame(turn: Player.gold)
          .chooseAiAction(difficulty: 0, random: Random(123));
      final second = TwinGatesGame(turn: Player.gold)
          .chooseAiAction(difficulty: 0, random: Random(123));
      expect(first?.moveTo, second?.moveTo);
      expect(first?.wall, second?.wall);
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
