import '../lib/game_logic.dart';

void expectTrue(bool value, String label) {
  if (!value) throw StateError('FAILED: $label');
  print('OK: $label');
}

void main() {
  // Dark play-screen defaults: 10 walls each, 4 stars, 2 gates,
  // a pre-placed centre wall, and starting scores 120 / 90.
  final fresh = TwinGatesGame();
  expectTrue(fresh.tealWalls == 10, '10 walls for teal by default');
  expectTrue(fresh.goldWalls == 10, '10 walls for gold by default');
  expectTrue(fresh.stars.length == 4, 'four stars by default');
  expectTrue(
    fresh.stars.containsAll(
      const [Pos(1, 1), Pos(1, 5), Pos(5, 1), Pos(5, 5)],
    ),
    'stars on the inner corners',
  );
  expectTrue(fresh.gates.length == 2, 'two teleport gates by default');
  expectTrue(
    fresh.gates.containsAll(const [Pos(3, 0), Pos(3, 6)]),
    'gates beside the middle row',
  );
  expectTrue(
    fresh.walls.contains(TwinGatesGame.centreWall),
    'centre wall pre-placed',
  );
  expectTrue(
    fresh.blocked(const Pos(3, 2), const Pos(4, 2)),
    'centre wall blocks crossing it',
  );
  expectTrue(fresh.tealScore == 120, 'teal starts on 120 points');
  expectTrue(fresh.goldScore == 90, 'gold starts on 90 points');

  final game = TwinGatesGame();
  expectTrue(game.distanceToGoal(Player.teal) == 6, 'teal start distance');
  expectTrue(game.distanceToGoal(Player.gold) == 6, 'gold start distance');
  expectTrue(game.legalMoves().contains(const Pos(5, 3)), 'forward move');
  expectTrue(game.applyMove(const Pos(5, 3)), 'apply move');
  expectTrue(game.turn == Player.gold, 'turn switches');
  expectTrue(game.applyWall(const Wall(4, 2, true)), 'apply horizontal wall');
  expectTrue(game.goldWalls == 9, 'wall count decreases from 10');
  expectTrue(
    game.wallError(const Wall(4, 2, false)) != null,
    'crossing walls rejected',
  );

  final aiGame = TwinGatesGame(turn: Player.gold);
  final action = aiGame.chooseAiAction(difficulty: 2);
  expectTrue(action != null, 'AI chooses an action');
  expectTrue(aiGame.applyAction(action!), 'AI action is legal');

  final starGame = TwinGatesGame(teal: const Pos(5, 2), turn: Player.teal);
  expectTrue(starGame.applyMove(const Pos(5, 1)), 'move onto star');
  expectTrue(starGame.tealWalls == 11, 'star grants extra wall');
  expectTrue(starGame.tealScore == 130, 'star grants +10 points');

  // Teleport gate: landing on (3,0) jumps to (3,6), +5 points,
  // and both gates disappear (one-use pair).
  final gateGame = TwinGatesGame(teal: const Pos(3, 1), turn: Player.teal);
  expectTrue(gateGame.applyMove(const Pos(3, 0)), 'move onto gate');
  expectTrue(gateGame.teal == const Pos(3, 6), 'gate teleports pawn');
  expectTrue(gateGame.gates.isEmpty, 'gates consumed after teleport');
  expectTrue(gateGame.tealScore == 125, 'gate grants +5 points');

  // Passing the turn (90-second timer expiry) switches the turn
  // without moving any pawn.
  final passGame = TwinGatesGame();
  expectTrue(passGame.passTurn(), 'pass turn');
  expectTrue(passGame.turn == Player.gold, 'pass switches turn');
  expectTrue(passGame.teal == const Pos(6, 3), 'pass does not move pawn');

  print('All Twin Gates logic tests passed.');
}
