import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'game_logic.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const TwinGatesApp());
}

/// Dark play-screen palette (approved dark design, v1.1):
/// dark green background, metallic top bar, grass/stone board.
class TwinGatesApp extends StatelessWidget {
  const TwinGatesApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'سباق البوّابتين',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF14532D),
          brightness: Brightness.dark,
        ),
        fontFamily: 'Roboto',
      ),
      home: const Directionality(
        textDirection: TextDirection.ltr,
        child: StartScreen(),
      ),
    );
  }
}

/// Start / splash screen (matches the reference Abdo sent):
/// very dark green background, wooden-frame logo (4x4 green tiles with
/// one red tile and one blue tile), gold "TWIN GATES" title, subtitle
/// "PORTAL STRATEGY ARENA", and a wide gold-to-red "START GAME" pill.
/// Tapping START GAME opens the existing dark play screen unchanged
/// (vs the wolf, medium difficulty).
class StartScreen extends StatelessWidget {
  const StartScreen({super.key});

  void _startGame(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const Directionality(
          textDirection: TextDirection.rtl,
          child: GameScreen(vsAi: true, difficulty: 1),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B1F14),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(flex: 2),
              const Center(child: _TwinGatesLogo()),
              const SizedBox(height: 36),
              const Text(
                'TWIN GATES',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 40,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 6,
                  color: Color(0xFFF5A623),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'PORTAL STRATEGY ARENA',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 4,
                  color: Color(0xFF9DB8A6),
                ),
              ),
              const Spacer(flex: 2),
              _StartGameButton(onPressed: () => _startGame(context)),
              const Spacer(flex: 2),
            ],
          ),
        ),
      ),
    );
  }
}

/// The logo, built with widgets only (no image asset): a rounded
/// wooden frame holding a 4x4 grid of green tiles, with a red tile at
/// row 1 / column 1 and a blue tile at row 2 / column 2, as in the
/// reference splash screen.
class _TwinGatesLogo extends StatelessWidget {
  const _TwinGatesLogo();

  static const _green = Color(0xFF2E7D32);
  static const _red = Color(0xFFE53935);
  static const _blue = Color(0xFF1E88E5);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 200,
      height: 200,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF122A1A),
        borderRadius: BorderRadius.circular(36),
        border: Border.all(color: const Color(0xFF8B5A2B), width: 6),
        boxShadow: const [
          BoxShadow(
            color: Colors.black54,
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        itemCount: 16,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 4,
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
        ),
        itemBuilder: (context, index) {
          final color = index == 5
              ? _red
              : index == 10
                  ? _blue
                  : _green;
          return Container(
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(8),
            ),
          );
        },
      ),
    );
  }
}

/// Wide pill button with a gold-to-red gradient, as in the reference.
class _StartGameButton extends StatelessWidget {
  final VoidCallback onPressed;

  const _StartGameButton({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFFF5A623),
            Color(0xFFE07B39),
            Color(0xFFE23B2E),
          ],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(99),
        boxShadow: const [
          BoxShadow(
            color: Colors.black45,
            blurRadius: 12,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(99),
          onTap: onPressed,
          child: const Center(
            child: Text(
              'START GAME',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                letterSpacing: 3,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChatMessage {
  final Player sender;
  final String text;
  const _ChatMessage({required this.sender, required this.text});
}

class GameScreen extends StatefulWidget {
  final bool vsAi;
  final int difficulty;

  const GameScreen({super.key, required this.vsAi, this.difficulty = 1});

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
  bool soundOn = true;
  Timer? aiTimer;
  Timer? _turnTimer;
  int secondsLeft = 90;
  final List<_ChatMessage> _chatMessages = [];

  bool get humanTurn =>
      !widget.vsAi || game.turn == Player.teal || game.winner != null;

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
      HapticFeedback.heavyImpact();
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
      setState(() {
        if (action != null) game.applyAction(action);
        aiThinking = false;
      });
      _restartTurnTimer();
      if (soundOn) HapticFeedback.selectionClick();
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
      HapticFeedback.selectionClick();
      return;
    }
    var success = false;
    setState(() {
      success = game.applyMove(pos);
    });
    if (success) {
      HapticFeedback.selectionClick();
      _afterHumanAction();
    } else {
      HapticFeedback.heavyImpact();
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
      HapticFeedback.selectionClick();
      _afterHumanAction();
    } else {
      HapticFeedback.heavyImpact();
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
    if (soundOn) HapticFeedback.selectionClick();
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
  Widget _wallBar(Wall wall, double cell, Decoration decoration) {
    final g = _wallGeometry(wall, cell);
    return Positioned(
      left: g.left,
      top: g.top,
      width: g.width,
      height: g.height,
      child: IgnorePointer(child: DecoratedBox(decoration: decoration)),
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
                      child: _PlayerCard(player: Player.teal, game: game),
                    ),
                    const SizedBox(width: 8),
                    const _VsBadge(),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _PlayerCard(player: Player.gold, game: game),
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
              if (game.winner != null) ...[
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: _reset,
                  icon: const Icon(Icons.replay),
                  label: const Text('العب من جديد'),
                ),
              ],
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
            tooltip: soundOn ? 'كتم الصوت' : 'تشغيل الصوت',
            onPressed: () => setState(() => soundOn = !soundOn),
            icon: Icon(
              soundOn ? Icons.volume_up : Icons.volume_off,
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
                HapticFeedback.heavyImpact();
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

/// Realistic character portraits (bundled assets), replacing the
/// 🦊/🐺 emoji in the player cards and on the board.
String _portraitAsset(Player player) => player == Player.teal
    ? 'assets/images/fox.png'
    : 'assets/images/wolf.png';

/// Circular character portrait with a glowing ring, used in the
/// player cards and on the board cell where the pawn stands.
class _CharacterPortrait extends StatelessWidget {
  final Player player;
  final double size;
  final double ringWidth;

  const _CharacterPortrait({
    required this.player,
    required this.size,
    this.ringWidth = 2,
  });

  @override
  Widget build(BuildContext context) {
    final ringColor = player == Player.teal
        ? const Color(0xFFF59E0B)
        : const Color(0xFF7DD3FC);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF0B1F14),
        border: Border.all(color: ringColor, width: ringWidth),
        boxShadow: [
          BoxShadow(
            color: ringColor.withValues(alpha: 0.55),
            blurRadius: 10,
          ),
        ],
      ),
      child: ClipOval(
        child: Image.asset(_portraitAsset(player), fit: BoxFit.cover),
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

  const _PlayerCard({required this.player, required this.game});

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
              _CharacterPortrait(player: player, size: 40),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      player.arabicName,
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
                    const Stack(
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
                  if (isGate)
                    Container(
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
                  if (highlighted && !isTeal && !isGold)
                    Container(
                      width: 12,
                      height: 12,
                      decoration: const BoxDecoration(
                        color: Color(0xFFFDE68A),
                        shape: BoxShape.circle,
                      ),
                    ),
                  if (isTeal || isGold)
                    _CharacterPortrait(
                      player: isTeal ? Player.teal : Player.gold,
                      size: 38,
                      ringWidth: 3,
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
