# Twin Gates — سباق البوّابتين

![Flutter](https://img.shields.io/badge/Flutter-3.27-blue?logo=flutter)
![Dart](https://img.shields.io/badge/Dart-3.6-blue?logo=dart)
![Android](https://img.shields.io/badge/Android-7.0%2B-green?logo=android)
![License](https://img.shields.io/badge/License-Proprietary-red)
![Build](https://github.com/haaaaassan555-pixel/twin-gates/actions/workflows/android.yml/badge.svg)

An original 7×7 race-and-block board game for Android (iOS later).
Reach the opposite side first — and block your opponent with wooden walls.

لعبة طاولة أصلية 7×7 للأندرويد: اسبق إلى الجهة المقابلة، وامنع خصمك بالحواجز الخشبية.

> **Status:** in development — playable APK builds automatically on every push to `main` via GitHub Actions. No Google Play release until the game is tested and approved on a real phone.

---

## ✨ Features

- **7×7 board** — fast ~10-minute matches, portrait phone layout
- **6 selectable characters** — fox, cat, robot, owl, panda, frog (not fox vs wolf only)
- **AI with 3 difficulties** — easy / medium / hard, with shortest-path (BFS) play, strategic walls and lookahead
- **Walls** — 10 per player, with glowing legal-groove markers, green/red preview and confirm step
- **Stars** — 4 gold stars on the inner corners: **+10 points and +1 wall**
- **Teleport gates** — one-use pair: **+5 points**
- **Centre wall** pre-placed, **90-second turn timer**, pass on timeout
- **Same-device 2-player**, in-game chat (on-device), silent interactive emojis, hint & undo
- **Home, Shop, Friends, Profile, Settings, Daily Reward, Events, Mail** — all pages linked, coins/gems/XP/level saved locally
- **Dark realistic design** — dark green board, wooden frame, grass & stone rows, fox & wolf portraits

## 🧠 Game logic

All rules live in one pure file, fully unit-tested:

| File | Role |
|---|---|
| `lib/game_logic.dart` | Board, moves, jumps, wall legality (BFS), stars, gates, win, AI |
| `test/game_logic_test.dart` | 19 tests — all passing |

Key rules:
- Move one orthogonal step; jump straight over the opponent, side-step if blocked behind.
- A wall is illegal if it crosses/overlaps another wall, or if it leaves any player with no path to the goal (checked with BFS).
- Shortest path from the start is **7 steps**, not 6 — the centre wall forces a detour.

## 🚀 Quick start

```bash
git clone https://github.com/haaaaassan555-pixel/twin-gates.git
cd twin-gates
flutter pub get
flutter test        # 19 tests
flutter run         # Android device / emulator
```

Release builds:

```bash
flutter build apk --release        # build/app/outputs/flutter-apk/app-release.apk
flutter build appbundle --release  # build/app/outputs/bundle/release/app-release.aab
```

## 📦 Download the APK (no build needed)

1. Open the repo → **Actions** tab → latest successful **Android** run.
2. Download the artifact **`twin-gates-apk-release`** (ZIP → `app-release.apk`).
3. Install it on your phone (allow *Install unknown apps* once).

## 📁 Project structure

```
twin-gates/
├── lib/                  # Flutter app (main entry point)
│   ├── main.dart
│   ├── game_logic.dart   # rules + AI (pure Dart, tested)
│   ├── game_screen.dart
│   ├── home.dart
│   ├── shop.dart
│   ├── friends.dart
│   ├── profile_page.dart
│   ├── settings_page.dart
│   └── ...
├── test/                 # flutter test
├── android/ ios/ web/    # platform shells (portrait only)
├── assets/images/        # fox.png, wolf.png, forest_bg.png
├── unity/                # Unity (C#) port of the game logic — in progress
│   └── Assets/Scripts/TwinGatesGame.cs
├── gdevelop/             # GDevelop (no-code, browser) version
│   └── TwinGates.json
└── .github/workflows/android.yml   # CI: test → APK + AAB
```

## 🛣️ Roadmap

- [x] Offline vs AI (3 difficulties) + same-device 2-player
- [x] Walls, stars, gates, timer, chat, shop, friends, profile
- [x] Automatic APK/AAB builds on GitHub Actions
- [ ] Phone testing & polish (current step — no store release before this)
- [ ] Online matches & friends (Firebase)
- [ ] Voice chat (Agora)
- [ ] iOS build (Xcode / Mac)
- [ ] Google Play closed test (12 testers / 14 days) → public release

## ⚠️ Before publishing

- Change the package id from `com.example.twin_gates` to your own (e.g. `com.hassan.twingates`).
- Release builds from Actions use a debug key — create your own keystore and add it as GitHub Secrets; **never commit a keystore or passwords**.
- Replace the temporary icon with original art, and prepare a privacy-policy link (required by Play Console).
- The name **«سباق البوّابتين» / Twin Gates** is temporary and not yet trademark-checked.

## 📄 License

Proprietary — all rights reserved. This is an original game; do not copy its name, art, or code without permission.
