import 'package:flutter/material.dart';

import 'profile_store.dart';

/// Events: one weekly challenge — win 3 games — with live progress
/// and a +300 coins claim button when it is complete.
class EventsPage extends StatelessWidget {
  const EventsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = PlayerProfile.instance;
    return Scaffold(
      backgroundColor: const Color(0xFF0B1F14),
      appBar: AppBar(
        title: const Text(
          'الفعاليات',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        backgroundColor: const Color(0xFF122019),
        foregroundColor: Colors.white,
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final progress =
              (store.eventWins / PlayerProfile.eventGoal).clamp(0.0, 1.0);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: const Color(0xFF1C2B22),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: store.eventComplete
                        ? const Color(0xFFF59E0B)
                        : Colors.white24,
                    width: store.eventComplete ? 2 : 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      '⭐ تحدي الأسبوع',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'فز بـ 3 مباريات هذا الأسبوع واحصل على +300 عملة.',
                      style: TextStyle(color: Colors.white70, fontSize: 14),
                    ),
                    const SizedBox(height: 14),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 12,
                        backgroundColor: Colors.black45,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          Color(0xFFF59E0B),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'التقدم: ${store.eventWins} / ${PlayerProfile.eventGoal} انتصارات',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: store.eventComplete && !store.eventClaimed
                          ? () {
                              final coins = store.claimEventReward();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    '🎉 حصلت على +$coins عملة من تحدي الأسبوع!',
                                  ),
                                ),
                              );
                            }
                          : null,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFF59E0B),
                        foregroundColor: Colors.black,
                        disabledBackgroundColor: Colors.white24,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: Text(
                        store.eventClaimed
                            ? 'تمت المطالبة ✓'
                            : store.eventComplete
                            ? 'اطلب +${PlayerProfile.eventRewardCoins} عملة'
                            : 'أكمل التحدي أولاً',
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'يُعاد تعيين التحدي كل يوم اثنين. الانتصارات ضد الذئب وضد الأصدقاء تُحسب كلها.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Colors.white70),
              ),
            ],
          );
        },
      ),
    );
  }
}
