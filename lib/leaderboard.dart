import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'profile_store.dart';

/// Weekly stats store: the player's own games/wins per day of the
/// current week (Monday–Sunday), kept on this device only. The week
/// resets automatically on Monday.
///
/// This is deliberately NOT a fake global board: there are no invented
/// rival players here. A real worldwide ranking needs the online
/// server (see the note in [WeeklyLeaderboard]).
class WeeklyStatsStore extends ChangeNotifier {
  static final WeeklyStatsStore instance = WeeklyStatsStore._();

  WeeklyStatsStore._();

  static const _key = 'tg_weekly_stats';

  static const List<String> weekdayNames = [
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];

  SharedPreferences? _prefs;
  bool loaded = false;

  /// Monday of the current week, as yyyy-MM-dd.
  String weekKey = '';

  /// Day index 0 (Mon) .. 6 (Sun).
  final List<int> gamesPerDay = List.filled(7, 0);
  final List<int> winsPerDay = List.filled(7, 0);

  static String _dateKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String weekKeyFor(DateTime d) {
    final monday = d.subtract(Duration(days: d.weekday - 1));
    return _dateKey(monday);
  }

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final p = _prefs!;
    final currentWeek = weekKeyFor(DateTime.now());
    final raw = p.getString(_key);
    if (raw != null && raw.isNotEmpty) {
      try {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        if (m['week'] == currentWeek) {
          weekKey = currentWeek;
          final games = m['games'] as List? ?? [];
          final wins = m['wins'] as List? ?? [];
          for (var i = 0; i < 7; i++) {
            gamesPerDay[i] = i < games.length ? games[i] as int? ?? 0 : 0;
            winsPerDay[i] = i < wins.length ? wins[i] as int? ?? 0 : 0;
          }
          loaded = true;
          notifyListeners();
          return;
        }
      } catch (_) {
        // Corrupt data → start the week fresh.
      }
    }
    // New week (or first run): reset.
    weekKey = currentWeek;
    for (var i = 0; i < 7; i++) {
      gamesPerDay[i] = 0;
      winsPerDay[i] = 0;
    }
    loaded = true;
    await _save();
    notifyListeners();
  }

  Future<void> _save() async {
    final p = _prefs;
    if (p == null) return;
    await p.setString(
      _key,
      jsonEncode({
        'week': weekKey,
        'games': gamesPerDay,
        'wins': winsPerDay,
      }),
    );
  }

  /// Records one finished game in today's column. Call after every
  /// game (after PlayerProfile.recordGame).
  void recordGame({required bool won, DateTime? now}) {
    final at = now ?? DateTime.now();
    final currentWeek = weekKeyFor(at);
    if (currentWeek != weekKey) {
      // A new week started: reset before recording.
      weekKey = currentWeek;
      for (var i = 0; i < 7; i++) {
        gamesPerDay[i] = 0;
        winsPerDay[i] = 0;
      }
    }
    final day = at.weekday - 1; // 0 = Monday
    gamesPerDay[day]++;
    if (won) winsPerDay[day]++;
    _save();
    notifyListeners();
  }

  int gamesOn(int dayIndex) => gamesPerDay[dayIndex];

  int winsOn(int dayIndex) => winsPerDay[dayIndex];

  double winRateOn(int dayIndex) {
    final g = gamesPerDay[dayIndex];
    return g == 0 ? 0 : winsPerDay[dayIndex] / g * 100;
  }

  int get weekGames => gamesPerDay.fold(0, (a, b) => a + b);

  int get weekWins => winsPerDay.fold(0, (a, b) => a + b);

  double get weekWinRate =>
      weekGames == 0 ? 0 : weekWins / weekGames * 100;
}

/// Weekly leaderboard widget: the player's own week, day by day,
/// plus an honest note that the global board needs the online server.
/// Friends are listed by name only — same-device games keep no
/// per-friend stats yet, so no numbers are invented for them.
class WeeklyLeaderboard extends StatelessWidget {
  const WeeklyLeaderboard({super.key});

  @override
  Widget build(BuildContext context) {
    final store = WeeklyStatsStore.instance;
    final profile = PlayerProfile.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([store, profile]),
      builder: (context, _) {
        final todayIndex = DateTime.now().weekday - 1;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF1C2B22),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFF59E0B)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _TotalStat(label: 'مباريات الأسبوع', value: '${store.weekGames}'),
                  _TotalStat(label: 'انتصارات الأسبوع', value: '${store.weekWins}'),
                  _TotalStat(
                    label: 'نسبة الفوز',
                    value: '${store.weekWinRate.toStringAsFixed(0)}%',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            ...List.generate(7, (i) {
              final isToday = i == todayIndex;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: isToday
                      ? const Color(0xFF24382C)
                      : const Color(0xFF1C2B22),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isToday
                        ? const Color(0xFFF59E0B)
                        : Colors.white24,
                  ),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 76,
                      child: Text(
                        WeeklyStatsStore.weekdayNames[i] +
                            (isToday ? ' •' : ''),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: isToday
                              ? const Color(0xFFFACC15)
                              : Colors.white,
                        ),
                      ),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: store.winRateOn(i) / 100,
                          minHeight: 8,
                          backgroundColor: Colors.black45,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            Color(0xFF4ADE80),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      store.gamesOn(i) == 0
                          ? 'لم تلعب'
                          : '${store.winsOn(i)} فوز / ${store.gamesOn(i)} مباراة',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF1C2B22),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white24),
              ),
              child: const Text(
                '🏆 لوحة محلية: هذه إحصاءاتك أنت فقط على هذا الهاتف. '
                'لوحة الترتيب العالمية مع لاعبين حقيقيين تحتاج خادم '
                'الإنترنت، وستأتي في النسخة المتصلة.',
                style: TextStyle(fontSize: 14, color: Colors.white70),
              ),
            ),
            if (profile.friends.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF1C2B22),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white24),
                ),
                child: Text(
                  '👥 أصدقاؤك (${profile.friends.length}): '
                  '${profile.friends.join('، ')}. '
                  'مباريات الأصدقاء تُلعب على نفس الهاتف، لذلك لا تظهر '
                  'إحصاءاتهم هنا بعد.',
                  style: const TextStyle(fontSize: 14, color: Colors.white70),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _TotalStat extends StatelessWidget {
  final String label;
  final String value;

  const _TotalStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: Colors.white70),
        ),
      ],
    );
  }
}

/// Full leaderboard page: the weekly table plus the honesty notes.
/// Push it with: Navigator.of(context).push(MaterialPageRoute<void>(
///   builder: (_) => const LeaderboardPage()));
class LeaderboardPage extends StatelessWidget {
  const LeaderboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B1F14),
      appBar: AppBar(
        title: const Text(
          '🏆 لوحة الترتيب',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        backgroundColor: const Color(0xFF122019),
        foregroundColor: Colors.white,
      ),
      body: const SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: WeeklyLeaderboard(),
      ),
    );
  }
}
