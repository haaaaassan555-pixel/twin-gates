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

  /// Count of illegal actions submitted to [applyMove]/[applyWall]
  /// (or [applyAction]) on this game instance. It only ever grows:
  /// legal actions never touch it, and a finished game returning false
  /// for a late action does not count. The counter is local audit data
  /// only — the client must never be trusted to report it; the future
  /// server keeps its own count per player (see docs/ANTI_CHEAT.md).
  int cheatAttempts;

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
    this.cheatAttempts = 0,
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
    cheatAttempts: cheatAttempts,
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
    final path = shortestPath(player);
    return path == null ? null : path.length - 1;
  }

  /// BFS shortest path from the pawn's cell to the goal row, ignoring
  /// the opponent's pawn. The first element is the pawn's current cell
  /// and the last is on the goal row. Returns null when no path exists.
  /// Used by the AI (follow the path, evaluate walls) and by the
  /// wall-legality check (a wall is illegal when it leaves no path).
  List<Pos>? shortestPath(Player player) {
    final start = posOf(player);
    final goal = player.goalRow;
    // Parent of each reached cell, for rebuilding the path.
    final parent = <Pos, Pos?>{start: null};
    var frontier = <Pos>[start];
    while (frontier.isNotEmpty) {
      final next = <Pos>[];
      for (final p in frontier) {
        if (p.r == goal) {
          final path = <Pos>[];
          Pos? cur = p;
          while (cur != null) {
            path.add(cur);
            cur = parent[cur];
          }
          return path.reversed.toList();
        }
        for (final d in const [
          [1, 0],
          [-1, 0],
          [0, 1],
          [0, -1],
        ]) {
          final n = Pos(p.r + d[0], p.c + d[1]);
          if (!_inside(n) || parent.containsKey(n) || blocked(p, n)) {
            continue;
          }
          parent[n] = p;
          next.add(n);
        }
      }
      frontier = next;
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

  // ------------------------------------------------------------------
  // Server-side validation hook (anti-cheat).
  //
  // These checks re-derive legality from the CURRENT state only
  // (turn, legal moves, wallError with its BFS no-path rule) — they
  // never trust anything the caller claims (no claimed score, coins,
  // timer, or wall count). The future online server MUST call the
  // same checks on its own authoritative copy of the game before
  // applying any client-submitted action, and MUST reject the action
  // when this returns false. See docs/ANTI_CHEAT.md and
  // docs/ADMIN_SECURITY.md. The local [cheatAttempts] counter below
  // is only an audit aid; the server keeps its own count.
  // ------------------------------------------------------------------

  /// True only when [action] is legal for [player] right now: it is
  /// that player's turn, the game is not over, and the move is in
  /// [legalMoves] or the wall passes [wallError] (including the BFS
  /// rule that a wall must never close every path to a goal).
  bool isLegalAction(GameAction action, Player player) {
    if (winner != null) return false;
    if (player != turn) return false;
    if (action.moveTo != null) {
      return legalMoves(player).contains(action.moveTo);
    }
    if (action.wall != null) {
      return wallError(action.wall!, player) == null;
    }
    return false; // An action with neither a move nor a wall.
  }

  /// Same check as [isLegalAction]; the name the server calls.
  bool validateAction(GameAction action, Player player) =>
      isLegalAction(action, player);

  bool applyMove(Pos target) {
    if (winner != null) return false;
    if (!legalMoves().contains(target)) {
      cheatAttempts++;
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
      cheatAttempts++;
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
    // Threat awareness: an opponent one step from winning is an
    // emergency, and being one step from winning yourself is valuable.
    // This makes the AI block instead of walking into a loss.
    if (oppDistance == 1) score -= 60.0;
    if (myDistance == 1) score += 25.0;
    if (oppDistance == 2) score -= 15.0;
    // Walls are worth more when the opponent is close: a wall that
    // buys a turn matters most in the endgame.
    final wallWeight = oppDistance <= 2 ? 1.5 : 0.6;
    score += (wallsOf(player) - wallsOf(player.opponent)) * wallWeight;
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

  /// How much a wall slows the opponent down, minus how much it slows
  /// the AI itself (in points: each extra step is worth 10). Positive
  /// means the wall hurts the opponent more than it hurts the AI.
  /// Only call with a legal wall.
  double _wallValue(Wall wall, Player me) {
    final myBefore = distanceToGoal(me) ?? 99;
    final oppBefore = distanceToGoal(me.opponent) ?? 99;
    final trial = clone()..walls.add(wall);
    final myAfter = trial.distanceToGoal(me) ?? 99;
    final oppAfter = trial.distanceToGoal(me.opponent) ?? 99;
    return (oppAfter - oppBefore) * 10.0 - (myAfter - myBefore) * 10.0;
  }

  /// Best reply score for [player] considering only moves (fast).
  /// Used inside the hard AI's 2-ply search.
  double _bestMoveReplyScore(TwinGatesGame state, Player player) {
    var best = -double.infinity;
    for (final move in state.legalMoves()) {
      final after = state.clone();
      after.applyMove(move);
      final s = after._scoreFor(player);
      if (s > best) best = s;
    }
    return best.isFinite ? best : 0.0;
  }

  /// Candidate actions for the hard AI: every move, plus only the
  /// walls that actually hurt the opponent (top 10 by wall value).
  /// Searching all ~70 walls at depth 2 would be far too slow on a
  /// phone; pruning to useful walls keeps the search under ~100ms.
  List<GameAction> _hardCandidates(List<GameAction> actions, Player me) {
    final moves = actions.where((a) => a.moveTo != null).toList();
    final walls = actions.where((a) => a.wall != null).toList();
    walls.sort((a, b) =>
        _wallValue(b.wall!, me).compareTo(_wallValue(a.wall!, me)));
    final usefulWalls = walls
        .where((a) => _wallValue(a.wall!, me) > 0)
        .take(10)
        .toList();
    return [...moves, ...usefulWalls];
  }

  /// Hard AI: 2-ply minimax over pruned candidates.
  /// Score = my position after my action
  ///         - 0.85 * opponent's best reply
  ///         + 0.50 * my best follow-up move.
  /// This sees traps the old 1-ply search missed: e.g. a wall that
  /// looks good now but lets the opponent win next turn is rejected.
  GameAction _bestMinimax(List<GameAction> actions, Player me) {
    final candidates = _hardCandidates(actions, me);
    GameAction? best;
    var bestScore = -double.infinity;
    for (final action in candidates) {
      final trial = clone();
      if (!trial.applyAction(action)) continue;
      var score = trial._scoreFor(me);
      if (action.wall != null) score += _wallValue(action.wall!, me) * 0.5;
      if (trial.winner == null) {
        final oppReply = _bestMoveReplyScore(trial, me.opponent);
        score -= oppReply * 0.85;
        // My best follow-up after the opponent's reply (approx:
        // evaluate from the trial position, opponent to move).
        // Only computed when the opponent cannot win immediately.
        if (oppReply < 9000) {
          final myReply = _bestMoveReplyScore(trial, me);
          score += myReply * 0.15;
        }
      }
      if (score > bestScore) {
        bestScore = score;
        best = action;
      }
    }
    return best ?? actions.first;
  }

  /// Picks the best scored action for [me].
  ///
  /// [noise] is random jitter (easy is noisy, hard has none).
  /// [wallPenalty] is an extra cost for placing a wall: easy throws
  /// walls away, medium is careful, hard pays nothing.
  /// [lookahead] subtracts the opponent's best reply (hard only; the
  /// replies considered are the opponent's moves, which is where the
  /// immediate threats live — this keeps the search fast).
  /// [wallBonus] rewards walls that delay the opponent (hard only).
  GameAction _bestScored(
    List<GameAction> actions,
    Player me,
    Random rng, {
    required double noise,
    required double wallPenalty,
    required bool lookahead,
    bool wallBonus = false,
  }) {
    final path = shortestPath(me);
    GameAction? best;
    var bestScore = -double.infinity;
    for (final action in actions) {
      final trial = clone();
      if (!trial.applyAction(action)) continue;
      var score = trial._scoreFor(me);
      if (action.wall != null) {
        score -= wallPenalty;
        if (wallBonus) score += _wallValue(action.wall!, me) * 0.5;
      } else if (action.moveTo != null &&
          path != null &&
          path.contains(action.moveTo)) {
        score += 1.5; // Stay on the shortest path to the goal.
      }
      if (lookahead && trial.winner == null) {
        // The opponent's best reply, from the opponent's point of view.
        var bestReply = -double.infinity;
        for (final move in trial.legalMoves()) {
          final after = trial.clone();
          after.applyMove(move);
          final replyScore = after._scoreFor(me.opponent);
          if (replyScore > bestReply) bestReply = replyScore;
        }
        if (bestReply.isFinite) score -= bestReply * 0.85;
      }
      score += rng.nextDouble() * noise;
      if (score > bestScore) {
        bestScore = score;
        best = action;
      }
    }
    return best ?? actions.first;
  }

  /// The wolf's move.
  ///
  /// difficulty 0 (easy): mostly random moves, rarely a wall, and it
  /// sometimes even misses an immediate win — a real beginner.
  /// difficulty 1 (medium): follows its shortest path, places a wall
  /// only when it clearly helps, with a little randomness.
  /// difficulty 2 (hard): 2-ply minimax over pruned candidates —
  /// every move + the 10 most useful walls — with threat-aware
  /// scoring (opponent 1 step from winning = emergency). No randomness.
  GameAction? chooseAiAction({int difficulty = 1, Random? random}) {
    final rng = random ?? Random();
    final actions = allLegalActions();
    if (actions.isEmpty) return null;
    final me = turn;

    // Immediate winning move: medium and hard always take it; easy
    // sometimes misses it (a mistake).
    final winning = actions
        .where((a) => a.moveTo != null && a.moveTo!.r == me.goalRow)
        .toList();
    if (winning.isNotEmpty) {
      if (difficulty == 0 && rng.nextDouble() < 0.5) {
        // Missed the win — fall through to a random pick.
      } else {
        return winning.first;
      }
    }

    if (difficulty == 0) {
      if (rng.nextDouble() < 0.65) {
        // Mostly a random move; only sometimes a random wall.
        final moves = actions.where((a) => a.moveTo != null).toList();
        final pool = moves.isNotEmpty && rng.nextDouble() < 0.85
            ? moves
            : actions;
        return pool[rng.nextInt(pool.length)];
      }
      return _bestScored(
        actions,
        me,
        rng,
        noise: 10.0,
        wallPenalty: 3.0,
        lookahead: false,
      );
    }

    if (difficulty == 1) {
      // Medium: if the opponent is one step from winning, block with
      // the best wall instead of wandering — the old version only
      // learned this from the score, and often moved instead.
      if ((distanceToGoal(me.opponent) ?? 99) == 1) {
        GameAction? bestWall;
        var bestValue = 0.0;
        for (final a in actions) {
          if (a.wall == null) continue;
          final v = _wallValue(a.wall!, me);
          if (v > bestValue) {
            bestValue = v;
            bestWall = a;
          }
        }
        if (bestWall != null) return bestWall;
      }
      return _bestScored(
        actions,
        me,
        rng,
        noise: 2.0,
        wallPenalty: 1.2,
        lookahead: false,
      );
    }

    // Hard: 2-ply minimax over pruned candidates (see _bestMinimax).
    return _bestMinimax(actions, me);
  }
}
