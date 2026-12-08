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
      aiThinking = false;
      _chatMessages.clear();
    });
    _restartTurnTimer();
  }

  void _afterHumanAction() {
    setState(() => wallMode = false);
    _restartTurnTimer();
    _scheduleAi();
  }

  void _tapCell(Pos pos) {
    if (!humanTurn || aiThinking || game.winner != null) return;
    var success = false;
    setState(() {
      success = wallMode
          ? game.applyWall(Wall(pos.r, pos.c, horizontal))
          : game.applyMove(pos);
    });
    if (success) {
      HapticFeedback.selectionClick();
      _afterHumanAction();
    } else {
      HapticFeedback.heavyImpact();
    }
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
    if (wallMode) return 'اضغط مربعاً لبدء الحاجز الخشبي';
    return 'المس مربع مضيء للتحرك';
  }

  @override
  Widget build(BuildContext context) {
    final legal = wallMode || game.winner != null
        ? const <Pos>[]
        : game.legalMoves();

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
                          final cell =
                              constraints.maxWidth / TwinGatesGame.size;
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
                                      highlighted: legal.contains(pos),
                                      onTap: () => _tapCell(pos),
                                    );
                                  },
                                ),
                                for (final wall in game.walls)
                                  Positioned(
                                    left: wall.horizontal
                                        ? wall.c * cell + 3
                                        : (wall.c + 1) * cell - 4,
                                    top: wall.horizontal
                                        ? (wall.r + 1) * cell - 4
                                        : wall.r * cell + 3,
                                    width: wall.horizontal
                                        ? cell * 2 - 6
                                        : 8,
                                    height: wall.horizontal
                                        ? 8
                                        : cell * 2 - 6,
                                    child: IgnorePointer(
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF8B5A2B),
                                          borderRadius: BorderRadius.circular(
                                            99,
                                          ),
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
              if (wallMode) ...[
                const SizedBox(height: 8),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment<bool>(
                      value: true,
                      label: Text('حاجز أفقي'),
                    ),
                    ButtonSegment<bool>(
                      value: false,
                      label: Text('حاجز عمودي'),
                    ),
                  ],
                  selected: {horizontal},
                  onSelectionChanged: (selection) =>
                      setState(() => horizontal = selection.first),
                ),
              ],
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
              if (game.message.isNotEmpty)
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
    final enabled =
        humanTurn && !aiThinking && game.winner == null && count > 0;
    return FilledButton(
      onPressed: enabled ? () => setState(() => wallMode = !wallMode) : null,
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
              color: Colors.black45,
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
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.chat_bubble_outline, size: 20),
          SizedBox(width: 8),
          Text(
            'دردشة 😊',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
          ),
        ],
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
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF0B1F14),
                  border: Border.all(
                    color: player == Player.teal
                        ? const Color(0xFFF59E0B)
                        : const Color(0xFF7DD3FC),
                    width: 2,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  player.emoji,
                  style: const TextStyle(fontSize: 24),
                ),
              ),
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
    // Grey stone rows top and bottom (goal rows), green grass otherwise.
    final isStoneRow = pos.r == 0 || pos.r == 6;
    final baseColor = isStoneRow
        ? ((pos.r + pos.c).isEven
              ? const Color(0xFF878D96)
              : const Color(0xFF6E737C))
        : ((pos.r + pos.c).isEven
              ? const Color(0xFF5C9140)
              : const Color(0xFF4A7A34));

    return Padding(
      padding: const EdgeInsets.all(2),
      child: Material(
        color: baseColor,
        borderRadius: BorderRadius.circular(8),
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
                  const Icon(
                    Icons.star,
                    color: Color(0xFFFACC15),
                    size: 30,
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
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.black.withValues(alpha: 0.25),
                      border: Border.all(
                        color: isTeal
                            ? const Color(0xFFF59E0B)
                            : const Color(0xFF7DD3FC),
                        width: 3,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color:
                              (isTeal
                                      ? const Color(0xFFF59E0B)
                                      : const Color(0xFF7DD3FC))
                                  .withValues(alpha: 0.55),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      isTeal ? '🦊' : '🐺',
                      style: const TextStyle(fontSize: 26),
                    ),
                  ),
              ],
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
