import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twin_gates/achievements.dart';
import 'package:twin_gates/challenges.dart';
import 'package:twin_gates/leaderboard.dart';
import 'package:twin_gates/profile_store.dart';

void main() {
  group('achievements: newlyUnlocked (pure logic)', () {
    const empty = PlayerStats(wins: 0, games: 0, level: 1, coins: 0);

    test('fresh player unlocks nothing', () {
      expect(newlyUnlocked(empty, {}), isEmpty);
    });

    test('first win unlocks only first_win', () {
      final stats = PlayerStats(wins: 1, games: 1, level: 1, coins: 100);
      final unlocked = newlyUnlocked(stats, {});
      expect(unlocked.map((a) => a.id), contains('first_win'));
      // coins 100 also unlocks coins_100, but not wins_10.
      expect(unlocked.map((a) => a.id), contains('coins_100'));
      expect(unlocked.map((a) => a.id), isNot(contains('wins_10')));
    });

    test('already unlocked achievements are not returned again', () {
      final stats = PlayerStats(wins: 1, games: 1, level: 1, coins: 100);
      final unlocked = newlyUnlocked(stats, {'first_win', 'coins_100'});
      expect(unlocked, isEmpty);
    });

    test('10 wins unlocks wins_10 (and first_win)', () {
      final stats = PlayerStats(wins: 10, games: 12, level: 2, coins: 0);
      final ids = newlyUnlocked(stats, {}).map((a) => a.id);
      expect(ids, containsAll(['first_win', 'wins_10']));
      expect(ids, isNot(contains('wins_50')));
    });

    test('50 wins unlocks the legend achievement', () {
      final stats = PlayerStats(wins: 50, games: 60, level: 6, coins: 0);
      final ids = newlyUnlocked(stats, {}).map((a) => a.id);
      expect(ids, containsAll(['first_win', 'wins_10', 'wins_50']));
    });

    test('stars: first star, 10 stars, all 4 in one game', () {
      final one = PlayerStats(
        wins: 0,
        games: 1,
        level: 1,
        coins: 0,
        starsCollected: 1,
      );
      expect(
        newlyUnlocked(one, {}).map((a) => a.id),
        contains('first_star'),
      );
      final ten = PlayerStats(
        wins: 0,
        games: 5,
        level: 1,
        coins: 0,
        starsCollected: 10,
      );
      expect(
        newlyUnlocked(ten, {}).map((a) => a.id),
        contains('star_collector'),
      );
      final fourInOne = PlayerStats(
        wins: 1,
        games: 1,
        level: 1,
        coins: 0,
        starsCollected: 4,
        bestStarsInGame: 4,
      );
      expect(
        newlyUnlocked(fourInOne, {}).map((a) => a.id),
        contains('star_master'),
      );
      final threeInOne = PlayerStats(
        wins: 1,
        games: 1,
        level: 1,
        coins: 0,
        starsCollected: 3,
        bestStarsInGame: 3,
      );
      expect(
        newlyUnlocked(threeInOne, {}).map((a) => a.id),
        isNot(contains('star_master')),
      );
    });

    test('fast win needs under 20 moves', () {
      const fast = PlayerStats(
        wins: 1,
        games: 1,
        level: 1,
        coins: 0,
        bestWinMoves: 15,
      );
      expect(
        newlyUnlocked(fast, {}).map((a) => a.id),
        contains('fast_win'),
      );
      const slow = PlayerStats(
        wins: 1,
        games: 1,
        level: 1,
        coins: 0,
        bestWinMoves: 25,
      );
      expect(
        newlyUnlocked(slow, {}).map((a) => a.id),
        isNot(contains('fast_win')),
      );
      const unknown = PlayerStats(wins: 1, games: 1, level: 1, coins: 0);
      expect(
        newlyUnlocked(unknown, {}).map((a) => a.id),
        isNot(contains('fast_win')),
      );
    });

    test('streak, level, hard win and clean win', () {
      const stats = PlayerStats(
        wins: 5,
        games: 8,
        level: 5,
        coins: 0,
        hardWins: 1,
        cleanWins: 1,
        currentStreak: 3,
      );
      final ids = newlyUnlocked(stats, {}).map((a) => a.id);
      expect(
        ids,
        containsAll(['streak_3', 'level_5', 'hard_win', 'clean_win']),
      );
    });
  });

  group('achievements store: streak + persistence', () {
    test('recordGameResult tracks a 3-day streak and unlocks streak_3', () async {
      SharedPreferences.setMockInitialValues({});
      final store = AchievementsStore.instance;
      await store.load();
      // Simulate the profile already having wins so stats line up.
      PlayerProfile.instance.wins = 3;
      PlayerProfile.instance.games = 3;
      final day1 = DateTime(2026, 12, 6);
      final day2 = DateTime(2026, 12, 7);
      final day3 = DateTime(2026, 12, 8);
      store.recordGameResult(won: true, now: day1);
      store.recordGameResult(won: true, now: day2);
      final unlocked = store.recordGameResult(won: true, now: day3);
      expect(store.currentStreak, 3);
      expect(unlocked.map((a) => a.id), contains('streak_3'));
      // A gap day resets the streak to 1.
      store.recordGameResult(won: true, now: DateTime(2026, 12, 10));
      expect(store.currentStreak, 1);
    });
  });

  group('challenges: deterministic generation', () {
    test('same date gives the same challenges', () {
      final date = DateTime(2026, 12, 8);
      final a = DailyChallenges.generateDaily(date);
      final b = DailyChallenges.generateDaily(date);
      expect(a.map((c) => c.id), orderedEquals(b.map((c) => c.id)));
      expect(a.length, 3);
      // 3 distinct kinds.
      expect(a.map((c) => c.kind).toSet().length, 3);
    });

    test('a different date gives different challenge ids', () {
      final a = DailyChallenges.generateDaily(DateTime(2026, 12, 8));
      final b = DailyChallenges.generateDaily(DateTime(2026, 12, 9));
      expect(a.map((c) => c.id), isNot(orderedEquals(b.map((c) => c.id))));
    });

    test('weekly challenge is stable inside the week', () {
      final monday = DailyChallenges.generateWeekly(DateTime(2026, 12, 7));
      final friday = DailyChallenges.generateWeekly(DateTime(2026, 12, 11));
      expect(monday.id, friday.id);
      expect(monday.target, 5);
      final nextWeek = DailyChallenges.generateWeekly(DateTime(2026, 12, 14));
      expect(nextWeek.id, isNot(monday.id));
    });
  });

  group('challenge store: progress + claim', () {
    test('win events advance win and play challenges', () async {
      SharedPreferences.setMockInitialValues({});
      final store = ChallengeStore.instance;
      await store.load();
      final date = DateTime(2026, 12, 8);
      // Record 2 wins: whatever today's kinds are, win progress is 2
      // if a win challenge exists today, and play progress is 2 if a
      // play challenge exists today.
      store.recordEvent(ChallengeEvent.gameWon, now: date);
      store.recordEvent(ChallengeEvent.gameWon, now: date);
      final daily = store.daily(date);
      for (final c in daily) {
        if (c.kind == ChallengeKind.winGames) {
          expect(c.progress, 2);
          expect(c.isComplete, isTrue);
        }
        if (c.kind == ChallengeKind.playGames) {
          expect(c.progress, 2);
        }
      }
      final weekly = store.weekly(date);
      expect(weekly.progress, 2);
    });

    test('claim pays coins once only', () async {
      SharedPreferences.setMockInitialValues({});
      final store = ChallengeStore.instance;
      await store.load();
      PlayerProfile.instance.coins = 0;
      final date = DateTime(2026, 12, 8);
      final weekly = store.weekly(date);
      for (var i = 0; i < weekly.target; i++) {
        store.recordEvent(ChallengeEvent.gameWon, now: date);
      }
      final done = store.weekly(date);
      expect(done.isComplete, isTrue);
      final paid = store.claim(done);
      expect(paid, weekly.rewardCoins);
      expect(PlayerProfile.instance.coins, weekly.rewardCoins);
      // Second claim pays nothing.
      expect(store.claim(store.weekly(date)), 0);
    });
  });

  group('weekly leaderboard store', () {
    test('records games per day and totals', () async {
      SharedPreferences.setMockInitialValues({});
      final store = WeeklyStatsStore.instance;
      await store.load();
      final monday = DateTime(2026, 12, 7); // a Monday
      store.recordGame(won: true, now: monday);
      store.recordGame(won: false, now: monday);
      store.recordGame(won: true, now: DateTime(2026, 12, 8));
      expect(store.gamesOn(0), 2);
      expect(store.winsOn(0), 1);
      expect(store.gamesOn(1), 1);
      expect(store.winsOn(1), 1);
      expect(store.weekGames, 3);
      expect(store.weekWins, 2);
      expect(store.weekWinRate, closeTo(66.67, 0.01));
      expect(store.winRateOn(0), 50);
    });
  });
}
