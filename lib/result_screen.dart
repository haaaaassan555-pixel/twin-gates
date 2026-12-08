import 'package:flutter/material.dart';

import 'game_screen.dart';

/// Shown when a game ends: result, rewards earned, and what to do next.
class ResultScreen extends StatelessWidget {
  final bool won;
  final bool vsAi;
  final int difficulty;
  final String opponentName;
  final int coinsEarned;
  final int xpEarned;
  final bool leveledUp;
  final int newLevel;

  const ResultScreen({
    super.key,
    required this.won,
    required this.vsAi,
    required this.difficulty,
    required this.opponentName,
    required this.coinsEarned,
    required this.xpEarned,
    required this.leveledUp,
    required this.newLevel,
  });

  void _playAgain(BuildContext context) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => GameScreen(
          vsAi: vsAi,
          difficulty: difficulty,
          opponentName: vsAi ? null : opponentName,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = won ? 'مبروك! فزت 🎉' : 'فاز $opponentName';
    final subtitle = won
        ? 'وصلت إلى البوابة المقابلة قبل خصمك.'
        : vsAi
        ? 'الذئب وصل إلى البوابة أولاً — حاول مرة أخرى!'
        : '$opponentName وصل إلى البوابة أولاً — حاول مرة أخرى!';
    return Scaffold(
      backgroundColor: const Color(0xFF0B1F14),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Text(
                won ? '🏆' : '🐺',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 72),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15, color: Colors.white70),
              ),
              const SizedBox(height: 28),
              _RewardRow(
                icon: '🪙',
                label: 'عملات',
                value: '+$coinsEarned',
              ),
              const SizedBox(height: 10),
              _RewardRow(icon: '⭐', label: 'نقاط خبرة', value: '+$xpEarned'),
              if (leveledUp) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF92400E),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFF59E0B)),
                  ),
                  child: Text(
                    '🎉 مستوى جديد! أنت الآن في المستوى $newLevel',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
              const Spacer(),
              FilledButton.icon(
                onPressed: () => _playAgain(context),
                icon: const Icon(Icons.replay),
                label: const Text(
                  'العب مجدداً',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFF59E0B),
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.home),
                label: const Text(
                  'الرئيسية',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white54),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

class _RewardRow extends StatelessWidget {
  final String icon;
  final String label;
  final String value;

  const _RewardRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF1C2B22),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        children: [
          Text(icon, style: const TextStyle(fontSize: 24)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: Color(0xFFFACC15),
            ),
          ),
        ],
      ),
    );
  }
}
