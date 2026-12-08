import 'package:flutter/material.dart';

/// A playable character. Fox and wolf use bundled realistic portrait
/// images; the other four use an emoji drawn inside a circle.
class GameCharacter {
  final String id;
  final String arabicName;
  final String? asset;
  final String? emoji;
  final int price;

  const GameCharacter({
    required this.id,
    required this.arabicName,
    this.asset,
    this.emoji,
    required this.price,
  });
}

const List<GameCharacter> allCharacters = [
  GameCharacter(
    id: 'fox',
    arabicName: 'الثعلب',
    asset: 'assets/images/fox.png',
    price: 0,
  ),
  GameCharacter(
    id: 'wolf',
    arabicName: 'الذئب',
    asset: 'assets/images/wolf.png',
    price: 500,
  ),
  GameCharacter(id: 'cat', arabicName: 'القط', emoji: '🐱', price: 500),
  GameCharacter(id: 'owl', arabicName: 'البومة', emoji: '🦉', price: 500),
  GameCharacter(id: 'panda', arabicName: 'الباندا', emoji: '🐼', price: 500),
  GameCharacter(id: 'robot', arabicName: 'الروبوت', emoji: '🤖', price: 500),
];

GameCharacter characterById(String id) => allCharacters.firstWhere(
  (c) => c.id == id,
  orElse: () => allCharacters.first,
);

/// Circular character portrait with a glowing ring. Works for both
/// image-asset characters (fox / wolf) and emoji characters.
class CharacterAvatar extends StatelessWidget {
  final GameCharacter character;
  final double size;
  final double ringWidth;
  final Color? ringColor;

  const CharacterAvatar({
    super.key,
    required this.character,
    required this.size,
    this.ringWidth = 2,
    this.ringColor,
  });

  @override
  Widget build(BuildContext context) {
    final ring = ringColor ?? const Color(0xFFF59E0B);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF0B1F14),
        border: Border.all(color: ring, width: ringWidth),
        boxShadow: [
          BoxShadow(color: ring.withValues(alpha: 0.55), blurRadius: 10),
        ],
      ),
      child: ClipOval(
        child: character.asset != null
            ? Image.asset(character.asset!, fit: BoxFit.cover)
            : Container(
                color: const Color(0xFF1C2B22),
                alignment: Alignment.center,
                child: Text(
                  character.emoji ?? '?',
                  style: TextStyle(fontSize: size * 0.62),
                ),
              ),
      ),
    );
  }
}
