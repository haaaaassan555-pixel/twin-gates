import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'achievements.dart';
import 'challenges.dart';
import 'game_sounds.dart';
import 'home.dart';
import 'leaderboard.dart';
import 'profile_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  // Load the saved profile (coins, XP, characters, friends, settings)
  // before the first frame so every page shows the real numbers.
  await PlayerProfile.instance.load();
  // Load the offline achievements / challenges / weekly-stats stores.
  await AchievementsStore.instance.load();
  await ChallengeStore.instance.load();
  await WeeklyStatsStore.instance.load();
  // Start the looping background music (respects the sound setting;
  // never blocks startup if audio is unavailable).
  unawaited(GameSounds.instance.startMusic());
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
/// Tapping START GAME opens the home screen (MainShell).
class StartScreen extends StatelessWidget {
  const StartScreen({super.key});

  void _startGame(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const Directionality(
          textDirection: TextDirection.rtl,
          child: MainShell(),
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

