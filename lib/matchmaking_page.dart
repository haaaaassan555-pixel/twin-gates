import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'characters.dart';
import 'fake_online_service.dart';
import 'game_screen.dart';
import 'online_service.dart';
import 'profile_store.dart';

/// Phase 8 — online matchmaking page (Arabic RTL, dark design).
///
/// Flow: pick a difficulty → quick match (searching → found) or a
/// private room (create → share the code → waiting → found, or join
/// with a code) → "ابدأ المباراة" opens [GameScreen] for the match.
///
/// Wired to [FakeOnlineService] only: no network, the opponent is
/// simulated locally. When the real backend lands (Phase 8b), pass a
/// Firebase implementation of [OnlineService] here instead — the page
/// does not care which one it is.
///
/// Note: [GameScreen] does not have an online mode yet, so the match
/// currently opens as a vs-AI game at the chosen difficulty with the
/// opponent's name shown. The service already carries the real
/// action flow ([OnlineService.sendAction] /
/// [OnlineService.onOpponentAction]); wiring GameScreen to consume it
/// is the Phase 8b step.
class MatchmakingPage extends StatefulWidget {
  /// The online backend to use. Defaults to [FakeOnlineService].
  final OnlineService? service;

  const MatchmakingPage({super.key, this.service});

  @override
  State<MatchmakingPage> createState() => _MatchmakingPageState();
}

enum _Screen { select, searching, found, room }

class _MatchmakingPageState extends State<MatchmakingPage> {
  static const _bg = Color(0xFF0B1F14);
  static const _card = Color(0xFF122019);
  static const _gold = Color(0xFFF59E0B);
  static const _goldLight = Color(0xFFFDE68A);

  late final OnlineService _service;
  late final bool _ownsService;
  StreamSubscription<MatchmakingState>? _stateSub;

  _Screen _screen = _Screen.select;
  int _difficulty = 1;
  Match? _match;
  String? _error;
  String _joinCode = '';

  // Animated "searching" dots: 0..3, advanced by a timer.
  int _dots = 0;
  Timer? _dotsTimer;

  @override
  void initState() {
    super.initState();
    _ownsService = widget.service == null;
    _service = widget.service ?? FakeOnlineService();
    _stateSub = _service.state.listen(_onServiceState);
  }

  void _onServiceState(MatchmakingState state) {
    if (!mounted) return;
    switch (state) {
      case MatchmakingState.found:
        // The match object arrives via the Future result; if the room
        // was created earlier, the stored match is already there.
        setState(() => _screen = _Screen.found);
      case MatchmakingState.error:
        setState(() {
          _screen = _Screen.select;
          _error ??= 'حدث خطأ، حاول مرة أخرى.';
        });
      case MatchmakingState.cancelled:
      case MatchmakingState.idle:
        break;
      case MatchmakingState.searching:
        break;
    }
  }

  @override
  void dispose() {
    _dotsTimer?.cancel();
    _stateSub?.cancel();
    if (_ownsService) {
      unawaited(_service.disconnect());
    }
    super.dispose();
  }

  void _startDots() {
    _dotsTimer?.cancel();
    _dots = 0;
    _dotsTimer = Timer.periodic(const Duration(milliseconds: 400), (_) {
      if (mounted) setState(() => _dots = (_dots + 1) % 4);
    });
  }

  void _stopDots() {
    _dotsTimer?.cancel();
    _dotsTimer = null;
  }

  String get _playerName => PlayerProfile.instance.playerName;

  Future<void> _quickMatch() async {
    setState(() {
      _error = null;
      _screen = _Screen.searching;
    });
    _startDots();
    try {
      final match = await _service.findOpponent(
        playerName: _playerName,
        difficulty: _difficulty,
      );
      if (!mounted) return;
      _stopDots();
      setState(() {
        _match = match;
        _screen = _Screen.found;
      });
    } on StateError {
      // Cancelled by the user — back to the select screen, no error.
      if (!mounted) return;
      _stopDots();
      setState(() => _screen = _Screen.select);
    } catch (e) {
      if (!mounted) return;
      _stopDots();
      setState(() {
        _error = 'تعذّر العثور على خصم. حاول مرة أخرى.';
        _screen = _Screen.select;
      });
    }
  }

  Future<void> _createRoom() async {
    setState(() {
      _error = null;
      _screen = _Screen.room;
    });
    try {
      final match = await _service.createRoom();
      if (!mounted) return;
      setState(() => _match = match);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'تعذّر إنشاء الغرفة. حاول مرة أخرى.';
        _screen = _Screen.select;
      });
    }
  }

  Future<void> _joinRoom() async {
    setState(() {
      _error = null;
      _screen = _Screen.searching;
    });
    _startDots();
    try {
      final match = await _service.joinRoom(_joinCode);
      if (!mounted) return;
      _stopDots();
      setState(() {
        _match = match;
        _screen = _Screen.found;
      });
    } on ArgumentError catch (e) {
      if (!mounted) return;
      _stopDots();
      setState(() {
        _error = e.message as String? ?? 'رمز الغرفة غير صحيح.';
        _screen = _Screen.select;
      });
    } catch (_) {
      if (!mounted) return;
      _stopDots();
      setState(() {
        _error = 'تعذّر الانضمام إلى الغرفة. تحقق من الرمز.';
        _screen = _Screen.select;
      });
    }
  }

  Future<void> _cancel() async {
    _stopDots();
    await _service.cancelSearch();
    if (!mounted) return;
    setState(() {
      _match = null;
      _screen = _Screen.select;
    });
  }

  void _startMatch() {
    final match = _match;
    if (match == null) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => GameScreen(
          vsAi: true,
          difficulty: match.difficulty,
          opponentName: match.opponentName,
        ),
      ),
    );
  }

  void _copyCode() {
    final code = _match?.roomCode;
    if (code == null) return;
    Clipboard.setData(ClipboardData(text: code));
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('تم نسخ رمز الغرفة ✅')));
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _bg,
        appBar: AppBar(
          backgroundColor: _bg,
          foregroundColor: Colors.white,
          elevation: 0,
          title: const Text(
            'لعب أونلاين 🌐',
            style: TextStyle(fontWeight: FontWeight.w900),
          ),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: switch (_screen) {
              _Screen.select => _buildSelect(),
              _Screen.searching => _buildSearching(),
              _Screen.found => _buildFound(),
              _Screen.room => _buildRoom(),
            },
          ),
        ),
      ),
    );
  }

  // --- Screens ----------------------------------------------------------

  Widget _buildSelect() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          const Text(
            'اختر مستوى الخصم',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _difficultyChip(0, 'سهل 🤖'),
              const SizedBox(width: 8),
              _difficultyChip(1, 'متوسط 🧠'),
              const SizedBox(width: 8),
              _difficultyChip(2, 'صعب 🔥'),
            ],
          ),
          const SizedBox(height: 24),
          _GoldButton(
            label: '🔍  بحث سريع عن خصم',
            onTap: _quickMatch,
          ),
          const SizedBox(height: 12),
          _OutlineButton(
            label: '🏠  إنشاء غرفة خاصة',
            onTap: _createRoom,
          ),
          const SizedBox(height: 24),
          const Divider(color: Colors.white24),
          const SizedBox(height: 16),
          const Text(
            'أو انضم إلى غرفة برمز',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            textAlign: TextAlign.center,
            textCapitalization: TextCapitalization.characters,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              letterSpacing: 4,
              color: Colors.white,
            ),
            decoration: InputDecoration(
              hintText: 'مثال: K7Q2XA',
              hintStyle: const TextStyle(color: Colors.white38),
              filled: true,
              fillColor: _card,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Colors.white24),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Colors.white24),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: _gold, width: 2),
              ),
            ),
            onChanged: (v) => _joinCode = v,
          ),
          const SizedBox(height: 12),
          _OutlineButton(label: '🚪  انضم إلى الغرفة', onTap: _joinRoom),
          if (_error != null) ...[
            const SizedBox(height: 16),
            _ErrorBox(message: _error!),
          ],
          const SizedBox(height: 16),
          const Text(
            'وضع تجريبي: الخصم محاكى على الهاتف نفسه، بلا إنترنت — '
            'اللعب الحقيقي أونلاين يأتي في المرحلة التالية.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Colors.white54),
          ),
        ],
      ),
    );
  }

  Widget _difficultyChip(int value, String label) {
    final selected = _difficulty == value;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _difficulty = value),
        borderRadius: BorderRadius.circular(99),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? _gold : _card,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(
              color: selected ? _goldLight : Colors.white24,
              width: selected ? 2 : 1,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: selected ? const Color(0xFF451A03) : Colors.white,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSearching() {
    final dots = '•' * _dots;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Center(
          child: SizedBox(
            width: 72,
            height: 72,
            child: CircularProgressIndicator(
              color: _gold,
              strokeWidth: 6,
            ),
          ),
        ),
        const SizedBox(height: 28),
        Text(
          'جارٍ البحث عن خصم$dots',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'نبحث عن لاعب بمستواك…',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, color: Colors.white70),
        ),
        const SizedBox(height: 32),
        _OutlineButton(label: '✕  إلغاء البحث', onTap: _cancel),
      ],
    );
  }

  Widget _buildFound() {
    final match = _match;
    if (match == null) return _buildSelect();
    final opponent = characterById(match.opponentCharacter);
    final me = PlayerProfile.instance.selectedCharacter;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          '✅ تم العثور على خصم!',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 28),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Column(
              children: [
                CharacterAvatar(character: me, size: 84, ringWidth: 3),
                const SizedBox(height: 8),
                Text(
                  _playerName,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                Text(
                  me.arabicName,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 18),
              child: Text(
                'VS',
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  color: _gold,
                ),
              ),
            ),
            Column(
              children: [
                CharacterAvatar(
                  character: opponent,
                  size: 84,
                  ringWidth: 3,
                  ringColor: const Color(0xFF7DD3FC),
                ),
                const SizedBox(height: 8),
                Text(
                  match.opponentName,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                Text(
                  opponent.arabicName,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 36),
        _GoldButton(label: '▶  ابدأ المباراة', onTap: _startMatch),
        const SizedBox(height: 12),
        _OutlineButton(
          label: 'بحث عن خصم آخر',
          onTap: () {
            setState(() {
              _match = null;
              _screen = _Screen.select;
            });
          },
        ),
      ],
    );
  }

  Widget _buildRoom() {
    final match = _match;
    final code = match?.roomCode;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'غرفتك الخاصة جاهزة 🏠',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'شارك الرمز مع صديقك لينضم إلى المباراة',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, color: Colors.white70),
        ),
        const SizedBox(height: 28),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          decoration: BoxDecoration(
            color: _card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _gold, width: 2),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                code ?? '…',
                style: const TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 6,
                  color: _goldLight,
                ),
              ),
              const SizedBox(width: 14),
              IconButton(
                onPressed: _copyCode,
                icon: const Icon(Icons.copy, color: Colors.white),
                tooltip: 'نسخ الرمز',
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                color: _gold,
                strokeWidth: 3,
              ),
            ),
            SizedBox(width: 10),
            Text(
              'بانتظار انضمام الخصم…',
              style: TextStyle(fontSize: 15, color: Colors.white70),
            ),
          ],
        ),
        const SizedBox(height: 32),
        _OutlineButton(label: '✕  إلغاء الغرفة', onTap: _cancel),
      ],
    );
  }
}

class _GoldButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _GoldButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 58,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFBBF24), Color(0xFFF59E0B), Color(0xFFD97706)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFDE68A), width: 2),
        boxShadow: const [
          BoxShadow(color: Colors.black54, blurRadius: 10, offset: Offset(0, 4)),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Center(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: Color(0xFF451A03),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OutlineButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _OutlineButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFF122019),
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 15),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Colors.white24),
        ),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
      ),
    );
  }
}

class _ErrorBox extends StatelessWidget {
  final String message;

  const _ErrorBox({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF7F1D1D),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.redAccent),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
  }
}
