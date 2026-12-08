import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'profile_store.dart';

/// The kind of thing a challenge asks for. Progress events map to
/// kinds: a win also counts as a played game.
enum ChallengeKind { winGames, playGames, collectStars, placeWalls }

/// Events the game reports to the challenge store.
enum ChallengeEvent { gameWon, gamePlayed, starCollected, wallPlaced }

/// One daily or weekly challenge. [id] embeds the day (or week) key,
/// so progress from a past day/week never leaks into a new one.
class Challenge {
  final String id;
  final ChallengeKind kind;
  final String title;
  final String description;
  final int target;
  final int progress;
  final int rewardCoins;
  final bool isWeekly;
  final bool claimed;

  const Challenge({
    required this.id,
    required this.kind,
    required this.title,
    required this.description,
    required this.target,
    this.progress = 0,
    required this.rewardCoins,
    this.isWeekly = false,
    this.claimed = false,
  });

  bool get isComplete => progress >= target;

  double get fraction => (progress / target).clamp(0.0, 1.0);

  Challenge copyWith({int? progress, bool? claimed}) => Challenge(
    id: id,
    kind: kind,
    title: title,
    description: description,
    target: target,
    progress: progress ?? this.progress,
    rewardCoins: rewardCoins,
    isWeekly: isWeekly,
    claimed: claimed ?? this.claimed,
  );
}

/// Deterministic challenge generation: the same date always produces
/// the same challenges (seeded by day-of-year), a new day produces a
/// new set. Fully offline — no server involved.
class DailyChallenges {
  static int _dayOfYear(DateTime d) {
    final start = DateTime(d.year, 1, 1);
    return d.difference(start).inDays + 1;
  }

  static String dateKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Monday of the week containing [d], as a date key.
  static String weekKey(DateTime d) {
    final monday = d.subtract(Duration(days: d.weekday - 1));
    return dateKey(monday);
  }

  static Challenge _challengeFor(
    ChallengeKind kind,
    String key,
    bool isWeekly,
  ) {
    switch (kind) {
      case ChallengeKind.winGames:
        return Challenge(
          id: '$key-win',
          kind: kind,
          title: isWeekly ? 'فز بـ 5 مباريات' : 'فز بمباراتين',
          description: isWeekly
              ? 'فز بـ 5 مباريات خلال هذا الأسبوع'
              : 'فز بمباراتين اليوم',
          target: isWeekly ? 5 : 2,
          rewardCoins: isWeekly ? 250 : 80,
          isWeekly: isWeekly,
        );
      case ChallengeKind.playGames:
        return Challenge(
          id: '$key-play',
          kind: kind,
          title: 'العب 3 مباريات',
          description: 'العب 3 مباريات اليوم، فوزاً أو خسارة',
          target: 3,
          rewardCoins: 50,
          isWeekly: isWeekly,
        );
      case ChallengeKind.collectStars:
        return Challenge(
          id: '$key-stars',
          kind: kind,
          title: 'اجمع 3 نجوم',
          description: 'اجمع 3 نجوم أثناء اللعب',
          target: 3,
          rewardCoins: 60,
          isWeekly: isWeekly,
        );
      case ChallengeKind.placeWalls:
        return Challenge(
          id: '$key-walls',
          kind: kind,
          title: 'ضع 5 حواجز',
          description: 'ضع 5 حواجز في مبارياتك',
          target: 5,
          rewardCoins: 60,
          isWeekly: isWeekly,
        );
    }
  }

  /// The 3 daily challenges for [date]: 3 distinct kinds, picked by a
  /// shuffle seeded with the day-of-year.
  static List<Challenge> generateDaily(DateTime date) {
    final seed = date.year * 1000 + _dayOfYear(date);
    final rand = Random(seed);
    final kinds = ChallengeKind.values.toList()..shuffle(rand);
    final key = dateKey(date);
    return kinds.take(3).map((k) => _challengeFor(k, key, false)).toList();
  }

  /// The weekly challenge: win 5 games during the week (Monday–Sunday).
  static Challenge generateWeekly(DateTime date) {
    return _challengeFor(ChallengeKind.winGames, weekKey(date), true);
  }
}

/// Challenge progress store: keeps per-challenge progress and claimed
/// state in SharedPreferences, keyed by challenge id (which embeds
/// the day/week, so old entries are simply ignored later).
class ChallengeStore extends ChangeNotifier {
  static final ChallengeStore instance = ChallengeStore._();

  ChallengeStore._();

  static const _key = 'tg_challenges';

  SharedPreferences? _prefs;
  bool loaded = false;

  /// id → {'p': progress, 'c': claimed}
  Map<String, Map<String, dynamic>> _state = {};

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final p = _prefs!;
    final raw = p.getString(_key);
    if (raw != null && raw.isNotEmpty) {
      try {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        _state = m.map(
          (k, v) => MapEntry(k, Map<String, dynamic>.from(v as Map)),
        );
      } catch (_) {
        _state = {};
      }
    }
    loaded = true;
    notifyListeners();
  }

  Future<void> _save() async {
    final p = _prefs;
    if (p == null) return;
    await p.setString(_key, jsonEncode(_state));
  }

  Challenge _applyState(Challenge c) {
    final s = _state[c.id];
    if (s == null) return c;
    return c.copyWith(
      progress: s['p'] as int? ?? 0,
      claimed: s['c'] as bool? ?? false,
    );
  }

  /// Today's 3 daily challenges, with saved progress applied.
  List<Challenge> daily(DateTime now) =>
      DailyChallenges.generateDaily(now).map(_applyState).toList();

  /// This week's challenge, with saved progress applied.
  Challenge weekly(DateTime now) =>
      _applyState(DailyChallenges.generateWeekly(now));

  /// How many challenges (daily + weekly) are complete but unclaimed.
  /// Useful for a red dot on the Events button.
  int unclaimedCompletedCount(DateTime now) {
    var n = 0;
    for (final c in daily(now)) {
      if (c.isComplete && !c.claimed) n++;
    }
    final w = weekly(now);
    if (w.isComplete && !w.claimed) n++;
    return n;
  }

  ChallengeKind _kindForEvent(ChallengeEvent event) {
    switch (event) {
      case ChallengeEvent.gameWon:
        return ChallengeKind.winGames;
      case ChallengeEvent.gamePlayed:
        return ChallengeKind.playGames;
      case ChallengeEvent.starCollected:
        return ChallengeKind.collectStars;
      case ChallengeEvent.wallPlaced:
        return ChallengeKind.placeWalls;
    }
  }

  /// Reports one game event (a win also counts as a played game).
  /// Call after every game and whenever a star / wall happens.
  void recordEvent(ChallengeEvent event, {int amount = 1, DateTime? now}) {
    final at = now ?? DateTime.now();
    // A win counts for the win challenges AND the played-games ones.
    final kinds = <ChallengeKind>{_kindForEvent(event)};
    if (event == ChallengeEvent.gameWon) {
      kinds.add(ChallengeKind.playGames);
    }
    var changed = false;
    for (final base in [
      ...DailyChallenges.generateDaily(at),
      DailyChallenges.generateWeekly(at),
    ]) {
      if (!kinds.contains(base.kind)) continue;
      final current = _state[base.id];
      final progress = (current?['p'] as int? ?? 0) + amount;
      _state[base.id] = {
        'p': progress,
        'c': current?['c'] as bool? ?? false,
      };
      changed = true;
    }
    if (changed) {
      _save();
      notifyListeners();
    }
  }

  /// Claims a completed challenge's reward. Returns the coins paid
  /// (0 when not complete or already claimed).
  int claim(Challenge challenge) {
    final current = _state[challenge.id];
    final progress = current?['p'] as int? ?? challenge.progress;
    final claimed = current?['c'] as bool? ?? challenge.claimed;
    if (progress < challenge.target || claimed) return 0;
    _state[challenge.id] = {'p': progress, 'c': true};
    PlayerProfile.instance.addCoins(challenge.rewardCoins);
    PlayerProfile.instance.addMail(
      'مكافأة تحدي! 🎯',
      'أكملت تحدي «${challenge.title}» وحصلت على +${challenge.rewardCoins} عملة.',
    );
    _save();
    notifyListeners();
    return challenge.rewardCoins;
  }
}

/// List widget: today's 3 challenges + the weekly challenge, each
/// with a progress bar and a claim button. Embed it in the Events
/// page (or any page).
class ChallengesList extends StatelessWidget {
  const ChallengesList({super.key});

  @override
  Widget build(BuildContext context) {
    final store = ChallengeStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final now = DateTime.now();
        final daily = store.daily(now);
        final weekly = store.weekly(now);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '🎯 تحديات اليوم',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'تتغير التحديات اليومية كل يوم. أكملها واحصل على عملات!',
              style: TextStyle(fontSize: 13, color: Colors.white70),
            ),
            const SizedBox(height: 10),
            ...daily.map((c) => _ChallengeCard(challenge: c)),
            const SizedBox(height: 16),
            const Text(
              '⭐ تحدي الأسبوع',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 10),
            _ChallengeCard(challenge: weekly),
          ],
        );
      },
    );
  }
}

class _ChallengeCard extends StatelessWidget {
  final Challenge challenge;

  const _ChallengeCard({required this.challenge});

  @override
  Widget build(BuildContext context) {
    final store = ChallengeStore.instance;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1C2B22),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: challenge.isComplete
              ? const Color(0xFFF59E0B)
              : Colors.white24,
          width: challenge.isComplete ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  challenge.title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
              Text(
                '+${challenge.rewardCoins} 🪙',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFFFACC15),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            challenge.description,
            style: const TextStyle(fontSize: 13, color: Colors.white70),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: challenge.fraction,
              minHeight: 10,
              backgroundColor: Colors.black45,
              valueColor: const AlwaysStoppedAnimation<Color>(
                Color(0xFFF59E0B),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'التقدم: ${challenge.progress} / ${challenge.target}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: challenge.isComplete && !challenge.claimed
                ? () {
                    final coins = store.claim(challenge);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('🎉 حصلت على +$coins عملة من التحدي!'),
                      ),
                    );
                  }
                : null,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFF59E0B),
              foregroundColor: Colors.black,
              disabledBackgroundColor: Colors.white24,
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
            child: Text(
              challenge.claimed
                  ? 'تمت المطالبة ✓'
                  : challenge.isComplete
                  ? 'اطلب +${challenge.rewardCoins} عملة'
                  : 'أكمل التحدي أولاً',
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }
}

