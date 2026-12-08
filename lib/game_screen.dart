import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'achievements.dart';
import 'challenges.dart';
import 'characters.dart';
import 'game_logic.dart';
import 'game_sounds.dart';
import 'leaderboard.dart';
import 'profile_store.dart';
import 'result_screen.dart';

/// The play screen (dark design v1.1): 7x7 board, fox vs wolf,
/// barriers / stars / gates, 90-second turn timer, in-device chat.
class _ChatMessage {
  final Player sender;
  final String text;
  const _ChatMessage({required this.sender, required this.text});
}

class GameScreen extends StatefulWidget {
  final bool vsAi;
  final int difficulty;

  /// Name shown for the opponent: the wolf, or a friend's name in
  /// two-player mode on the same device.
  final String? opponentName;

  const GameScreen({
    super.key,
    required this.vsAi,
    this.difficulty = 1,
    this.opponentName,
  });

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  TwinGatesGame game = TwinGatesGame();
  bool wallMode = false;
  bool horizontal = true;
  // Wall chosen by tapping a cell in wall mode, shown as a ghost
  // preview until the player confirms it. Nothing is placed on tap.
  Wall? pendingWall;
  // Wall the player just tapped that is illegal here: shown in red
  // exactly at that spot, with the reason in the wall-mode bar.
  Wall? rejectedWall;
  bool aiThinking = false;
  Timer? aiTimer;
  // Set once the result screen has been shown for this game.
  bool _resultShown = false;
  // Stars the profile player collected this game (+10 coins each).
  int _starsCollected = 0;
  // Counters for achievements (Phases 9-12): the player's own moves
  // and walls placed this game.
  int _playerMoves = 0;
  int _wallsPlaced = 0;
  Timer? _turnTimer;
  int secondsLeft = 90;
  final List<_ChatMessage> _chatMessages = [];

  bool get humanTurn =>
      !widget.vsAi || game.turn == Player.teal || game.winner != null;

  /// Name shown for the opponent (the wolf, or a friend in 2-player).
  String get _opponentName => widget.opponentName ?? 'الذئب';

  /// Haptics, gated by the vibration setting (Settings page).
  void _buzz() {
    if (PlayerProfile.instance.vibrationOn) {
      HapticFeedback.selectionClick();
    }
  }

  void _buzzHeavy() {
    if (PlayerProfile.instance.vibrationOn) {
      HapticFeedback.heavyImpact();
    }
  }

  /// When the game ends, record it (games, wins, coins, XP, weekly
  /// event) and, after a short pause so the winning move is visible,
  /// show the result screen.
  void _maybeShowResult() {
    if (game.winner == null || _resultShown) return;
    _resultShown = true;
    _turnTimer?.cancel();
    // Win / lose fanfare.
    if (game.winner == Player.teal) {
      GameSounds.instance.win();
    } else {
      GameSounds.instance.lose();
    }
    final won = game.winner == Player.teal;
    final reward = PlayerProfile.instance.recordGame(
      won: won,
      starCoinsCollected: _starsCollected * PlayerProfile.starCoins,
    );
    // Offline achievements / challenges / weekly stats (Phases 9-12).
    AchievementsStore.instance.recordGameResult(
      won: won,
      difficulty: widget.difficulty,
      starsInGame: _starsCollected,
      moves: _playerMoves,
      wallsPlaced: _wallsPlaced,
    );
    ChallengeStore.instance.recordEvent(
      won ? ChallengeEvent.gameWon : ChallengeEvent.gamePlayed,
    );
    WeeklyStatsStore.instance.recordGame(won: won);
    Future.delayed(const Duration(milliseconds: 1100), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ResultScreen(
            won: won,
            vsAi: widget.vsAi,
            difficulty: widget.difficulty,
            opponentName: _opponentName,
            coinsEarned: reward.coins,
            xpEarned: reward.xp,
            leveledUp: reward.leveledUp,
            newLevel: reward.newLevel,
          ),
        ),
      );
    });
  }

  @override
  void initState() {
    super.initState();
    _restartTurnTimer();
  }

  @override
  void dispose() {
    aiTimer?.cancel();
    _turnTimer?.cancel();
    super.dispose();
  }

  /// Restarts the 90-second turn timer (called after every action
  /// and whenever the turn changes).
  void _restartTurnTimer() {
    _turnTimer?.cancel();
    secondsLeft = 90;
    _turnTimer = Timer.periodic(const Duration(seconds: 1), _onTimerTick);
  }

  void _onTimerTick(Timer timer) {
    if (!mounted) return;
    if (game.winner != null) {
      timer.cancel();
      return;
    }
    // Never time out while the wolf is thinking.
    if (aiThinking) return;
    if (secondsLeft > 1) {
      setState(() => secondsLeft--);
    } else {
      setState(() {
        game.passTurn();
        wallMode = false;
        pendingWall = null;
        rejectedWall = null;
      });
      _restartTurnTimer();
      _buzzHeavy();
      _scheduleAi();
    }
  }

  void _scheduleAi() {
    if (!widget.vsAi || game.winner != null || game.turn != Player.gold) {
      return;
    }
    setState(() => aiThinking = true);
    aiTimer = Timer(const Duration(milliseconds: 650), () {
      if (!mounted) return;
      final action = game.chooseAiAction(difficulty: widget.difficulty);
      final starsBefore = game.stars.length;
      final gatesBefore = game.gates.length;
      setState(() {
        if (action != null) game.applyAction(action);
        aiThinking = false;
      });
      if (action != null) {
        if (game.stars.length < starsBefore) {
          GameSounds.instance.star();
        } else if (game.gates.length < gatesBefore) {
          GameSounds.instance.gate();
        } else if (action.wall != null) {
          GameSounds.instance.wall();
        } else {
          GameSounds.instance.move();
        }
      }
      _restartTurnTimer();
      _buzz();
      _maybeShowResult();
    });
  }

  void _reset() {
    aiTimer?.cancel();
    setState(() {
      game = TwinGatesGame();
      wallMode = false;
      horizontal = true;
      pendingWall = null;
      rejectedWall = null;
      aiThinking = false;
      _resultShown = false;
      _starsCollected = 0;
      _playerMoves = 0;
      _wallsPlaced = 0;
      _chatMessages.clear();
    });
    _restartTurnTimer();
  }

  void _afterHumanAction() {
    setState(() {
      wallMode = false;
      pendingWall = null;
      rejectedWall = null;
    });
    _restartTurnTimer();
    _scheduleAi();
  }

  /// In wall mode, tapping a cell selects the wall anchored at that
  /// cell and shows a live preview exactly where it will land:
  /// green when the spot is legal, red with the reason when it is
  /// not. Tapping the same highlighted slot a second time confirms
  /// and places the wall. Nothing is placed on the first tap.
  void _tapCell(Pos pos) {
    if (!humanTurn || aiThinking || game.winner != null) return;
    if (wallMode) {
      final candidate = Wall(pos.r, pos.c, horizontal);
      // Second tap on the same highlighted slot = confirm.
      if (pendingWall == candidate) {
        _confirmWall();
        return;
      }
      final error = game.wallError(candidate);
      // A wall anchored in the last row / column would be drawn
      // outside the board, so for those taps show only the reason.
      final inRange =
          pos.r <= TwinGatesGame.size - 2 &&
          pos.c <= TwinGatesGame.size - 2;
      setState(() {
        if (error == null) {
          pendingWall = candidate;
          rejectedWall = null;
          game.message = '';
        } else {
          pendingWall = null;
          rejectedWall = inRange ? candidate : null;
          game.message = error;
        }
      });
      if (error == null) {
        GameSounds.instance.tap();
      } else {
        GameSounds.instance.invalid();
      }
      _buzz();
      return;
    }
    final starsBefore = game.stars.length;
    final gatesBefore = game.gates.length;
    final wasTeal = game.turn == Player.teal;
    var success = false;
    setState(() {
      success = game.applyMove(pos);
    });
    if (success) {
      if (wasTeal) _playerMoves++;
      // A star taken by the profile player pays +10 coins at once.
      if (wasTeal && game.stars.length < starsBefore) {
        _starsCollected++;
        PlayerProfile.instance.addCoins(PlayerProfile.starCoins);
        ChallengeStore.instance.recordEvent(ChallengeEvent.starCollected);
      }
      if (game.stars.length < starsBefore) {
        GameSounds.instance.star();
      } else if (game.gates.length < gatesBefore) {
        GameSounds.instance.gate();
      } else {
        GameSounds.instance.move();
      }
      _buzz();
      _afterHumanAction();
      _maybeShowResult();
    } else {
      GameSounds.instance.invalid();
      _buzzHeavy();
    }
  }

  void _confirmWall() {
    final wall = pendingWall;
    if (wall == null) return;
    var success = false;
    setState(() {
      success = game.applyWall(wall);
      pendingWall = null;
    });
    if (success) {
      // _confirmWall is only ever called from the human UI.
      _wallsPlaced++;
      ChallengeStore.instance.recordEvent(ChallengeEvent.wallPlaced);
      GameSounds.instance.wall();
      _buzz();
      _afterHumanAction();
    } else {
      GameSounds.instance.invalid();
      _buzzHeavy();
    }
  }

  void _cancelWall() {
    setState(() {
      pendingWall = null;
      rejectedWall = null;
    });
  }

  /// Switches the wall orientation. Keeps the last used orientation
  /// as the default next time wall mode opens, and clears any
  /// preview made for the other direction.
  void _setOrientation(bool value) {
    if (horizontal == value) return;
    setState(() {
      horizontal = value;
      pendingWall = null;
      rejectedWall = null;
      game.message = '';
    });
  }

  void _sendChat(String text, Player sender) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    setState(
      () => _chatMessages.add(_ChatMessage(sender: sender, text: trimmed)),
    );
    _buzz();
  }

  void _openChat() {
    final sender = widget.vsAi ? Player.teal : game.turn;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF122019),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
          ),
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * 0.62,
            child: _ChatPanel(
              initialMessages: List<_ChatMessage>.of(_chatMessages),
              vsAi: widget.vsAi,
              currentSender: sender,
              onSend: _sendChat,
            ),
          ),
        ),
      ),
    );
  }

  String _timerText() {
    final m = (secondsLeft ~/ 60).toString().padLeft(2, '0');
    final s = (secondsLeft % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _hintText() {
    if (game.winner != null) return 'انتهت اللعبة';
    if (aiThinking) return 'الذئب يفكّر…';
    if (pendingWall != null) {
      return 'الحاجز جاهز — اضغط ✓ تأكيد أو اضغط نفس المكان مرة أخرى';
    }
    if (wallMode) {
      return horizontal
          ? 'وضع الحاجز الأفقي: اضغط على علامة ذهبية'
          : 'وضع الحاجز العمودي: اضغط على علامة ذهبية';
    }
    return 'المس مربع مضيء للتحرك';
  }

  /// All walls of the current orientation that the current player can
  /// legally place right now. Used for the gold slot markers on the
  /// grooves and for the anchor-cell highlights, so the player sees
  /// every legal spot before tapping.
  Set<Wall> _legalWalls() {
    if (!wallMode || game.winner != null) return const <Wall>{};
    final walls = <Wall>{};
    for (var r = 0; r < TwinGatesGame.size - 1; r++) {
      for (var c = 0; c < TwinGatesGame.size - 1; c++) {
        final wall = Wall(r, c, horizontal);
        if (game.wallError(wall) == null) walls.add(wall);
      }
    }
    return walls;
  }

  /// Pixel rectangle of a wall on the board, in the Stack's
  /// coordinates. Used identically for placed walls, gold slot
  /// markers and the green/red preview, so a wall always lands
  /// exactly where the player saw it — no off-by-one between the
  /// tapped groove and the drawn wall. (Checked against
  /// [TwinGatesGame.blocked]: a horizontal wall (r, c) sits on the
  /// groove below row r spanning columns c..c+1; a vertical wall
  /// (r, c) sits on the groove right of column c spanning rows
  /// r..r+1. The drawing below matches that exactly.)
  ({double left, double top, double width, double height}) _wallGeometry(
    Wall wall,
    double cell,
  ) {
    if (wall.horizontal) {
      return (
        left: wall.c * cell + 3,
        top: (wall.r + 1) * cell - 4,
        width: cell * 2 - 6,
        height: 8,
      );
    }
    return (
      left: (wall.c + 1) * cell - 4,
      top: wall.r * cell + 3,
      width: 8,
      height: cell * 2 - 6,
    );
  }

  /// A wall-shaped bar on the board at the wall's exact position.
  /// New walls grow in with a quick scale animation so placement
  /// feels physical instead of appearing instantly.
  Widget _wallBar(Wall wall, double cell, Decoration decoration) {
    final g = _wallGeometry(wall, cell);
    return Positioned(
      left: g.left,
      top: g.top,
      width: g.width,
      height: g.height,
      child: IgnorePointer(
        child: TweenAnimationBuilder<double>(
          key: ValueKey(wall),
          tween: Tween(begin: 0.2, end: 1.0),
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutBack,
          builder: (context, scale, child) => Transform.scale(
            scale: scale,
            alignment: wall.horizontal
                ? Alignment.centerLeft
                : Alignment.topCenter,
            child: child,
          ),
          child: DecoratedBox(decoration: decoration),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final legal = wallMode || game.winner != null
        ? const <Pos>[]
        : game.legalMoves();
    final legalWalls = _legalWalls();
    final wallAnchors = legalWalls.map((w) => Pos(w.r, w.c)).toSet();

    return Scaffold(
      backgroundColor: const Color(0xFF0B1F14),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildTopBar(),
              const SizedBox(height: 10),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  children: [
                    Expanded(
                      child: _PlayerCard(
                        player: Player.teal,
                        game: game,
                        displayName: 'أنت',
                        character:
                            PlayerProfile.instance.selectedCharacter,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const _VsBadge(),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _PlayerCard(
                        player: Player.gold,
                        game: game,
                        displayName: _opponentName,
                        character:
                            PlayerProfile.instance.opponentCharacter,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          // The container has 4px padding on each side,
                          // so the board area inside it is maxWidth - 8.
                          // Using maxWidth directly shifted every wall
                          // a little to the right / down, so walls did
                          // not sit on the grooves between squares.
                          final cell =
                              (constraints.maxWidth - 8) /
                              TwinGatesGame.size;
                          return Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFF5E3A17),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0xFF8B5A2B),
                                width: 4,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Colors.black54,
                                  blurRadius: 16,
                                  offset: Offset(0, 6),
                                ),
                              ],
                            ),
                            padding: const EdgeInsets.all(4),
                            child: Stack(
                              children: [
                                GridView.builder(
                                  physics:
                                      const NeverScrollableScrollPhysics(),
                                  itemCount: 49,
                                  gridDelegate:
                                      const SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: TwinGatesGame.size,
                                      ),
                                  itemBuilder: (context, index) {
                                    final pos = Pos(index ~/ 7, index % 7);
                                    return _BoardCell(
                                      pos: pos,
                                      game: game,
                                      highlighted: legal.contains(pos) ||
                                          wallAnchors.contains(pos),
                                      onTap: () => _tapCell(pos),
                                    );
                                  },
                                ),
                                for (final wall in game.walls)
                                  _wallBar(
                                    wall,
                                    cell,
                                    BoxDecoration(
                                      color: const Color(0xFF8B5A2B),
                                      borderRadius: BorderRadius.circular(99),
                                      border: Border.all(
                                        color: const Color(0xFF5E3A17),
                                      ),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Colors.black45,
                                          blurRadius: 4,
                                          offset: Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                  ),
                                // Gold slot markers: every groove where
                                // a wall of the current orientation can
                                // legally go, shown while choosing a
                                // wall, so the player sees exactly
                                // where a barrier can be placed.
                                if (wallMode)
                                  for (final wall in legalWalls)
                                    _wallBar(
                                      wall,
                                      cell,
                                      BoxDecoration(
                                        color: const Color(
                                          0xFFF59E0B,
                                        ).withValues(alpha: 0.55),
                                        borderRadius: BorderRadius.circular(
                                          99,
                                        ),
                                        border: Border.all(
                                          color: const Color(0xFFFDE68A),
                                          width: 1.5,
                                        ),
                                        boxShadow: const [
                                          BoxShadow(
                                            color: Color(0x99F59E0B),
                                            blurRadius: 8,
                                          ),
                                        ],
                                      ),
                                    ),
                                // Live preview exactly where the wall
                                // will land: green when the spot is
                                // legal, red with the reason when not.
                                if (pendingWall != null)
                                  _wallBar(
                                    pendingWall!,
                                    cell,
                                    BoxDecoration(
                                      color: const Color(
                                        0xFF22C55E,
                                      ).withValues(alpha: 0.9),
                                      borderRadius: BorderRadius.circular(99),
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 2,
                                      ),
                                    ),
                                  ),
                                if (rejectedWall != null)
                                  _wallBar(
                                    rejectedWall!,
                                    cell,
                                    BoxDecoration(
                                      color: const Color(
                                        0xFFEF4444,
                                      ).withValues(alpha: 0.85),
                                      borderRadius: BorderRadius.circular(99),
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 2,
                                      ),
                                    ),
                                  ),
                                // Win / lose celebration, shown during
                                // the 1100ms pause before the result
                                // screen: winner pawn scales up with a
                                // gold star burst and confetti dots,
                                // loser pawn shrinks and fades.
                                if (game.winner != null)
                                  _CelebrationOverlay(
                                    winnerCharacter:
                                        game.winner == Player.teal
                                        ? PlayerProfile
                                              .instance
                                              .selectedCharacter
                                        : PlayerProfile
                                              .instance
                                              .opponentCharacter,
                                    loserCharacter:
                                        game.winner == Player.teal
                                        ? PlayerProfile
                                              .instance
                                              .opponentCharacter
                                        : PlayerProfile
                                              .instance
                                              .selectedCharacter,
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
              // Wall-mode bar, directly under the board: a small
              // أفقي / عمودي toggle next to big confirm / cancel
              // buttons. The confirm button appears once a wall is
              // previewed; before that the bar shows where to tap.
              if (wallMode) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    _OrientationToggle(
                      horizontal: horizontal,
                      onChanged: _setOrientation,
                    ),
                    const SizedBox(width: 8),
                    if (pendingWall != null) ...[
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _confirmWall,
                          icon: const Icon(Icons.check),
                          label: const Text(
                            '✓ تأكيد الحاجز',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF16A34A),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        onPressed: _cancelWall,
                        icon: const Icon(Icons.close),
                        label: const Text(
                          '✕ إلغاء',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF991B1B),
                          padding: const EdgeInsets.symmetric(
                            vertical: 14,
                            horizontal: 14,
                          ),
                        ),
                      ),
                    ] else
                      Expanded(
                        child: Text(
                          rejectedWall != null
                              ? game.message
                              : 'اضغط على علامة ذهبية لوضع الحاجز',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: rejectedWall != null
                                ? const Color(0xFFFCA5A5)
                                : Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black45,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    _hintText(),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: _buildWallButton()),
                  const SizedBox(width: 12),
                  Expanded(child: _buildChatButton()),
                ],
              ),
              const SizedBox(height: 10),
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _PointsChip(icon: '⭐', label: '+10 نقاط للنجمة'),
                  SizedBox(width: 10),
                  _PointsChip(icon: '🌀', label: '+5 للبوابة'),
                ],
              ),
              // In wall mode the reason is already shown in the
              // wall-mode bar right under the board, so it is not
              // repeated here.
              if (game.message.isNotEmpty && !wallMode)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    game.message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    final lowTime = secondsLeft <= 10 && game.winner == null;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFF3A444E),
            Color(0xFF1E242B),
            Color(0xFF3A444E),
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: PlayerProfile.instance.soundOn
                ? 'كتم الصوت'
                : 'تشغيل الصوت',
            onPressed: () {
              final store = PlayerProfile.instance;
              store.setSound(!store.soundOn);
              // Sync the background music with the sound toggle.
              GameSounds.instance.setMusicEnabled(store.soundOn);
              setState(() {});
            },
            icon: Icon(
              PlayerProfile.instance.soundOn
                  ? Icons.volume_up
                  : Icons.volume_off,
              color: Colors.white,
            ),
          ),
          Expanded(
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(
                    color: lowTime ? Colors.redAccent : Colors.white24,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.timer_outlined,
                      size: 18,
                      color: lowTime ? Colors.redAccent : Colors.white,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _timerText(),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: lowTime ? Colors.redAccent : Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'إعادة اللعب',
            onPressed: _reset,
            icon: const Icon(Icons.refresh, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _buildWallButton() {
    final count = game.wallsOf(game.turn);
    final canInteract = humanTurn && !aiThinking && game.winner == null;
    return FilledButton(
      onPressed: canInteract
          ? () {
              if (count <= 0) {
                // No walls left: say so instead of silently doing
                // nothing (the button stays tappable on purpose).
                setState(() => game.message = 'ما بقاوش عندك حواجز');
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('ما بقاوش عندك حواجز — حرّك الشخصية'),
                    duration: Duration(seconds: 2),
                  ),
                );
                _buzzHeavy();
                return;
              }
              setState(() {
                wallMode = !wallMode;
                pendingWall = null;
                rejectedWall = null;
              });
            }
          : null,
      style: FilledButton.styleFrom(
        backgroundColor: wallMode
            ? const Color(0xFFF59E0B)
            : const Color(0xFF1C2B22),
        foregroundColor: Colors.white,
        disabledBackgroundColor: const Color(0xFF1C2B22),
        padding: const EdgeInsets.symmetric(vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: wallMode
                ? const Color(0xFFFDE68A)
                : Colors.white24,
            width: wallMode ? 2 : 1,
          ),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const _FenceGlyph(),
          const SizedBox(width: 8),
          const Text(
            'حاجز',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: count == 0
                  ? const Color(0xFF991B1B)
                  : Colors.black45,
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              '$count',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChatButton() {
    return FilledButton(
      onPressed: _openChat,
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFF1C2B22),
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Colors.white24),
        ),
      ),
      // No icon here: the chat-bubble icon rendered as a faint empty
      // green square on this dark button, which looked like a stray
      // meaningless box next to the label.
      child: const Text(
        'دردشة 😊',
        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
      ),
    );
  }
}

/// Compact أفقي / عمودي toggle shown next to the confirm bar while
/// choosing a wall. The selected side is highlighted gold; the
/// choice is kept as the default next time wall mode opens.
class _OrientationToggle extends StatelessWidget {
  final bool horizontal;
  final void Function(bool value) onChanged;

  const _OrientationToggle({
    required this.horizontal,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1C2B22),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _toggleChip(
            label: 'أفقي',
            selected: horizontal,
            onTap: () => onChanged(true),
          ),
          _toggleChip(
            label: 'عمودي',
            selected: !horizontal,
            onTap: () => onChanged(false),
          ),
        ],
      ),
    );
  }

  Widget _toggleChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFF59E0B) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w900,
            color: selected ? Colors.black : Colors.white,
          ),
        ),
      ),
    );
  }
}

/// Small wooden fence glyph (no icon font dependency).
class _FenceGlyph extends StatelessWidget {
  final bool small;
  const _FenceGlyph({this.small = false});

  @override
  Widget build(BuildContext context) {
    final w = small ? 9.0 : 16.0;
    final h = small ? 13.0 : 22.0;
    return SizedBox(
      width: w,
      height: h,
      child: Stack(
        children: [
          Positioned(
            top: h * 0.25,
            left: 0,
            right: 0,
            height: 2.5,
            child: Container(color: const Color(0xFF8B5A2B)),
          ),
          Positioned(
            top: h * 0.65,
            left: 0,
            right: 0,
            height: 2.5,
            child: Container(color: const Color(0xFF8B5A2B)),
          ),
          Positioned(
            top: 0,
            bottom: 0,
            left: 0,
            width: 2.5,
            child: Container(color: const Color(0xFFB07A3E)),
          ),
          Positioned(
            top: 0,
            bottom: 0,
            left: (w - 2.5) / 2,
            width: 2.5,
            child: Container(color: const Color(0xFFB07A3E)),
          ),
          Positioned(
            top: 0,
            bottom: 0,
            right: 0,
            width: 2.5,
            child: Container(color: const Color(0xFFB07A3E)),
          ),
        ],
      ),
    );
  }
}

class _VsBadge extends StatelessWidget {
  const _VsBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF111827),
        border: Border.all(color: Colors.white70, width: 2),
      ),
      alignment: Alignment.center,
      child: const Text(
        'VS',
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w900,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _PlayerCard extends StatelessWidget {
  final Player player;
  final TwinGatesGame game;
  final String displayName;
  final GameCharacter character;

  const _PlayerCard({
    required this.player,
    required this.game,
    required this.displayName,
    required this.character,
  });

  @override
  Widget build(BuildContext context) {
    final isTurn = game.winner == null && game.turn == player;
    final walls = game.wallsOf(player);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF1C2B22),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isTurn
              ? const Color(0xFFF59E0B)
              : Colors.white.withValues(alpha: 0.12),
          width: isTurn ? 2.5 : 1,
        ),
        boxShadow: isTurn
            ? const [
                BoxShadow(color: Color(0x66F59E0B), blurRadius: 12),
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CharacterAvatar(
                character: character,
                size: 40,
                ringColor: player == Player.teal
                    ? const Color(0xFFF59E0B)
                    : const Color(0xFF7DD3FC),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    Row(
                      children: [
                        const Icon(
                          Icons.star,
                          color: Color(0xFFFACC15),
                          size: 16,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${game.scoreOf(player)}',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 2,
            runSpacing: 2,
            children: [
              for (var i = 0; i < walls.clamp(0, 12); i++)
                const _FenceGlyph(small: true),
            ],
          ),
          // Glowing gold bar under the current player's card.
          if (isTurn) ...[
            const SizedBox(height: 8),
            Center(
              child: Container(
                width: 56,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B),
                  borderRadius: BorderRadius.circular(99),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0xCCF59E0B),
                      blurRadius: 8,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PointsChip extends StatelessWidget {
  final String icon;
  final String label;

  const _PointsChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black45,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: Colors.white24),
      ),
      child: Text(
        '$icon $label',
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
  }
}

/// Gentle repeating pulse (stars, gates, move hints): scale
/// 0.9 → 1.1 forever, so the board feels alive without distracting.
/// [enabled] turns the pulse off (the child is shown unscaled and the
/// controller stops) without changing the widget tree, so toggling it
/// never restarts a nested one-shot animation. [begin]/[end] let
/// callers use a subtler pulse, e.g. the active player's pawn.
class _Pulse extends StatefulWidget {
  final Widget child;
  final bool enabled;
  final double begin;
  final double end;
  final Duration duration;

  const _Pulse({
    required this.child,
    this.enabled = true,
    this.begin = 0.88,
    this.end = 1.12,
    this.duration = const Duration(milliseconds: 900),
  });

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: widget.duration);
    _scale = Tween<double>(begin: widget.begin, end: widget.end).animate(
      CurvedAnimation(parent: _c, curve: Curves.easeInOut),
    );
    if (widget.enabled) _c.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _Pulse oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.begin != oldWidget.begin ||
        widget.end != oldWidget.end ||
        widget.duration != oldWidget.duration) {
      _c.duration = widget.duration;
      _scale = Tween<double>(begin: widget.begin, end: widget.end).animate(
        CurvedAnimation(parent: _c, curve: Curves.easeInOut),
      );
    }
    if (widget.enabled != oldWidget.enabled) {
      if (widget.enabled) {
        _c.repeat(reverse: true);
      } else {
        _c.stop();
        _c.reset();
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return ScaleTransition(scale: _scale, child: widget.child);
  }
}

/// Walk / hop animation for a pawn landing on a new cell: a small
/// vertical bounce (hop) plus squash-and-stretch, instead of a plain
/// scale-in. Keyed by player + position (see [_BoardCell]), so the
/// animation replays on every landing and never on a mere rebuild.
class _PawnAnimator extends StatelessWidget {
  final Widget child;

  const _PawnAnimator({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOut,
      builder: (context, t, child) {
        // Hop: rises mid-animation, lands back at t = 1.
        final hop = -10 * sin(pi * t);
        // Squash-and-stretch: stretched mid-air (t ~ 0.25), squashed
        // just before landing (t ~ 0.75), settled at t = 1. The base
        // 0.6 → 1.0 grow-in from the old animation is kept.
        final stretch = sin(2 * pi * t);
        final scaleY = (0.6 + 0.4 * t) * (1 + 0.10 * stretch);
        final scaleX = (0.6 + 0.4 * t) * (1 - 0.08 * stretch);
        return Transform.translate(
          offset: Offset(0, hop),
          child: Transform.scale(
            scaleX: scaleX,
            scaleY: scaleY,
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

/// Win / lose celebration shown on the board during the short pause
/// before the result screen: the winner pawn scales up with a
/// bouncing gold star burst and confetti-like dots, while the loser
/// pawn shrinks and fades. Pure Flutter widgets, no new packages.
class _CelebrationOverlay extends StatelessWidget {
  final GameCharacter winnerCharacter;
  final GameCharacter loserCharacter;

  const _CelebrationOverlay({
    required this.winnerCharacter,
    required this.loserCharacter,
  });

  static const List<Color> _confettiColors = [
    Color(0xFFFACC15),
    Color(0xFFFFFFFF),
    Color(0xFF22D3EE),
    Color(0xFFF472B6),
    Color(0xFFF59E0B),
    Color(0xFF4ADE80),
  ];

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: Container(
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Confetti burst: 12 dots fly out from the centre and
              // fade away over ~850ms.
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: 1.0),
                duration: const Duration(milliseconds: 850),
                builder: (context, t, child) {
                  return SizedBox(
                    width: 260,
                    height: 260,
                    child: Stack(
                      children: [
                        for (var i = 0; i < 12; i++)
                          Positioned(
                            left: 130 + cos(i * pi / 6) * t * 115 - 5,
                            top: 130 + sin(i * pi / 6) * t * 115 - 5,
                            child: Opacity(
                              opacity: (1 - t).clamp(0.0, 1.0),
                              child: Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: _confettiColors[
                                      i % _confettiColors.length],
                                  shape: i.isEven
                                      ? BoxShape.circle
                                      : BoxShape.rectangle,
                                  borderRadius: i.isEven
                                      ? null
                                      : BorderRadius.circular(2),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
              // Winner pawn: scales up with a bounce, then keeps a
              // gentle pulse under a big pulsing gold star.
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const _Pulse(
                    child: Icon(
                      Icons.star,
                      color: Color(0xFFFACC15),
                      size: 52,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.5, end: 1.15),
                    duration: const Duration(milliseconds: 500),
                    curve: Curves.easeOutBack,
                    builder: (context, scale, child) =>
                        Transform.scale(scale: scale, child: child),
                    child: _Pulse(
                      begin: 0.97,
                      end: 1.05,
                      duration: const Duration(milliseconds: 800),
                      child: CharacterAvatar(
                        character: winnerCharacter,
                        size: 84,
                        ringWidth: 4,
                        ringColor: const Color(0xFFFACC15),
                      ),
                    ),
                  ),
                ],
              ),
              // Loser pawn: shrunk and faded in the bottom corner.
              Positioned(
                right: 14,
                bottom: 14,
                child: Opacity(
                  opacity: 0.55,
                  child: Transform.scale(
                    scale: 0.7,
                    child: CharacterAvatar(
                      character: loserCharacter,
                      size: 56,
                      ringWidth: 2,
                      ringColor: Colors.white38,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BoardCell extends StatelessWidget {
  final Pos pos;
  final TwinGatesGame game;
  final bool highlighted;
  final VoidCallback onTap;

  const _BoardCell({
    required this.pos,
    required this.game,
    required this.highlighted,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isTeal = game.teal == pos;
    final isGold = game.gold == pos;
    // The pawn whose turn it is idles with a gentle pulse; the other
    // pawn stays still. The game must still be running.
    final isActiveTurn =
        game.winner == null &&
        ((isTeal && game.turn == Player.teal) ||
            (isGold && game.turn == Player.gold));
    final hasStar = game.stars.contains(pos);
    final isGate = game.gates.contains(pos);
    // Grey stone goal rows top and bottom, green grass otherwise —
    // each tile has a rich diagonal gradient, like the reference
    // design, instead of a flat colour.
    final isStoneRow = pos.r == 0 || pos.r == 6;
    final gradientColors = isStoneRow
        ? ((pos.r + pos.c).isEven
              ? const [Color(0xFF9AA1AB), Color(0xFF6E737C)]
              : const [Color(0xFF82888F), Color(0xFF5B6068)])
        : ((pos.r + pos.c).isEven
              ? const [Color(0xFF6FA855), Color(0xFF4A7A34)]
              : const [Color(0xFF5D9244), Color(0xFF3E6B2C)]);

    return Padding(
      padding: const EdgeInsets.all(2),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: gradientColors,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onTap,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: highlighted
                      ? const Color(0xFFFDE68A)
                      : Colors.black.withValues(alpha: 0.25),
                  width: highlighted ? 3 : 1,
                ),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (hasStar)
                    const _Pulse(
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Icon(
                            Icons.star,
                            color: Color(0x66FACC15),
                            size: 38,
                          ),
                          Icon(
                            Icons.star,
                            color: Color(0xFFFACC15),
                            size: 28,
                          ),
                        ],
                      ),
                    ),
                  if (isGate)
                    _Pulse(
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF0F172A),
                          border: Border.all(
                            color: const Color(0xFF22D3EE),
                            width: 3,
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x9922D3EE),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Color(0xFFE0FAFF),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),
                  if (highlighted && !isTeal && !isGold)
                    const _Pulse(
                      child: SizedBox(
                        width: 12,
                        height: 12,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Color(0xFFFDE68A),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),
                  if (isTeal || isGold)
                    // Hop animation (see [_PawnAnimator]): every time
                    // a pawn lands on a new cell it hops in with a
                    // squash-and-stretch instead of appearing
                    // instantly. The active player's pawn also idles
                    // with a gentle pulse: the pulse wraps the hop
                    // (and is only enabled on the active pawn), so
                    // the two never fight over the same transform —
                    // the hop is a one-shot on landing, the pulse is
                    // a slow continuous scale.
                    _Pulse(
                      enabled: isActiveTurn,
                      begin: 0.96,
                      end: 1.04,
                      duration: const Duration(milliseconds: 1100),
                      child: _PawnAnimator(
                        key: ValueKey(
                          '${isTeal ? 'teal' : 'gold'}-${pos.r}-${pos.c}',
                        ),
                        child: CharacterAvatar(
                          character: isTeal
                              ? PlayerProfile.instance.selectedCharacter
                              : PlayerProfile.instance.opponentCharacter,
                          size: 38,
                          ringWidth: 3,
                          ringColor: isTeal
                              ? const Color(0xFFF59E0B)
                              : const Color(0xFF7DD3FC),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// In-device chat panel (bottom sheet). Not online chat: messages stay
/// on this device, and in vs-computer mode the wolf replies.
class _ChatPanel extends StatefulWidget {
  final List<_ChatMessage> initialMessages;
  final bool vsAi;
  final Player currentSender;
  final void Function(String text, Player sender) onSend;

  const _ChatPanel({
    required this.initialMessages,
    required this.vsAi,
    required this.currentSender,
    required this.onSend,
  });

  @override
  State<_ChatPanel> createState() => _ChatPanelState();
}

class _ChatPanelState extends State<_ChatPanel> {
  late List<_ChatMessage> _messages;
  final TextEditingController _controller = TextEditingController();
  final Random _random = Random();
  Timer? _replyTimer;

  static const List<String> _wolfReplies = [
    'ههههه، حركة ذكية!',
    'لن تفوز بهذه السهولة 🐺',
    'أحسنت! دوري الآن.',
    'أنا الذئب، لا أستسلم أبداً!',
    'حظاً موفقاً، سألحق بك!',
  ];

  static const List<String> _quickMessages = [
    'حركة رائعة!',
    'حظاً موفقاً!',
    'أحسنت!',
    'ههههه 😂',
    'دورك!',
    'أنا قادم! 🦊',
  ];

  static const List<String> _emojis = [
    '😀',
    '😂',
    '😎',
    '🔥',
    '👏',
    '🦊',
    '🐺',
    '⭐',
    '😮',
    '🎉',
  ];

  @override
  void initState() {
    super.initState();
    _messages = List<_ChatMessage>.of(widget.initialMessages);
  }

  @override
  void dispose() {
    _replyTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _send(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    final sender = widget.currentSender;
    setState(
      () => _messages.add(_ChatMessage(sender: sender, text: trimmed)),
    );
    widget.onSend(trimmed, sender);
    _controller.clear();
    if (widget.vsAi && sender == Player.teal) {
      _replyTimer?.cancel();
      _replyTimer = Timer(const Duration(milliseconds: 900), () {
        if (!mounted) return;
        final reply = _wolfReplies[_random.nextInt(_wolfReplies.length)];
        setState(
          () => _messages.add(_ChatMessage(sender: Player.gold, text: reply)),
        );
        widget.onSend(reply, Player.gold);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  '💬 دردشة',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'إغلاق',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close, color: Colors.white),
              ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'دردشة على هذا الجهاز أثناء اللعب — ليست دردشة عبر الإنترنت.',
            style: TextStyle(color: Colors.white70, fontSize: 12.5),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _messages.isEmpty
              ? const Center(
                  child: Text(
                    'لا رسائل بعد — قل شيئاً! 👋',
                    style: TextStyle(color: Colors.white70),
                  ),
                )
              : ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  itemCount: _messages.length,
                  itemBuilder: (context, index) {
                    final msg = _messages[_messages.length - 1 - index];
                    final isMine = msg.sender == Player.teal;
                    return Align(
                      alignment: isMine
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        constraints: BoxConstraints(
                          maxWidth:
                              MediaQuery.of(context).size.width * 0.72,
                        ),
                        decoration: BoxDecoration(
                          color: isMine
                              ? const Color(0xFF92400E)
                              : const Color(0xFF1F2937),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${msg.sender.arabicName} ${msg.sender.emoji}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Colors.white70,
                              ),
                            ),
                            Text(
                              msg.text,
                              style: const TextStyle(
                                fontSize: 15,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final q in _quickMessages)
                ActionChip(label: Text(q), onPressed: () => _send(q)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final e in _emojis)
                InkWell(
                  onTap: () => _send(e),
                  child: Text(e, style: const TextStyle(fontSize: 24)),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 14),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  textInputAction: TextInputAction.send,
                  onSubmitted: _send,
                  maxLength: 120,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'اكتب رسالتك هنا…',
                    hintStyle: const TextStyle(color: Colors.white54),
                    filled: true,
                    fillColor: const Color(0xFF0B1F14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    counterText: '',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () => _send(_controller.text),
                child: const Text('إرسال'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
