import 'package:flutter/material.dart';

import 'profile_store.dart';

/// Settings: sound, vibration, reset all progress (with confirm),
/// version and about.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  Future<void> _confirmReset(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: const Color(0xFF122019),
          title: const Text(
            'إعادة تعيين كل التقدم؟',
            style: TextStyle(color: Colors.white),
          ),
          content: const Text(
            'سيتم حذف العملات والخبرة والشخصيات والأصدقاء والرسائل، والعودة إلى البداية. لا يمكن التراجع عن هذا.',
            style: TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF991B1B),
              ),
              child: const Text('نعم، احذف كل شيء'),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true && context.mounted) {
      await PlayerProfile.instance.resetAll();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تمت إعادة التعيين — بداية جديدة!')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = PlayerProfile.instance;
    return Scaffold(
      backgroundColor: const Color(0xFF0B1F14),
      appBar: AppBar(
        title: const Text(
          'الإعدادات',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        backgroundColor: const Color(0xFF122019),
        foregroundColor: Colors.white,
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SwitchListTile(
                title: const Text(
                  'الصوت',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                subtitle: const Text(
                  'أيقونة الصوت في أعلى شاشة اللعب',
                  style: TextStyle(color: Colors.white70),
                ),
                value: store.soundOn,
                onChanged: store.setSound,
              ),
              SwitchListTile(
                title: const Text(
                  'الاهتزاز',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                subtitle: const Text(
                  'اهتزاز عند الحركة ووضع الحاجز وانتهاء الوقت',
                  style: TextStyle(color: Colors.white70),
                ),
                value: store.vibrationOn,
                onChanged: store.setVibration,
              ),
              const Divider(color: Colors.white24),
              const ListTile(
                title: Text(
                  'إصدار التطبيق',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                trailing: Text(
                  '1.1',
                  style: TextStyle(color: Colors.white70),
                ),
              ),
              const ListTile(
                title: Text(
                  'عن اللعبة',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                subtitle: Text(
                  'سباق البوّابتين — لعبة لوحية أصلية 7×7: حرّك شخصيتك إلى البوابة المقابلة أو ضع حواجز خشبية لعرقلة خصمك. النجوم تمنح +10 نقاط وحاجزاً إضافياً، والبوابات تنقلك وتمنح +5 نقاط، وكل دور 90 ثانية.',
                  style: TextStyle(color: Colors.white70),
                ),
              ),
              const Divider(color: Colors.white24),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: () => _confirmReset(context),
                icon: const Icon(Icons.delete_forever),
                label: const Text(
                  'إعادة تعيين كل التقدم',
                  style: TextStyle(fontWeight: FontWeight.w900),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF991B1B),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
