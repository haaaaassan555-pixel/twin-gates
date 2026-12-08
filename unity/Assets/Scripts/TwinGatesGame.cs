// Twin Gates — Game Logic for Unity (C#)
// Port of the Flutter logic (lib/game_logic.dart), same rules:
// 7x7 board, 10 walls per player, 4 stars (+10 points +1 wall),
// 2 teleport gates (+5 points, one-use pair), centre wall pre-placed,
// starting scores Teal 120 / Gold 90, 90-second turn timer handled by UI.
// Pure C# — no UnityEngine dependency, so this file can be unit-tested
// in Unity (Test Runner) or in any C# project.
// Attach TwinGatesController.cs (UI) to drive it from the board.

using System;
using System.Collections.Generic;

namespace TwinGates
{
    public enum Player { Teal, Gold }

    public static class PlayerX
    {
        public static Player Opponent(this Player p) => p == Player.Teal ? Player.Gold : Player.Teal;
        public static int GoalRow(this Player p) => p == Player.Teal ? 0 : 6;
        public static string ArabicName(this Player p) => p == Player.Teal ? "أنت" : "الذئب";
    }

    public struct Pos : IEquatable<Pos>
    {
        public int r, c;
        public Pos(int r, int c) { this.r = r; this.c = c; }
        public bool Equals(Pos o) => r == o.r && c == o.c;
        public override bool Equals(object o) => o is Pos p && Equals(p);
        public override int GetHashCode() => r * 31 + c;
        public override string ToString() => r + "," + c;
        public static bool operator ==(Pos a, Pos b) => a.Equals(b);
        public static bool operator !=(Pos a, Pos b) => !a.Equals(b);
    }

    public struct Wall : IEquatable<Wall>
    {
        public int r, c;
        public bool horizontal;
        public Wall(int r, int c, bool horizontal) { this.r = r; this.c = c; this.horizontal = horizontal; }
        public bool Equals(Wall o) => r == o.r && c == o.c && horizontal == o.horizontal;
        public override bool Equals(object o) => o is Wall w && Equals(w);
        public override int GetHashCode() => (r * 31 + c) * 2 + (horizontal ? 1 : 0);
        public static bool operator ==(Wall a, Wall b) => a.Equals(b);
        public static bool operator !=(Wall a, Wall b) => !a.Equals(b);
    }

    public class GameAction
    {
        public Pos? MoveTo;
        public Wall? PlacedWall;
        public static GameAction Move(Pos p) => new GameAction { MoveTo = p };
        public static GameAction PlaceWall(Wall w) => new GameAction { PlacedWall = w };
    }

    public class TwinGatesGame
    {
        public const int Size = 7;
        public const int StartWalls = 10;
        public const int StartScoreTeal = 120;
        public const int StartScoreGold = 90;

        public static readonly HashSet<Pos> StartStars = new HashSet<Pos>
        {
            new Pos(1, 1), new Pos(1, 5), new Pos(5, 1), new Pos(5, 5)
        };
        public static readonly HashSet<Pos> StartGates = new HashSet<Pos>
        {
            new Pos(3, 0), new Pos(3, 6)
        };
        public static readonly Wall CentreWall = new Wall(3, 2, true);

        public Pos Teal = new Pos(6, 3);
        public Pos Gold = new Pos(0, 3);
        public Player Turn = Player.Teal;
        public HashSet<Wall> Walls = new HashSet<Wall> { CentreWall };
        public int TealWalls = StartWalls;
        public int GoldWalls = StartWalls;
        public HashSet<Pos> Stars = new HashSet<Pos>(StartStars);
        public HashSet<Pos> Gates = new HashSet<Pos>(StartGates);
        public int TealScore = StartScoreTeal;
        public int GoldScore = StartScoreGold;
        public Player? Winner;
        public string Message = "";

        public TwinGatesGame Clone()
        {
            return new TwinGatesGame
            {
                Teal = Teal, Gold = Gold, Turn = Turn,
                Walls = new HashSet<Wall>(Walls),
                TealWalls = TealWalls, GoldWalls = GoldWalls,
                Stars = new HashSet<Pos>(Stars), Gates = new HashSet<Pos>(Gates),
                TealScore = TealScore, GoldScore = GoldScore,
                Winner = Winner, Message = Message
            };
        }

        public Pos PosOf(Player p) => p == Player.Teal ? Teal : Gold;
        public int WallsOf(Player p) => p == Player.Teal ? TealWalls : GoldWalls;
        public int ScoreOf(Player p) => p == Player.Teal ? TealScore : GoldScore;

        bool Inside(Pos p) => p.r >= 0 && p.r < Size && p.c >= 0 && p.c < Size;
        bool HasWall(int r, int c, bool h) => Walls.Contains(new Wall(r, c, h));

        public bool Blocked(Pos from, Pos to)
        {
            int r = from.r, c = from.c;
            if (to.r == r + 1) return HasWall(r, c, true) || HasWall(r, c - 1, true);
            if (to.r == r - 1) return HasWall(r - 1, c, true) || HasWall(r - 1, c - 1, true);
            if (to.c == c + 1) return HasWall(r, c, false) || HasWall(r - 1, c, false);
            if (to.c == c - 1) return HasWall(r, c - 1, false) || HasWall(r - 1, c - 1, false);
            return true;
        }

        public List<Pos> LegalMoves(Player? player = null)
        {
            Player cur = player ?? Turn;
            Pos me = PosOf(cur), opp = PosOf(cur.Opponent());
            var moves = new List<Pos>();
            int[,] dirs = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } };
            for (int i = 0; i < 4; i++)
            {
                Pos next = new Pos(me.r + dirs[i, 0], me.c + dirs[i, 1]);
                if (!Inside(next) || Blocked(me, next)) continue;
                if (next != opp) { moves.Add(next); continue; }
                Pos beyond = new Pos(next.r + dirs[i, 0], next.c + dirs[i, 1]);
                if (Inside(beyond) && !Blocked(next, beyond)) { moves.Add(beyond); continue; }
                int[,] perps = dirs[i, 0] != 0
                    ? new int[,] { { 0, 1 }, { 0, -1 } }
                    : new int[,] { { 1, 0 }, { -1, 0 } };
                for (int j = 0; j < 2; j++)
                {
                    Pos side = new Pos(next.r + perps[j, 0], next.c + perps[j, 1]);
                    if (Inside(side) && !Blocked(next, side)) moves.Add(side);
                }
            }
            return moves;
        }

        // BFS shortest path to the goal row. Returns null when no path exists.
        public List<Pos> ShortestPath(Player player)
        {
            Pos start = PosOf(player);
            int goal = player.GoalRow();
            var parent = new Dictionary<Pos, Pos?>();
            parent[start] = null;
            var frontier = new List<Pos> { start };
            while (frontier.Count > 0)
            {
                var next = new List<Pos>();
                foreach (Pos p in frontier)
                {
                    if (p.r == goal)
                    {
                        var path = new List<Pos>();
                        Pos? cur = p;
                        while (cur.HasValue) { path.Add(cur.Value); cur = parent[cur.Value]; }
                        path.Reverse();
                        return path;
                    }
                    int[,] dirs = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } };
                    for (int i = 0; i < 4; i++)
                    {
                        Pos n = new Pos(p.r + dirs[i, 0], p.c + dirs[i, 1]);
                        if (!Inside(n) || parent.ContainsKey(n) || Blocked(p, n)) continue;
                        parent[n] = p;
                        next.Add(n);
                    }
                }
                frontier = next;
            }
            return null;
        }

        public int? DistanceToGoal(Player player)
        {
            var path = ShortestPath(player);
            return path == null ? (int?)null : path.Count - 1;
        }

        // Returns an Arabic error message, or null when the wall is legal.
        public string WallError(Wall wall, Player? player = null)
        {
            Player cur = player ?? Turn;
            if (WallsOf(cur) <= 0) return "انتهت حواجز هذا اللاعب، حرّك الشخصية.";
            if (wall.r < 0 || wall.r > 5 || wall.c < 0 || wall.c > 5)
                return "اختر مربعاً ليس في الصف أو العمود الأخير لبدء الحاجز.";
            if (Walls.Contains(new Wall(wall.r, wall.c, !wall.horizontal)))
                return "لا يمكن تقاطع حاجزين.";
            if (wall.horizontal)
            {
                if (HasWall(wall.r, wall.c - 1, true) || HasWall(wall.r, wall.c, true) || HasWall(wall.r, wall.c + 1, true))
                    return "يوجد حاجز أفقي متداخل هنا.";
            }
            else
            {
                if (HasWall(wall.r - 1, wall.c, false) || HasWall(wall.r, wall.c, false) || HasWall(wall.r + 1, wall.c, false))
                    return "يوجد حاجز عمودي متداخل هنا.";
            }
            var trial = Clone();
            trial.Walls.Add(wall);
            if (trial.DistanceToGoal(Player.Teal) == null || trial.DistanceToGoal(Player.Gold) == null)
                return "هذا الحاجز يغلق الطريق كاملاً، وهو ممنوع.";
            return null;
        }

        public bool ApplyMove(Pos target)
        {
            if (Winner != null) return false;
            if (!LegalMoves().Contains(target)) { Message = "اختر مربعاً مضيئاً بجانب الشخصية."; return false; }
            Player cur = Turn;
            if (cur == Player.Teal) Teal = target; else Gold = target;
            Message = "";
            if (Stars.Remove(target))
            {
                if (cur == Player.Teal) { TealWalls++; TealScore += 10; }
                else { GoldWalls++; GoldScore += 10; }
                Message = "نجمة! +10 نقاط وحاجز إضافي.";
            }
            if (Gates.Contains(target) && Gates.Count >= 2)
            {
                Pos other = new Pos(0, 0);
                foreach (Pos g in Gates) if (g != target) other = g;
                if (PosOf(cur.Opponent()) != other)
                {
                    if (cur == Player.Teal) { Teal = other; TealScore += 5; }
                    else { Gold = other; GoldScore += 5; }
                    Gates.Clear();
                    Message = "بوابة نقل! +5 نقاط.";
                }
            }
            Pos landed = cur == Player.Teal ? Teal : Gold;
            if (landed.r == cur.GoalRow())
            {
                Winner = cur;
                Message = cur == Player.Teal ? "مبروك! فزت ووصلت إلى البوابة." : "فاز الذئب! وصل إلى البوابة.";
            }
            else Turn = cur.Opponent();
            return true;
        }

        public bool ApplyWall(Wall wall)
        {
            if (Winner != null) return false;
            string err = WallError(wall);
            if (err != null) { Message = err; return false; }
            Walls.Add(wall);
            if (Turn == Player.Teal) TealWalls--; else GoldWalls--;
            Message = "";
            Turn = Turn.Opponent();
            return true;
        }

        public bool PassTurn()
        {
            if (Winner != null) return false;
            Turn = Turn.Opponent();
            Message = "انتهى الوقت — انتقل الدور إلى " + Turn.ArabicName() + ".";
            return true;
        }

        public bool ApplyAction(GameAction a)
        {
            if (a.MoveTo.HasValue) return ApplyMove(a.MoveTo.Value);
            if (a.PlacedWall.HasValue) return ApplyWall(a.PlacedWall.Value);
            return false;
        }

        public List<GameAction> AllLegalActions()
        {
            var actions = new List<GameAction>();
            foreach (Pos m in LegalMoves()) actions.Add(GameAction.Move(m));
            if (WallsOf(Turn) > 0)
                for (int r = 0; r < Size - 1; r++)
                    for (int c = 0; c < Size - 1; c++)
                        foreach (bool h in new[] { true, false })
                        {
                            var w = new Wall(r, c, h);
                            if (WallError(w) == null) actions.Add(GameAction.PlaceWall(w));
                        }
            return actions;
        }

        // ---- AI ----
        double ScoreFor(Player player)
        {
            if (Winner == player) return 10000;
            if (Winner == player.Opponent()) return -10000;
            int myD = DistanceToGoal(player) ?? 99;
            int oppD = DistanceToGoal(player.Opponent()) ?? 99;
            double score = (oppD - myD) * 10.0;
            // Threat awareness (same as Flutter): opponent 1 step from
            // winning is an emergency; walls matter most in the endgame.
            if (oppD == 1) score -= 60.0;
            if (myD == 1) score += 25.0;
            if (oppD == 2) score -= 15.0;
            double wallWeight = oppD <= 2 ? 1.5 : 0.6;
            score += (WallsOf(player) - WallsOf(player.Opponent())) * wallWeight;
            Pos me = PosOf(player);
            score += player == Player.Teal ? (6 - me.r) * 0.4 : me.r * 0.4;
            foreach (Pos s in Stars)
            {
                int d = Math.Abs(s.r - me.r) + Math.Abs(s.c - me.c);
                if (d <= 2) score += (3 - d) * 0.8;
            }
            foreach (Pos g in Gates)
            {
                int d = Math.Abs(g.r - me.r) + Math.Abs(g.c - me.c);
                if (d <= 2) score += (3 - d) * 0.5;
            }
            return score;
        }

        double WallValue(Wall wall, Player me)
        {
            int myBefore = DistanceToGoal(me) ?? 99;
            int oppBefore = DistanceToGoal(me.Opponent()) ?? 99;
            var trial = Clone();
            trial.Walls.Add(wall);
            int myAfter = trial.DistanceToGoal(me) ?? 99;
            int oppAfter = trial.DistanceToGoal(me.Opponent()) ?? 99;
            return (oppAfter - oppBefore) * 10.0 - (myAfter - myBefore) * 10.0;
        }

        GameAction BestScored(List<GameAction> actions, Player me, Random rng,
            double noise, double wallPenalty, bool lookahead, bool wallBonus = false)
        {
            var path = ShortestPath(me);
            GameAction best = null;
            double bestScore = double.NegativeInfinity;
            foreach (GameAction a in actions)
            {
                var trial = Clone();
                if (!trial.ApplyAction(a)) continue;
                double score = trial.ScoreFor(me);
                if (a.PlacedWall.HasValue)
                {
                    score -= wallPenalty;
                    if (wallBonus) score += WallValue(a.PlacedWall.Value, me) * 0.5;
                }
                else if (a.MoveTo.HasValue && path != null && path.Contains(a.MoveTo.Value))
                    score += 1.5;
                if (lookahead && trial.Winner == null)
                {
                    double bestReply = double.NegativeInfinity;
                    foreach (Pos mv in trial.LegalMoves())
                    {
                        var after = trial.Clone();
                        after.ApplyMove(mv);
                        double rs = after.ScoreFor(me.Opponent());
                        if (rs > bestReply) bestReply = rs;
                    }
                    if (!double.IsNegativeInfinity(bestReply)) score -= bestReply * 0.85;
                }
                score += rng.NextDouble() * noise;
                if (score > bestScore) { bestScore = score; best = a; }
            }
            return best ?? actions[0];
        }

        double BestMoveReplyScore(TwinGatesGame state, Player player)
        {
            double best = double.NegativeInfinity;
            foreach (Pos mv in state.LegalMoves())
            {
                var after = state.Clone();
                after.ApplyMove(mv);
                double s = after.ScoreFor(player);
                if (s > best) best = s;
            }
            return double.IsNegativeInfinity(best) ? 0.0 : best;
        }

        // Hard AI: 2-ply minimax over pruned candidates (every move +
        // the 10 most useful walls). Same algorithm as Flutter.
        GameAction BestMinimax(List<GameAction> actions, Player me)
        {
            var moves = actions.FindAll(a => a.MoveTo.HasValue);
            var walls = actions.FindAll(a => a.PlacedWall.HasValue);
            walls.Sort((a, b) => WallValue(b.PlacedWall.Value, me).CompareTo(WallValue(a.PlacedWall.Value, me)));
            var candidates = new List<GameAction>(moves);
            int added = 0;
            foreach (GameAction w in walls)
            {
                if (added >= 10) break;
                if (WallValue(w.PlacedWall.Value, me) <= 0) continue;
                candidates.Add(w);
                added++;
            }
            GameAction best = null;
            double bestScore = double.NegativeInfinity;
            foreach (GameAction a in candidates)
            {
                var trial = Clone();
                if (!trial.ApplyAction(a)) continue;
                double score = trial.ScoreFor(me);
                if (a.PlacedWall.HasValue) score += WallValue(a.PlacedWall.Value, me) * 0.5;
                if (trial.Winner == null)
                {
                    double oppReply = BestMoveReplyScore(trial, me.Opponent());
                    score -= oppReply * 0.85;
                    if (oppReply < 9000) score += BestMoveReplyScore(trial, me) * 0.15;
                }
                if (score > bestScore) { bestScore = score; best = a; }
            }
            return best ?? actions[0];
        }

        // difficulty: 0 سهل، 1 متوسط، 2 صعب
        public GameAction ChooseAiAction(int difficulty = 1, Random rng = null)
        {
            if (rng == null) rng = new Random();
            var actions = AllLegalActions();
            if (actions.Count == 0) return null;
            Player me = Turn;
            foreach (GameAction a in actions)
                if (a.MoveTo.HasValue && a.MoveTo.Value.r == me.GoalRow())
                {
                    if (difficulty == 0 && rng.NextDouble() < 0.5) break; // سهل يضيع الفوز أحياناً
                    return a;
                }
            if (difficulty == 0)
            {
                if (rng.NextDouble() < 0.65)
                {
                    var moves = actions.FindAll(a => a.MoveTo.HasValue);
                    var pool = moves.Count > 0 && rng.NextDouble() < 0.85 ? moves : actions;
                    return pool[rng.Next(pool.Count)];
                }
                return BestScored(actions, me, rng, 10.0, 3.0, false);
            }
            if (difficulty == 1)
            {
                if ((DistanceToGoal(me.Opponent()) ?? 99) == 1)
                {
                    GameAction bestWall = null;
                    double bestValue = 0.0;
                    foreach (GameAction a in actions)
                    {
                        if (!a.PlacedWall.HasValue) continue;
                        double v = WallValue(a.PlacedWall.Value, me);
                        if (v > bestValue) { bestValue = v; bestWall = a; }
                    }
                    if (bestWall != null) return bestWall;
                }
                return BestScored(actions, me, rng, 2.0, 1.2, false);
            }
            return BestMinimax(actions, me);
        }
    }
}
