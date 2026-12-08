import 'package:flutter/material.dart';

import 'profile_store.dart';

/// Inbox: a welcome message on first launch, plus a message every
/// time a reward is claimed (win, daily reward, event, level up,
/// character purchase).
class MailPage extends StatefulWidget {
  const MailPage({super.key});

  @override
  State<MailPage> createState() => _MailPageState();
}

class _MailPageState extends State<MailPage> {
  @override
  void initState() {
    super.initState();
    // Opening the inbox marks everything as read.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => PlayerProfile.instance.markMailRead(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = PlayerProfile.instance;
    return Scaffold(
      backgroundColor: const Color(0xFF0B1F14),
      appBar: AppBar(
        title: const Text(
          'البريد',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        backgroundColor: const Color(0xFF122019),
        foregroundColor: Colors.white,
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          if (store.mail.isEmpty) {
            return const Center(
              child: Text(
                'لا رسائل بعد',
                style: TextStyle(color: Colors.white70, fontSize: 15),
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(14),
            itemCount: store.mail.length,
            itemBuilder: (context, index) {
              final message = store.mail[index];
              return Card(
                color: const Color(0xFF1C2B22),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: message.read
                        ? Colors.white24
                        : const Color(0xFFF59E0B),
                  ),
                ),
                child: ListTile(
                  leading: const Text('✉️', style: TextStyle(fontSize: 26)),
                  title: Text(
                    message.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      Text(
                        message.body,
                        style: const TextStyle(color: Colors.white70),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        message.date,
                        style: const TextStyle(
                          color: Colors.white38,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
