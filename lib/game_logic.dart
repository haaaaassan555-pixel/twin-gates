import 'dart:math';

enum Player { teal, gold }

extension PlayerX on Player {
  Player get opponent => this == Player.teal ? Player.gold : Player.teal;
  int get goalRow => this == Player.teal ? 0 : 6;

  /// Display name on the dark play screen: the fox (bottom) is "you",
  /// the wolf (top) is the computer / second player.
  String get arabicName => this == Player.teal ? 'أنت' : 'الذئب';
  String get emoji => this == Player.teal ? '🦊' : '🐺';
}

class Pos {
  final int r;
  final int c;
  const Pos(this.r, this.c);

  @override
  bool operator ==(Object other) =>
      other is Pos && other.r == r && other.c == c;

  @override
  int get hashCode => Object.hash(r, c);

  @override
  String toString() => '$r,$c';
}

class Wall {
  final int r;
  final int c;
  final bool horizontal;
  const Wall(this.r, this.c, this.horizontal);

  String get key => '$r,$c,${horizontal ? 'h' : 'v'}';

  @override
  bool operator ==(Object other) =>
      other is Wall &&
      other.r == r &&
      other.c == c &&
      other.horizontal == horizontal;

  @override
  int get hashCode => Object.hash(r, c, horizontal);
}

class GameAction {
  final Pos? moveTo;
  final Wall? wall;
  const GameAction.move(this.moveTo) : wall = null;
  const GameAction.placeWall(this.wall) : moveTo = null;
}

class TwinGatesGame {
  static const int size = 7;

  /// Starting walls per player on the dark play screen (10 each,
  /// shown as 10 wooden fence icons on each player card).
  static const int startWalls = 10;

  /// Starting points on the dark play screen: أنت 120 / الذئب 90.
  static const int startScoreTeal = 120;
  static const int startScoreGold = 90;

  /// Four gold stars on the inner corners of the board.
  ///
  /// `final`, not `const`: [Pos] defines a custom `==`, so Dart does not
  /// allow it in a constant set literal ("primitive equality" rule).
  /// The set is only ever read through copies ([Set.of]), so `final`
  /// behaves exactly the same here.
  static final Set<Pos> startStars = {
    const Pos(1, 1),
    const Pos(1, 5),
    const Pos(5, 1),
    const Pos(5, 5),
  };

  /// The two teleport gates beside the middle row (one-use pair).
  /// Same note as [startStars]: `final`, not `const`.
  static final Set<Pos> startGates = {const Pos(3, 0), const Pos(3, 6)};

  /// Wooden barrier pre-placed in the centre of the board on the
  /// dark play screen. It belongs to nobody and costs no walls.
  static const Wall centreWall = Wall(3, 2, true);

  Pos teal;
  Pos gold;
  Player turn;
  Set<Wall> walls;
  int tealWalls;
  int goldWalls;
  Set<Pos> stars;
  Set<Pos> gates;
  int tealScore;
  int goldScore;
  Player? winner;
  String message;

  TwinGatesGame({
    this.teal = const Pos(6, 3),
    this.gold = const Pos(0, 3),
    this.turn = Player.teal,
    Set<Wall>? walls,
    this.tealWalls = startWalls,
    this.goldWalls = startWalls,
    Set<Pos>? stars,
    Set<Pos>? gates,
    this.tealScore = startScoreTeal,
    this.goldScore = startScoreGold,
    this.winner,
    this.message = '',
  }) : walls = walls ?? <Wall>{centreWall},
       stars = stars ?? Set<Pos>.of(startStars),
       gates = gates ?? Set<Pos>.of(startGates);

  TwinGatesGame clone() => TwinGatesGame(
    teal: teal,
    gold: gold,
    turn: turn,
    walls: Set<Wall>.of(walls),
    tealWalls: tealWalls,
    goldWalls: goldWalls,
    stars: Set<Pos>.of(stars),
    gates: Set<Pos>.of(gates),
    tealScore: tealScore,
    goldScore: goldScore,
    winner: winner,
    message: message,
  );

  Pos posOf(Player player) => player == Player.teal ? teal : gold;
  int wallsOf(Player player) => player == Player.teal ? tealWalls : goldWalls;
  int scoreOf(Player player) =>
      player == Player.teal ? tealScore : goldScore;

  bool _hasWall(int r, int c, bool horizontal) =>
      walls.contains(Wall(r, c, horizontal));

  bool blocked(Pos from, Pos to) {
    final r = from.r;
    final c = from.c;
    if (to.r == r + 1) return _hasWall(r, c, true) || _hasWall(r, c - 1, true);
    if (to.r == r - 1) {
      return _hasWall(r - 1, c, true) || _hasWall(r - 1, c - 1, true);
    }
    if (to.c == c + 1) {
      return _hasWall(r, c, false) || _hasWall(r - 1, c, false);
    }
    if (to.c == c - 1) {
      return _hasWall(r, c - 1, false) || _hasWall(r - 1, c - 1, false);
    }
    return true;
  }

  List<Pos> legalMoves([Player? player]) {
    final current = player ?? turn;
    final me = posOf(current);
    final opp = posOf(current.opponent);
    final moves = <Pos>[];
    const dirs = [
      [1, 0],
      [-1, 0],
      [0, 1],
      [0, -1],
    ];
    for (final d in dirs) {
      final next = Pos(me.r + d[0], me.c + d[1]);
      if (!_inside(next) || blocked(me, next)) continue;
      if (next != opp) {
        moves.add(next);
        continue;
      }
      final beyond = Pos(next.r + d[0], next.c + d[1]);
      if (_inside(beyond) && !blocked(next, beyond)) {
        moves.add(beyond);
      } else {
        final perps = d[0] != 0
            ? const [
                [0, 1],
                [0, -1],
              ]
            : const [
                [1, 0],
                [-1, 0],
              ];
        for (final p in perps) {
          final side = Pos(next.r + p[0], next.c + p[1]);
          if (_inside(side) && !blocked(next, side)) moves.add(side);
        }
      }
    }
    return moves;
  }

  bool _inside(Pos p) => p.r >= 0 && p.r < size && p.c >= 0 && p.c < size;

  /// Shortest path length to the goal row, ignoring the opponent's pawn.
  /// Returns null when no path exists.
  int? distanceToGoal(Player player) {
    final start = posOf(player);
    final goal = player.goalRow;
    final seen = <Pos>{start};
    var frontier = <Pos>[start];
    var distance = 0;
    while (frontier.isNotEmpty) {
      if (frontier.any((p) => p.r == goal)) return distance;
      final nextFrontier = <Pos>[];
      for (final p in frontier) {
        for (final d in const [
          [1, 0],
          [-1, 0],
          [0, 1],
          [0, -1],
        ]) {
          final n = Pos(p.r + d[0], p.c + d[1]);
          if (!_inside(n) || seen.contains(n) || blocked(p, n)) continue;
          seen.add(n);
          nextFrontier.add(n);
        }
      }
      frontier = nextFrontier;
      distance++;
    }
    return null;
  }

  String? wallError(Wall wall, [Player? player]) {
    final current = player ?? turn;
    if (wallsOf(current) <= 0) return 'انتهت حواجز هذا اللاعب، حرّك الشخصية.';
    if (wall.r < 0 || wall.r > 5 || wall.c < 0 || wall.c > 5) {
      return 'اختر مربعاً ليس في الصف أو العمود الأخير لبدء الحاجز.';
    }
    if (walls.contains(Wall(wall.r, wall.c, !wall.horizontal))) {
      return 'لا يمكن تقاطع حاجزين.';
    }
    if (wall.horizontal) {
      if (_hasWall(wall.r, wall.c - 1, true) ||
          _hasWall(wall.r, wall.c, true) ||
          _hasWall(wall.r, wall.c + 1, true)) {
        return 'يوجد حاجز أفقي متداخل هنا.';
      }
    } else {
      if (_hasWall(wall.r - 1, wall.c, false) ||
          _hasWall(wall.r, wall.c, false) ||
          _hasWall(wall.r + 1, wall.c, false)) {
        return 'يوجد حاجز عمودي متداخل هنا.';
      }
    }
    final trial = clone()..walls.add(wall);
    if (trial.distanceToGoal(Player.teal) == null ||
        trial.distanceToGoal(Player.gold) == null) {
      return 'هذا الحاجز يغلق الطريق كاملاً، وهو ممنوع.';
    }
    return null;
  }

  bool applyMove(Pos target) {
    if (winner != null) return false;
    if (!legalMoves().contains(target)) {
      message = 'اختر مربعاً مضيئاً بجانب الشخصية.';
      return false;
    }
    final current = turn;
    if (current == Player.teal) {
      teal = target;
    } else {
      gold = target;
    }
    message = '';
    // Star: +10 points and an extra wall.
    if (stars.remove(target)) {
      if (current == Player.teal) {
        tealWalls++;
        tealScore += 10;
      } else {
        goldWalls++;
        goldScore += 10;
      }
      message = 'نجمة! +10 نقاط وحاجز إضافي.';
    }
    // Teleport gates: a one-use pair. Landing on a gate jumps to the
    // other gate (+5 points) and both gates disappear. If the other
    // gate is occupied by the opponent, the pawn stays put and the
    // gates stay active.
    if (gates.contains(target) && gates.length >= 2) {
      final other = gates.firstWhere((g) => g != target);
      if (posOf(current.opponent) != other) {
        if (current == Player.teal) {
          teal = other;
          tealScore += 5;
        } else {
          gold = other;
          goldScore += 5;
        }
        gates.clear();
        message = 'بوابة نقل! +5 نقاط.';
      }
    }
    final landed = current == Player.teal ? teal : gold;
    if (landed.r == current.goalRow) {
      winner = current;
      message = current == Player.teal
          ? 'مبروك! فزت ووصلت إلى البوابة.'
          : 'فاز الذئب! وصل إلى البوابة.';
    } else {
      turn = current.opponent;
    }
    return true;
  }

  bool applyWall(Wall wall) {
    if (winner != null) return false;
    final error = wallError(wall);
    if (error != null) {
      message = error;
      return false;
    }
    walls.add(wall);
    if (turn == Player.teal) {
      tealWalls--;
    } else {
      goldWalls--;
    }
    message = '';
    turn = turn.opponent;
    return true;
  }

  /// Passes the turn without moving. Used when the 90-second turn
  /// timer runs out. Returns false if the game is already over.
  bool passTurn() {
    if (winner != null) return false;
    turn = turn.opponent;
    message = 'انتهى الوقت — انتقل الدور إلى ${turn.arabicName}.';
    return true;
  }

  bool applyAction(GameAction action) {
    if (action.moveTo != null) return applyMove(action.moveTo!);
    if (action.wall != null) return applyWall(action.wall!);
    return false;
  }

  List<GameAction> allLegalActions() {
    final actions = <GameAction>[
      for (final move in legalMoves()) GameAction.move(move),
    ];
    if (wallsOf(turn) > 0) {
      for (var r = 0; r < size - 1; r++) {
        for (var c = 0; c < size - 1; c++) {
          for (final horizontal in [true, false]) {
            final wall = Wall(r, c, horizontal);
            if (wallError(wall) == null) {
              actions.add(GameAction.placeWall(wall));
            }
          }
        }
      }
    }
    return actions;
  }

  double _scoreFor(Player player) {
    if (winner == player) return 10000;
    if (winner == player.opponent) return -10000;
    final myDistance = distanceToGoal(player) ?? 99;
    final oppDistance = distanceToGoal(player.opponent) ?? 99;
    var score = (oppDistance - myDistance) * 10.0;
    score += (wallsOf(player) - wallsOf(player.opponent)) * 0.6;
    // Prefer advancing toward the goal and collecting stars.
    final me = posOf(player);
    score += player == Player.teal ? (6 - me.r) * 0.4 : me.r * 0.4;
    for (final star in stars) {
      final d = (star.r - me.r).abs() + (star.c - me.c).abs();
      if (d <= 2) score += (3 - d) * 0.8;
    }
    // Teleport gates are worth a small detour too.
    for (final gate in gates) {
      final d = (gate.r - me.r).abs() + (gate.c - me.c).abs();
      if (d <= 2) score += (3 - d) * 0.5;
    }
    return score;
  }

  /// difficulty: 0 easy, 1 medium, 2 hard.
  GameAction? chooseAiAction({int difficulty = 1, Random? random}) {
    final rng = random ?? Random();
    final actions = allLegalActions();
    if (actions.isEmpty) return null;
    final me = turn;

    // Always take an immediate winning move.
    for (final action in actions) {
      if (action.moveTo != null && action.moveTo!.r == me.goalRow) {
        return action;
      }
    }

    if (difficulty == 0 && rng.nextDouble() < 0.55) {
      final moves = actions.where((a) => a.moveTo != null).toList();
      if (moves.isNotEmpty) return moves[rng.nextInt(moves.length)];
    }

    final scored = <(GameAction, double)>[];
    for (final action in actions) {
      final trial = clone();
      if (!trial.applyAction(action)) continue;
      var score = trial._scoreFor(me);
      if (action.wall != null) score -= 1.2; // Walls are a limited resource.
      if (difficulty == 2 && trial.winner == null) {
        // Look at the opponent's best reply.
        var bestReply = -double.infinity;
        for (final reply in trial.allLegalActions()) {
          final after = trial.clone();
          if (!after.applyAction(reply)) continue;
          final replyScore = after._scoreFor(me.opponent);
          if (replyScore > bestReply) bestReply = replyScore;
        }
        if (bestReply.isFinite) score -= bestReply * 0.85;
      }
      if (difficulty == 1) score += rng.nextDouble() * 2.0;
      if (difficulty == 0) score += rng.nextDouble() * 7.0;
      scored.add((action, score));
    }
    scored.sort((a, b) => b.$2.compareTo(a.$2));
    return scored.first.$1;
  }
}
