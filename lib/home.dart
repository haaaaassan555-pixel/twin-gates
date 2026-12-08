import 'package:flutter/material.dart';

import 'characters.dart';
import 'events_page.dart';
import 'friends.dart';
import 'mail_page.dart';
import 'matchmaking_page.dart';
import 'navigation.dart';
import 'profile_page.dart';
import 'profile_store.dart';
import 'settings_page.dart';
import 'shop.dart';

/// Main shell: bottom navigation between Home / Shop / Friends /
/// Profile, with a big gold Play button in the middle that opens the
/// difficulty sheet. Rebuilds whenever the profile changes so the
/// counters and stats always show the real numbers.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  void _goToTab(int index) => setState(() => _index = index);

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      HomeScreen(onGoToTab: _goToTab),
      const ShopPage(),
      // Index 2 is the Play button (opens the sheet, not a page).
      const FriendsPage(),
      const ProfilePage(),
    ];
    final pageIndex = _index >= 2 ? _index - 1 : _index;
    return ListenableBuilder(
      listenable: PlayerProfile.instance,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: const Color(0xFF0B1F14),
          body: pages[pageIndex],
          bottomNavigationBar: _BottomBar(
            index: _index,
            onTab: _goToTab,
            onPlay: () => showDifficultySheet(context),
          ),
        );
      },
    );
  }
}

class _BottomBar extends StatelessWidget {
  final int index;
  final void Function(int index) onTab;
  final VoidCallback onPlay;

  const _BottomBar({
    required this.index,
    required this.onTab,
    required this.onPlay,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF122019),
        border: Border(top: BorderSide(color: Colors.white12)),
      ),
      padding: const EdgeInsets.only(bottom: 8, top: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _NavItem(
            icon: '🏠',
            label: 'الرئيسية',
            selected: index == 0,
            onTap: () => onTab(0),
          ),
          _NavItem(
            icon: '🛍️',
            label: 'المتجر',
            selected: index == 1,
            onTap: () => onTab(1),
          ),
          // Big gold Play button in the middle.
          InkWell(
            onTap: onPlay,
            borderRadius: BorderRadius.circular(99),
            child: Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [Color(0xFFF5A623), Color(0xFFE07B39)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                border: Border.all(color: const Color(0xFFFDE68A), width: 2),
                boxShadow: const [
                  BoxShadow(color: Colors.black54, blurRadius: 10),
                ],
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.play_arrow,
                size: 34,
                color: Colors.white,
              ),
            ),
          ),
          _NavItem(
            icon: '👥',
            label: 'الأصدقاء',
            selected: index == 3,
            onTap: () => onTab(3),
          ),
          _NavItem(
            icon: '👤',
            label: 'حسابي',
            selected: index == 4,
            onTap: () => onTab(4),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final String icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(icon, style: const TextStyle(fontSize: 24)),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: selected
                    ? const Color(0xFFF59E0B)
                    : Colors.white70,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Home screen, matching the reference: forest background, player
/// header with level/XP and currency, FOX vs WOLF with a mini board,
/// Best Rank, big PLAY button, VS Computer / VS Friends, stats, and
/// Daily Reward / Shop / Events shortcuts.
class HomeScreen extends StatelessWidget {
  final void Function(int index) onGoToTab;

  const HomeScreen({super.key, required this.onGoToTab});

  void _claimDaily(BuildContext context) {
    final store = PlayerProfile.instance;
    if (store.dailyAvailable) {
      final coins = store.claimDailyReward();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('🎁 حصلت على +$coins عملة!')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('المكافأة اليومية القادمة غداً 🎁')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = PlayerProfile.instance;
    return Stack(
      children: [
        Positioned.fill(
          child: Image.asset(
            'assets/images/forest_bg.png',
            fit: BoxFit.cover,
          ),
        ),
        Positioned.fill(
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0x990B1F14),
                  Color(0x550B1F14),
                  Color(0xCC0B1F14),
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
        ),
        SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(context, store),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    _IconBadgeButton(
                      icon: Icons.mail,
                      badge: store.unreadMail,
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const MailPage(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 8),
                    _IconBadgeButton(
                      icon: Icons.settings,
                      badge: 0,
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const SettingsPage(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _buildTitleRow(store),
                const SizedBox(height: 10),
                const Center(child: _MiniBoard()),
                const SizedBox(height: 14),
                _buildRankBadge(store),
                const SizedBox(height: 16),
                _buildPlayButton(context),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _HomeButton(
                        icon: '🖥️',
                        label: 'ضد الحاسوب',
                        onTap: () => showDifficultySheet(context),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _HomeButton(
                        icon: '👥',
                        label: 'ضد الأصدقاء',
                        onTap: () => onGoToTab(3),
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Phase 8 (online foundation): opens MatchmakingPage,
                    // wired to FakeOnlineService only (no network yet).
                    Expanded(
                      child: _HomeButton(
                        icon: '🌐',
                        label: 'أونلاين',
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const MatchmakingPage(),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        icon: '🏆',
                        label: 'الانتصارات',
                        value: '${store.wins}',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatCard(
                        icon: '🎯',
                        label: 'نسبة الفوز',
                        value: '${store.winRate.toStringAsFixed(0)}%',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _HomeButton(
                        icon: '🎁',
                        label: 'المكافأة اليومية',
                        showDot: store.dailyAvailable,
                        onTap: () => _claimDaily(context),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _HomeButton(
                        icon: '🛍️',
                        label: 'المتجر',
                        onTap: () => onGoToTab(1),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _HomeButton(
                        icon: '📅',
                        label: 'الفعاليات',
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const EventsPage(),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeader(BuildContext context, PlayerProfile store) {
    return Row(
      children: [
        InkWell(
          onTap: () => onGoToTab(4),
          borderRadius: BorderRadius.circular(99),
          child: CharacterAvatar(
            character: store.selectedCharacter,
            size: 54,
            ringWidth: 3,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      store.playerName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  InkWell(
                    onTap: () => onGoToTab(4),
                    child: const Icon(
                      Icons.edit,
                      size: 15,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  Text(
                    'Lv ${store.level}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFFFACC15),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: store.xpInLevel / PlayerProfile.xpPerLevel,
                        minHeight: 7,
                        backgroundColor: Colors.black45,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          Color(0xFFF59E0B),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${store.xpInLevel} / ${PlayerProfile.xpPerLevel} XP',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Column(
          children: [
            _CurrencyChip(
              icon: '💎',
              value: '${store.gems}',
              onTap: () => onGoToTab(1),
            ),
            const SizedBox(height: 6),
            _CurrencyChip(
              icon: '🪙',
              value: '${store.coins}',
              onTap: () => onGoToTab(1),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTitleRow(PlayerProfile store) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        CharacterAvatar(
          character: store.selectedCharacter,
          size: 58,
          ringWidth: 3,
        ),
        const SizedBox(width: 10),
        const Column(
          children: [
            Text(
              'FOX vs WOLF',
              style: TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w900,
                letterSpacing: 1,
                color: Colors.white,
                shadows: [
                  Shadow(color: Colors.black87, blurRadius: 8),
                ],
              ),
            ),
            Text(
              'سباق البوّابتين',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: Color(0xFFFDE68A),
              ),
            ),
          ],
        ),
        const SizedBox(width: 10),
        CharacterAvatar(
          character: store.opponentCharacter,
          size: 58,
          ringWidth: 3,
          ringColor: Color(0xFF7DD3FC),
        ),
      ],
    );
  }

  Widget _buildRankBadge(PlayerProfile store) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xCC122019),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: const Color(0xFF7DD3FC), width: 1.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🛡️', style: TextStyle(fontSize: 22)),
            const SizedBox(width: 8),
            const Text(
              'أفضل رتبة',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Colors.white70,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              store.bestRank,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlayButton(BuildContext context) {
    return Container(
      height: 68,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFBBF24), Color(0xFFF59E0B), Color(0xFFD97706)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFFDE68A), width: 2),
        boxShadow: const [
          BoxShadow(color: Colors.black54, blurRadius: 12, offset: Offset(0, 5)),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => showDifficultySheet(context),
          child: const Center(
            child: Text(
              '▶  PLAY',
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w900,
                letterSpacing: 3,
                color: Color(0xFF451A03),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CurrencyChip extends StatelessWidget {
  final String icon;
  final String value;
  final VoidCallback onTap;

  const _CurrencyChip({
    required this.icon,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(99),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xCC122019),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: Colors.white24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(icon, style: const TextStyle(fontSize: 15)),
            const SizedBox(width: 4),
            Text(
              value,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.add_circle, size: 15, color: Color(0xFF4ADE80)),
          ],
        ),
      ),
    );
  }
}

class _IconBadgeButton extends StatelessWidget {
  final IconData icon;
  final int badge;
  final VoidCallback onTap;

  const _IconBadgeButton({
    required this.icon,
    required this.badge,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          decoration: BoxDecoration(
            color: const Color(0xCC122019),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white24),
          ),
          child: IconButton(
            onPressed: onTap,
            icon: Icon(icon, color: Colors.white),
          ),
        ),
        if (badge > 0)
          Positioned(
            top: -2,
            right: -2,
            child: Container(
              padding: const EdgeInsets.all(5),
              decoration: const BoxDecoration(
                color: Colors.red,
                shape: BoxShape.circle,
              ),
              child: Text(
                '$badge',
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _HomeButton extends StatelessWidget {
  final String icon;
  final String label;
  final bool showDot;
  final VoidCallback onTap;

  const _HomeButton({
    required this.icon,
    required this.label,
    this.showDot = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        FilledButton(
          onPressed: onTap,
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xCC122019),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 13),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: Colors.white24),
            ),
          ),
          child: Text(
            '$icon $label',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
          ),
        ),
        if (showDot)
          const Positioned(
            top: -4,
            right: -4,
            child: CircleAvatar(radius: 6, backgroundColor: Colors.red),
          ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String icon;
  final String label;
  final String value;

  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xCC122019),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        children: [
          Text(icon, style: const TextStyle(fontSize: 26)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Colors.white70,
                  ),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Small static 7x7 preview of the board (no interaction): grass and
/// stone tiles, stars, gates, the two pawns and the centre wall.
class _MiniBoard extends StatelessWidget {
  const _MiniBoard();

  @override
  Widget build(BuildContext context) {
    const size = 7;
    const cell = 24.0;
    const stars = [
      (1, 1),
      (1, 5),
      (5, 1),
      (5, 5),
    ];
    const gates = [(3, 0), (3, 6)];
    return Container(
      width: size * cell + 8,
      height: size * cell + 8,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFF5E3A17),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF8B5A2B), width: 3),
        boxShadow: const [
          BoxShadow(color: Colors.black54, blurRadius: 10, offset: Offset(0, 4)),
        ],
      ),
      child: Stack(
        children: [
          GridView.builder(
            physics: const NeverScrollableScrollPhysics(),
            itemCount: size * size,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: size,
              mainAxisSpacing: 1,
              crossAxisSpacing: 1,
            ),
            itemBuilder: (context, index) {
              final r = index ~/ size;
              final c = index % size;
              final isStone = r == 0 || r == 6;
              final isStar = stars.contains((r, c));
              final isGate = gates.contains((r, c));
              final isFox = r == 6 && c == 3;
              final isWolf = r == 0 && c == 3;
              final color = isStone
                  ? const Color(0xFF82888F)
                  : (r + c).isEven
                  ? const Color(0xFF5D9244)
                  : const Color(0xFF4A7A34);
              return Container(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(3),
                ),
                alignment: Alignment.center,
                child: isStar
                    ? const Text('⭐', style: TextStyle(fontSize: 11))
                    : isGate
                    ? Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF0F172A),
                          border: Border.all(
                            color: const Color(0xFF22D3EE),
                            width: 2,
                          ),
                        ),
                      )
                    : isFox
                    ? const Text('🦊', style: TextStyle(fontSize: 16))
                    : isWolf
                    ? const Text('🐺', style: TextStyle(fontSize: 16))
                    : null,
              );
            },
          ),
          // The pre-placed centre wall, between rows 3 and 4.
          Positioned(
            left: 3 * cell - 2,
            top: 4 * cell - 3,
            width: cell * 2 + 4,
            height: 6,
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF8B5A2B),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
