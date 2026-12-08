import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'characters.dart';

/// One inbox message. Stored as JSON in SharedPreferences.
class MailItem {
  final String title;
  final String body;
  final String date;
  final bool read;

  const MailItem({
    required this.title,
    required this.body,
    required this.date,
    this.read = false,
  });

  Map<String, dynamic> toJson() => {
    't': title,
    'b': body,
    'd': date,
    'r': read,
  };

  factory MailItem.fromJson(Map<String, dynamic> json) => MailItem(
    title: json['t'] as String? ?? '',
    body: json['b'] as String? ?? '',
    date: json['d'] as String? ?? '',
    read: json['r'] as bool? ?? false,
  );

  MailItem copyWith({bool? read}) => MailItem(
    title: title,
    body: body,
    date: date,
    read: read ?? this.read,
  );
}

/// What a finished game earned, returned so the result screen can
/// show it.
class GameReward {
  final int coins;
  final int xp;
  final bool leveledUp;
  final int newLevel;

  const GameReward({
    required this.coins,
    required this.xp,
    required this.leveledUp,
    required this.newLevel,
  });
}

/// The player's persistent profile: economy, progression, characters,
/// friends, mail, daily reward, weekly event and settings. A single
/// ChangeNotifier singleton; pages listen to it with ListenableBuilder.
class PlayerProfile extends ChangeNotifier {
  static final PlayerProfile instance = PlayerProfile._();

  PlayerProfile._();

  static const _prefix = 'tg_';

  SharedPreferences? _prefs;
  bool loaded = false;

  String playerName = 'لاعب';
  int coins = 0;
  int gems = 0;
  int xp = 0;
  int games = 0;
  int wins = 0;
  String selectedCharacterId = 'fox';
  Set<String> ownedCharacterIds = {'fox'};
  List<String> friends = [];
  List<MailItem> mail = [];
  String lastDailyClaim = '';
  int eventWins = 0;
  bool eventClaimed = false;
  String eventWeek = '';
  bool soundOn = true;
  bool vibrationOn = true;

  // --- Derived values -------------------------------------------------

  int get level => xp ~/ 100 + 1;
  int get xpInLevel => xp % 100;
  static const int xpPerLevel = 100;

  double get winRate => games == 0 ? 0 : wins / games * 100;

  GameCharacter get selectedCharacter =>
      characterById(selectedCharacterId);

  GameCharacter get opponentCharacter => characterById('wolf');

  int get unreadMail => mail.where((m) => !m.read).length;

  /// Best Rank from total wins: 0–9 برونزي، 10–29 فضي، 30–59 ذهبي،
  /// 60–99 بلاتيني، 100+ ماسي. Tier I/II/III by progress inside the rank.
  String get bestRank {
    final (String name, int min, int max) rank = wins < 10
        ? ('برونزي', 0, 9)
        : wins < 30
        ? ('فضي', 10, 29)
        : wins < 60
        ? ('ذهبي', 30, 59)
        : wins < 100
        ? ('بلاتيني', 60, 99)
        : ('ماسي', 100, 100);
    if (rank.$1 == 'ماسي') return 'ماسي I';
    final progress = (wins - rank.$2) / (rank.$3 - rank.$2 + 1);
    final tier = progress >= 2 / 3
        ? 'I'
        : progress >= 1 / 3
        ? 'II'
        : 'III';
    return '${rank.$1} $tier';
  }

  bool get dailyAvailable {
    final today = _dateKey(DateTime.now());
    return lastDailyClaim != today;
  }

  String get dailyHint {
    if (dailyAvailable) return 'المكافأة اليومية جاهزة!';
    return 'المكافأة القادمة غداً';
  }

  bool get eventComplete => eventWins >= 3;

  static const int eventGoal = 3;
  static const int eventRewardCoins = 300;
  static const int dailyRewardCoins = 100;
  static const int winCoins = 100;
  static const int winXp = 50;
  static const int starCoins = 10;

  // --- Loading / saving ------------------------------------------------

  static String _dateKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String _weekKey(DateTime now) {
    final monday = now.subtract(Duration(days: now.weekday - 1));
    return _dateKey(monday);
  }

  Future<void> load() async {
    _prefs ??= await SharedPreferences.getInstance();
    final p = _prefs!;
    playerName = p.getString('${_prefix}name') ?? 'لاعب';
    coins = p.getInt('${_prefix}coins') ?? 0;
    gems = p.getInt('${_prefix}gems') ?? 0;
    xp = p.getInt('${_prefix}xp') ?? 0;
    games = p.getInt('${_prefix}games') ?? 0;
    wins = p.getInt('${_prefix}wins') ?? 0;
    selectedCharacterId = p.getString('${_prefix}character') ?? 'fox';
    ownedCharacterIds = p
        .getStringList('${_prefix}owned')
        ?.toSet()
        .cast<String>()
        .toSet() ??
        {'fox'};
    friends = p.getStringList('${_prefix}friends') ?? [];
    final mailRaw = p.getString('${_prefix}mail');
    if (mailRaw != null && mailRaw.isNotEmpty) {
      try {
        mail = (jsonDecode(mailRaw) as List)
            .map((e) => MailItem.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {
        mail = [];
      }
    }
    lastDailyClaim = p.getString('${_prefix}daily') ?? '';
    eventWins = p.getInt('${_prefix}eventWins') ?? 0;
    eventClaimed = p.getBool('${_prefix}eventClaimed') ?? false;
    eventWeek = p.getString('${_prefix}eventWeek') ?? '';
    soundOn = p.getBool('${_prefix}sound') ?? true;
    vibrationOn = p.getBool('${_prefix}vibration') ?? true;

    // New week → reset the weekly event.
    final week = _weekKey(DateTime.now());
    if (eventWeek != week) {
      eventWeek = week;
      eventWins = 0;
      eventClaimed = false;
    }
    // First launch → welcome mail.
    if (mail.isEmpty) {
      mail = [
        MailItem(
          title: 'مرحباً بك في سباق البوّابتين!',
          body:
              'أهلاً بك! العب مباريات واجمع النجوم والعملات، وافتح شخصيات جديدة من المتجر. بالتوفيق!',
          date: _dateKey(DateTime.now()),
        ),
      ];
    }
    loaded = true;
    await _save();
    notifyListeners();
  }

  Future<void> _save() async {
    final p = _prefs;
    if (p == null) return;
    await p.setString('${_prefix}name', playerName);
    await p.setInt('${_prefix}coins', coins);
    await p.setInt('${_prefix}gems', gems);
    await p.setInt('${_prefix}xp', xp);
    await p.setInt('${_prefix}games', games);
    await p.setInt('${_prefix}wins', wins);
    await p.setString('${_prefix}character', selectedCharacterId);
    await p.setStringList('${_prefix}owned', ownedCharacterIds.toList());
    await p.setStringList('${_prefix}friends', friends);
    await p.setString(
      '${_prefix}mail',
      jsonEncode(mail.map((m) => m.toJson()).toList()),
    );
    await p.setString('${_prefix}daily', lastDailyClaim);
    await p.setInt('${_prefix}eventWins', eventWins);
    await p.setBool('${_prefix}eventClaimed', eventClaimed);
    await p.setString('${_prefix}eventWeek', eventWeek);
    await p.setBool('${_prefix}sound', soundOn);
    await p.setBool('${_prefix}vibration', vibrationOn);
  }

  void _changed() {
    _save();
    notifyListeners();
  }

  // --- Economy / progression -------------------------------------------

  void addCoins(int amount) {
    coins += amount;
    _changed();
  }

  /// Adds XP; returns true when the player reached a new level.
  bool addXp(int amount) {
    final before = level;
    xp += amount;
    final leveledUp = level > before;
    if (leveledUp) {
      addMail(
        'مستوى جديد! 🎉',
        'وصلت إلى المستوى $level. استمر في اللعب واجمع المزيد من العملات!',
      );
    }
    _changed();
    return leveledUp;
  }

  /// Records a finished game and applies the rewards.
  /// [starCoinsCollected] counts the +10-coin stars the player took.
  GameReward recordGame({required bool won, int starCoinsCollected = 0}) {
    games++;
    var coinsEarned = starCoinsCollected;
    var xpEarned = 0;
    var leveledUp = false;
    if (won) {
      wins++;
      coinsEarned += winCoins;
      xpEarned += winXp;
      if (!eventClaimed) eventWins++;
      leveledUp = addXp(xpEarned);
      coins += coinsEarned;
      addMail(
        'مكافأة الفوز! 🏆',
        'فزت بمباراة وحصلت على +$coinsEarned عملة و+$xpEarned نقاط خبرة.',
      );
    } else {
      coins += coinsEarned;
    }
    _changed();
    return GameReward(
      coins: coinsEarned,
      xp: xpEarned,
      leveledUp: leveledUp,
      newLevel: level,
    );
  }

  /// Claims the daily reward. Returns the coins given (0 if not available).
  int claimDailyReward() {
    if (!dailyAvailable) return 0;
    lastDailyClaim = _dateKey(DateTime.now());
    coins += dailyRewardCoins;
    addMail(
      'المكافأة اليومية 🎁',
      'حصلت على +$dailyRewardCoins عملة من المكافأة اليومية. عُد غداً لمكافأة جديدة!',
    );
    _changed();
    return dailyRewardCoins;
  }

  /// Claims the weekly event reward. Returns the coins given (0 if not ready).
  int claimEventReward() {
    if (!eventComplete || eventClaimed) return 0;
    eventClaimed = true;
    coins += eventRewardCoins;
    addMail(
      'تحدي الأسبوع مكتمل! ⭐',
      'أكملت تحدي الأسبوع وحصلت على +$eventRewardCoins عملة. أحسنت!',
    );
    _changed();
    return eventRewardCoins;
  }

  // --- Characters / shop ------------------------------------------------

  bool get canAffordSelected => true;

  bool isOwned(GameCharacter c) => ownedCharacterIds.contains(c.id);

  bool isSelected(GameCharacter c) => selectedCharacterId == c.id;

  /// Buys a locked character. Returns false when coins are not enough.
  bool buyCharacter(GameCharacter c) {
    if (isOwned(c)) {
      selectCharacter(c);
      return true;
    }
    if (coins < c.price) return false;
    coins -= c.price;
    ownedCharacterIds.add(c.id);
    selectedCharacterId = c.id;
    addMail(
      'شخصية جديدة! 🎭',
      'اشتريت شخصية ${c.arabicName} وأصبحت تلعب بها الآن.',
    );
    _changed();
    return true;
  }

  void selectCharacter(GameCharacter c) {
    if (!isOwned(c)) return;
    selectedCharacterId = c.id;
    _changed();
  }

  // --- Friends ----------------------------------------------------------

  bool addFriend(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || friends.contains(trimmed)) return false;
    friends.add(trimmed);
    _changed();
    return true;
  }

  void removeFriend(String name) {
    friends.remove(name);
    _changed();
  }

  // --- Profile / settings ------------------------------------------------

  void updateName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    playerName = trimmed;
    _changed();
  }

  void setSound(bool value) {
    soundOn = value;
    _changed();
  }

  void setVibration(bool value) {
    vibrationOn = value;
    _changed();
  }

  void addMail(String title, String body) {
    mail.insert(
      0,
      MailItem(title: title, body: body, date: _dateKey(DateTime.now())),
    );
    _changed();
  }

  void markMailRead() {
    var changed = false;
    mail = mail.map((m) {
      if (!m.read) {
        changed = true;
        return m.copyWith(read: true);
      }
      return m;
    }).toList();
    if (changed) _changed();
  }

  Future<void> resetAll() async {
    playerName = 'لاعب';
    coins = 0;
    gems = 0;
    xp = 0;
    games = 0;
    wins = 0;
    selectedCharacterId = 'fox';
    ownedCharacterIds = {'fox'};
    friends = [];
    lastDailyClaim = '';
    eventWins = 0;
    eventClaimed = false;
    eventWeek = _weekKey(DateTime.now());
    soundOn = true;
    vibrationOn = true;
    mail = [
      MailItem(
        title: 'مرحباً بك في سباق البوّابتين!',
        body:
            'أهلاً بك! العب مباريات واجمع النجوم والعملات، وافتح شخصيات جديدة من المتجر. بالتوفيق!',
        date: _dateKey(DateTime.now()),
      ),
    ];
    await _save();
    notifyListeners();
  }
}
