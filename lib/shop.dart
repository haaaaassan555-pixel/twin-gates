import 'package:flutter/material.dart';

import 'characters.dart';
import 'profile_store.dart';

/// Shop: 6 characters. Fox is owned by default; the rest cost 500
/// coins each. Buying unlocks and selects; tapping an owned character
/// selects it as the player's pawn (player card and board).
class ShopPage extends StatelessWidget {
  const ShopPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = PlayerProfile.instance;
    return Scaffold(
      backgroundColor: const Color(0xFF0B1F14),
      appBar: AppBar(
        title: const Text(
          'المتجر',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        backgroundColor: const Color(0xFF122019),
        foregroundColor: Colors.white,
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Center(
              child: Text(
                '🪙 ${store.coins}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          return Column(
            children: [
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.all(14),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 0.82,
                      ),
                  itemCount: allCharacters.length,
                  itemBuilder: (context, index) {
                    final character = allCharacters[index];
                    final owned = store.isOwned(character);
                    final selected = store.isSelected(character);
                    return Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF1C2B22),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: selected
                              ? const Color(0xFFF59E0B)
                              : Colors.white24,
                          width: selected ? 2.5 : 1,
                        ),
                      ),
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CharacterAvatar(
                            character: character,
                            size: 76,
                            ringWidth: 3,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            character.arabicName,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            selected
                                ? 'مختارة ✓'
                                : owned
                                ? 'مملوكة'
                                : '🪙 ${character.price}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: selected
                                  ? const Color(0xFFFACC15)
                                  : Colors.white70,
                            ),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: selected
                                  ? null
                                  : () {
                                      if (owned) {
                                        store.selectCharacter(character);
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'تلعب الآن بشخصية ${character.arabicName}',
                                            ),
                                          ),
                                        );
                                      } else if (store.buyCharacter(
                                        character,
                                      )) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'اشتريت ${character.arabicName} وأصبحت تلعب بها!',
                                            ),
                                          ),
                                        );
                                      } else {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'لا تملك عملات كافية — فُز بمباريات واجمع العملات',
                                            ),
                                          ),
                                        );
                                      }
                                    },
                              style: FilledButton.styleFrom(
                                backgroundColor: selected
                                    ? Colors.white24
                                    : owned
                                    ? const Color(0xFF16A34A)
                                    : const Color(0xFFF59E0B),
                                foregroundColor: selected
                                    ? Colors.white70
                                    : owned
                                    ? Colors.white
                                    : Colors.black,
                              ),
                              child: Text(
                                selected
                                    ? 'مختارة'
                                    : owned
                                    ? 'اختيار'
                                    : 'شراء',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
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
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Text(
                  'اجمع العملات بالفوز في المباريات (+100) والنجوم (+10) والمكافأة اليومية (+100).',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: Colors.white70),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
