import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'profile_store.dart';

/// Snapshot of everything achievements look at. Built from the profile
/// (wins / games / level / coins) plus the extra counters this system
/// tracks itself (stars, hard wins, clean wins, fastest win, streak),
/// because the profile store does not keep per-game detail.
class PlayerStats {
  final int wins;
  final int games;
  final int level;
  final int coins;
  final int starsCollected;
  final int bestStarsInGame;
  final int hardWins;
  final int cleanWins;
  final int? bestWinMoves;
  final int currentStreak;

  const PlayerStats({
    required this.wins,
    required this.games,
    required this.level,
    required this.coins,
    this.starsCollected = 0,
    this.bestStarsInGame = 0,
    this.hardWins = 0,
    this.cleanWins = 0,
    this.bestWinMoves,
    this.currentStreak = 0,
  });
}

/// One achievement: what it is, what unlocks it, and what it pays.
class Achievement {
  final String id;
  final String title;
  final String description;
  final String icon;
  final int rewardCoins;
  final bool Function(PlayerStats stats) isUnlocked;

  const Achievement({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.rewardCoins,
    required this.isUnlocked,
  });
}

/// The full list (12 achievements).
///
/// Note: the board only has 4 stars, so "5 stars in one game" is
/// impossible — the star-master achievement asks for all 4 stars in
/// one game instead. And "win without losing a wall" is read as
/// winning without placing any wall at all (a clean win).
final List<Achievement> allAchievements = [
  Achievement(
    id: 'first_win',
    title: 'أول فوز',
    description: 'فز بأول مباراة',
    icon: '🏆',
    rewardCoins: 50,
    isUnlocked: (s) => s.wins >= 1,
  ),
  Achievement(
    id: 'wins_10',
    title: '10 انتصارات',
    description: 'فز بـ 10 مباريات',
    icon: '🥇',
    rewardCoins: 100,
    isUnlocked: (s) => s.wins >= 10,
  ),
  Achievement(
    id: 'wins_50',
    title: 'أسطورة البوابات',
    description: 'فز بـ 50 مباراة',
    icon: '👑',
    rewardCoins: 300,
    isUnlocked: (s) => s.wins >= 50,
  ),
  Achievement(
    id: 'first_star',
    title: 'أول نجمة',
    description: 'اجمع أول نجمة في مباراة',
    icon: '⭐',
    rewardCoins: 20,
    isUnlocked: (s) => s.starsCollected >= 1,
  ),
  Achievement(
    id: 'star_collector',
    title: 'جامع النجوم',
    description: 'اجمع 10 نجوم في كل مبارياتك',
    icon: '🌟',
    rewardCoins: 100,
    isUnlocked: (s) => s.starsCollected >= 10,
  ),
  Achievement(
    id: 'star_master',
    title: 'سيد النجوم',
    description: 'اجمع النجوم الأربع كلها في مباراة واحدة',
    icon: '💫',
    rewardCoins: 150,
    isUnlocked: (s) => s.bestStarsInGame >= 4,
  ),
  Achievement(
    id: 'clean_win',
    title: 'فوز نظيف',
    description: 'فز بمباراة دون وضع أي حاجز',
    icon: '🧼',
    rewardCoins: 100,
    isUnlocked: (s) => s.cleanWins >= 1,
  ),
  Achievement(
    id: 'fast_win',
    title: 'فوز خاطف',
    description: 'فز بمباراة في أقل من 20 نقلة',
    icon: '⚡',
    rewardCoins: 150,
    isUnlocked: (s) => s.bestWinMoves != null && s.bestWinMoves! < 20,
  ),
  Achievement(
    id: 'streak_3',
    title: '3 أيام متتالية',
    description: 'فز في 3 أيام متتالية',
    icon: '🔥',
    rewardCoins: 150,
    isUnlocked: (s) => s.currentStreak >= 3,
  ),
  Achievement(
    id: 'level_5',
    title: 'المستوى 5',
    description: 'وصل إلى المستوى 5',
    icon: '🎖️',
    rewardCoins: 100,
    isUnlocked: (s) => s.level >= 5,
  ),
  Achievement(
    id: 'hard_win',
    title: 'قاهر الذئب الصعب',
    description: 'فز على الذئب في المستوى الصعب',
    icon: '🐺',
    rewardCoins: 200,
    isUnlocked: (s) => s.hardWins >= 1,
  ),
  Achievement(
    id: 'coins_100',
    title: 'أول 100 عملة',
    description: 'اجمع 100 عملة في رصيدك',
    icon: '🪙',
    rewardCoins: 50,
    isUnlocked: (s) => s.coins >= 100,
  ),
];

/// Pure logic, easy to unit-test: which achievements are newly
/// unlocked by [stats], given the ids already unlocked.
List<Achievement> newlyUnlocked(
  PlayerStats stats,
  Set<String> alreadyUnlocked,
) {
  return allAchievements
      .where(
        (a) => !alreadyUnlocked.contains(a.id) && a.isUnlocked(stats),
      )
      .toList();
}

/// Achievements store: keeps the unlocked ids and the extra per-game
/// counters in SharedPreferences, checks unlocks after every game,
/// and pays the coin reward through the profile store.
class AchievementsStore extends ChangeNotifier {
  static final AchievementsStore instance = AchievementsStore._();

  AchievementsStore._();

  static const _unlockedKey = 'tg_ach_unlocked';
  static const _extendedKey = 'tg_ach_extended';

  SharedPreferences? _prefs;
  bool loaded = false;

  Set<String> unlockedIds = {};

  // Extra counters the profile store does not keep.
  int totalStars = 0;
  int bestStarsInGame = 0;
  int hardWins = 0;
  int cleanWins = 0;
  int? bestWinMoves;
  int currentStreak = 0;
  String lastWinDate = '';

  static String _dateKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final p = _prefs!;
    unlockedIds = p.getStringList(_unlockedKey)?.toSet() ?? {};
    final raw = p.getString(_extendedKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        totalStars = m['totalStars'] as int? ?? 0;
        bestStarsInGame = m['bestStarsInGame'] as int? ?? 0;
        hardWins = m['hardWins'] as int? ?? 0;
        cleanWins = m['cleanWins'] as int? ?? 0;
        bestWinMoves = m['bestWinMoves'] as int?;
        currentStreak = m['currentStreak'] as int? ?? 0;
        lastWinDate = m['lastWinDate'] as String? ?? '';
      } catch (_) {
        // Corrupt data → start the extended counters fresh.
      }
    }
    loaded = true;
    notifyListeners();
  }

  Future<void> _save() async {
    final p = _prefs;
    if (p == null) return;
    await p.setStringList(_unlockedKey, unlockedIds.toList());
    await p.setString(
      _extendedKey,
      jsonEncode({
        'totalStars': totalStars,
        'bestStarsInGame': bestStarsInGame,
        'hardWins': hardWins,
        'cleanWins': cleanWins,
        'bestWinMoves': bestWinMoves,
        'currentStreak': currentStreak,
        'lastWinDate': lastWinDate,
      }),
    );
  }

  /// Current snapshot: profile fields + this store's counters.
  PlayerStats currentStats() {
    final profile = PlayerProfile.instance;
    return PlayerStats(
      wins: profile.wins,
      games: profile.games,
      level: profile.level,
      coins: profile.coins,
      starsCollected: totalStars,
      bestStarsInGame: bestStarsInGame,
      hardWins: hardWins,
      cleanWins: cleanWins,
      bestWinMoves: bestWinMoves,
      currentStreak: currentStreak,
    );
  }

  bool isUnlocked(String id) => unlockedIds.contains(id);

  int get unlockedCount => unlockedIds.length;

  /// Checks unlocks against the current stats, pays the rewards and
  /// saves. Returns the newly unlocked achievements (empty if none).
  List<Achievement> checkNow() {
    final fresh = newlyUnlocked(currentStats(), unlockedIds);
    if (fresh.isEmpty) return fresh;
    final profile = PlayerProfile.instance;
    for (final a in fresh) {
      unlockedIds.add(a.id);
      profile.addCoins(a.rewardCoins);
      profile.addMail(
        'إنجاز جديد! ${a.icon}',
        'حققت إنجاز «${a.title}» وحصلت على +${a.rewardCoins} عملة.',
      );
    }
    _save();
    notifyListeners();
    return fresh;
  }

  /// Call after a finished game (after PlayerProfile.recordGame, so
  /// wins/games/level are already updated). [difficulty] is 0 سهل،
  /// 1 متوسط، 2 صعب. [moves] is the player's own move count in the
  /// game; [wallsPlaced] how many walls the player placed.
  /// Returns newly unlocked achievements.
  List<Achievement> recordGameResult({
    required bool won,
    int difficulty = 1,
    int starsInGame = 0,
    int? moves,
    int wallsPlaced = 0,
    DateTime? now,
  }) {
    final today = _dateKey(now ?? DateTime.now());
    if (starsInGame > 0) {
      totalStars += starsInGame;
      if (starsInGame > bestStarsInGame) {
        bestStarsInGame = starsInGame;
      }
    }
    if (won) {
      if (difficulty == 2) hardWins++;
      if (wallsPlaced == 0) cleanWins++;
      if (moves != null) {
        bestWinMoves = bestWinMoves == null
            ? moves
            : (moves < bestWinMoves! ? moves : bestWinMoves);
      }
      // Win streak across days: same day keeps it, yesterday extends
      // it, any gap restarts it at 1.
      if (lastWinDate != today) {
        final yesterday = _dateKey(
          (now ?? DateTime.now()).subtract(const Duration(days: 1)),
        );
        currentStreak = lastWinDate == yesterday ? currentStreak + 1 : 1;
        lastWinDate = today;
      }
    }
    return checkNow();
  }
}

/// Small list widget: every achievement with its state (unlocked gold
/// / locked greyed). Embed it in any page, e.g. the Profile page.
class AchievementsList extends StatelessWidget {
  const AchievementsList({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AchievementsStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFF1C2B22),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white24),
              ),
              child: Text(
                '🏆 الإنجازات: ${store.unlockedCount} / ${allAchievements.length} مفتوحة',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 10),
            ...allAchievements.map((a) {
              final unlocked = store.isUnlocked(a.id);
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF1C2B22),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: unlocked
                        ? const Color(0xFFF59E0B)
                        : Colors.white24,
                    width: unlocked ? 2 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Text(
                      unlocked ? a.icon : '🔒',
                      style: const TextStyle(fontSize: 28),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            a.title,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                              color: unlocked
                                  ? Colors.white
                                  : Colors.white54,
                            ),
                          ),
                          Text(
                            a.description,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          unlocked ? 'مفتوح ✓' : '+${a.rewardCoins} 🪙',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: unlocked
                                ? const Color(0xFF4ADE80)
                                : const Color(0xFFFACC15),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
          ],
        );
      },
    );
  }
}
