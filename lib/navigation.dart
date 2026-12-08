import 'package:flutter/material.dart';

import 'game_screen.dart';

/// Pushes a vs-computer game at the given difficulty (0 سهل، 1 متوسط، 2 صعب).
void startAiGame(BuildContext context, int difficulty) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => GameScreen(vsAi: true, difficulty: difficulty),
    ),
  );
}

/// Pushes a same-device two-player game. [opponentName] is the friend's
/// name when playing against a friend, otherwise the wolf.
void startTwoPlayerGame(BuildContext context, {String? opponentName}) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => GameScreen(vsAi: false, opponentName: opponentName),
    ),
  );
}

/// Bottom sheet to pick how to play: vs the wolf (3 difficulties) or
/// two players on the same device.
void showDifficultySheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: const Color(0xFF122019),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) => Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'كيف تريد أن تلعب؟',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            _DifficultyOption(
              icon: '🤖',
              label: 'ضد الذئب — سهل',
              onTap: () {
                Navigator.of(sheetContext).pop();
                startAiGame(context, 0);
              },
            ),
            const SizedBox(height: 10),
            _DifficultyOption(
              icon: '🧠',
              label: 'ضد الذئب — متوسط',
              onTap: () {
                Navigator.of(sheetContext).pop();
                startAiGame(context, 1);
              },
            ),
            const SizedBox(height: 10),
            _DifficultyOption(
              icon: '🔥',
              label: 'ضد الذئب — صعب',
              onTap: () {
                Navigator.of(sheetContext).pop();
                startAiGame(context, 2);
              },
            ),
            const SizedBox(height: 10),
            _DifficultyOption(
              icon: '👥',
              label: 'لاعبان في الهاتف نفسه',
              onTap: () {
                Navigator.of(sheetContext).pop();
                startTwoPlayerGame(context);
              },
            ),
          ],
        ),
      ),
    ),
  );
}

class _DifficultyOption extends StatelessWidget {
  final String icon;
  final String label;
  final VoidCallback onTap;

  const _DifficultyOption({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFFA7F3D0),
        foregroundColor: const Color(0xFF052E16),
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(99),
        ),
      ),
      child: Text(
        '$icon  $label',
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
      ),
    );
  }
}
