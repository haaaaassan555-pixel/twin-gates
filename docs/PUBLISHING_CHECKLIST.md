# Publishing Checklist — Twin Gates (Phases 20–21, PREPARE ONLY)

> **DO NOT PUBLISH YET.** This is preparation only: nothing here submits
> anything to Google Play, starts a closed test, or spends money.
> Decision recorded 8 Dec 2026: no closed test and no Play publishing
> until Abdo has tested the APK on his own phone and is convinced by it.

Current version: **1.2.0+3** (`pubspec.yaml`). Play Console account:
already paid (per project memory) — no new registration fee expected.

Status key: ✅ done · 🔲 todo · 🚫 BLOCKED — needs Abdo.

## 1. Package identity (rename from `com.example.twin_gates`)

`com.example.*` is a placeholder and must never be published. Pick the
final ID with Abdo first (suggestion: `com.twingates.game` or
`com.abdo.twingates` — his choice; it can never change after the first
Play upload).

| # | File / place | Change | Status |
|---|---|---|---|
| 1.1 | `android/app/build.gradle` | `namespace = "com.example.twin_gates"` → new ID | 🔲 todo |
| 1.2 | `android/app/build.gradle` | `applicationId = "com.example.twin_gates"` → new ID | 🔲 todo |
| 1.3 | `android/app/src/main/kotlin/com/example/twin_gates/MainActivity.kt` | `package com.example.twin_gates` → new package; **move the file** to `kotlin/<new/path>/MainActivity.kt` (directory must match) | 🔲 todo |
| 1.4 | `android/app/src/debug/AndroidManifest.xml` + `android/app/src/main/AndroidManifest.xml` | Check for any `com.example` reference (none expected besides the package) | 🔲 todo |
| 1.5 | `ios/Runner.xcodeproj/project.pbxproj` | `PRODUCT_BUNDLE_IDENTIFIER = com.example.twinGates` → new iOS bundle ID (iOS only, later — Android first) | 🔲 todo |
| 1.6 | GitHub Actions workflow (`.github/workflows/android.yml`) | Re-check after rename: nothing in it hard-codes the old ID (verify, don't assume) | 🔲 todo |
| 1.7 | New package ID decision | Abdo picks the final ID | 🚫 BLOCKED — needs Abdo |

After renaming: run `flutter analyze`, `flutter test`, and build a fresh
release APK to confirm nothing still references the old ID.

## 2. Release signing (keystore)

| # | Item | Status |
|---|---|---|
| 2.1 | Create a release keystore: `keytool -genkeypair -v -keystore twin-gates-release.keystore -alias twin-gates -keyalg RSA -keysize 2048 -validity 10000` (run once, on a safe machine) | 🔲 todo |
| 2.2 | Create `android/key.properties` with `storeFile`, `storePassword`, `keyAlias`, `keyPassword` and wire it into `android/app/build.gradle` release `signingConfig` (currently it uses `signingConfigs.debug` — must change) | 🔲 todo |
| 2.3 | **NEVER commit the keystore or `key.properties` to GitHub** (already covered by `.gitignore` — verify before pushing) | 🔲 todo |
| 2.4 | Back up the keystore + passwords somewhere safe (losing it = can never update the Play listing). Abdo must hold a copy | 🚫 BLOCKED — needs Abdo (backup location + password custody) |

## 3. Privacy policy (required by Play Console)

| # | Item | Status |
|---|---|---|
| 3.1 | Write the privacy policy: what data the game collects (currently: nothing sent anywhere in offline play; later: account data, match data — see `docs/ADMIN_SECURITY.md` §2.4), how to request deletion | 🔲 todo |
| 3.2 | Host it at a public URL and put the link in the Play listing | 🔲 todo |
| 3.3 | Abdo reviews and approves the text (he is the publisher) | 🚫 BLOCKED — needs Abdo |

## 4. App icon

| # | Item | Status |
|---|---|---|
| 4.1 | Current icon is temporary (default Flutter / placeholder `ic_launcher.png` in `android/app/src/main/res/mipmap-*/`) | ✅ known — temporary |
| 4.2 | Final original icon: fox + wolf + twin gates, no copied art, all densities (mdpi → xxxhdpi) + Play store icon 512×512 | 🔲 todo |
| 4.3 | Abdo approves the final icon art | 🚫 BLOCKED — needs Abdo |

## 5. Screenshots & store assets

Phone portrait (the game is portrait-first). Capture on a real phone,
not the web simulation, after Abdo approves the build.

| # | Item | Status |
|---|---|---|
| 5.1 | Start screen (TWIN GATES logo + START GAME) | 🔲 todo |
| 5.2 | Main game screen mid-match (fox vs wolf, walls, stars) | 🔲 todo |
| 5.3 | Home screen (forest background, PLAY, stats) | 🔲 todo |
| 5.4 | Shop / characters screen | 🔲 todo |
| 5.5 | Win screen with rewards | 🔲 todo |
| 5.6 | At least 2 screenshots minimum (Play requires ≥ 2; aim for 4–6), phone portrait 1080×1920 (or 9:16) | 🔲 todo |
| 5.7 | Feature graphic 1024×500 (required by Play) | 🔲 todo |
| 5.8 | Abdo approves which screenshots go live | 🚫 BLOCKED — needs Abdo |

## 6. Store listing texts (Arabic + English)

| # | Item | Status |
|---|---|---|
| 6.1 | App name — "Twin Gates" is the working title; "سباق البوّابتين" is temporary. Final name decision + store/trademark check (preliminary check 6 Dec found no apparent match — that is NOT trademark verification) | 🚫 BLOCKED — needs Abdo |
| 6.2 | Short description (80 chars) — Arabic + English | 🔲 todo |
| 6.3 | Full description — Arabic + English: 7×7 race-and-block board game, walls, stars, teleport gates, vs computer / friends, offline first | 🔲 todo |
| 6.4 | Category: Board games | 🔲 todo |
| 6.5 | Abdo approves all listing text | 🚫 BLOCKED — needs Abdo |

## 7. Content rating & Play questionnaires

| # | Item | Status |
|---|---|---|
| 7.1 | Content-rating questionnaire (IARC) in Play Console — game has no violence/gambling; chat exists, so answer the chat/interaction questions honestly | 🔲 todo |
| 7.2 | Data-safety section: declare what data is collected (offline v1: none) | 🔲 todo |
| 7.3 | Target audience / "Designed for families" decision | 🔲 todo |
| 7.4 | Abdo completes/submits the Play Console questionnaires (they are under his paid account) | 🚫 BLOCKED — needs Abdo |

## 8. Closed test — 12 testers / 14 days (NOT started)

Required by Google Play for a new personal developer account before
public release. **Do not start until Abdo says so** (decision 8 Dec 2026).

| # | Item | Status |
|---|---|---|
| 8.1 | Abdo tests the APK on his own phone and is convinced by the game | 🚫 BLOCKED — needs Abdo |
| 8.2 | Recruit 12 testers (friends/family) + collect their Gmail addresses | 🚫 BLOCKED — needs Abdo |
| 8.3 | Create the closed-test track in Play Console, upload the AAB, add the 12 testers | 🔲 todo (after 8.1–8.2) |
| 8.4 | Run the test for 14 continuous days; testers install and play | 🔲 todo (after 8.3) |
| 8.5 | Fix any blocking feedback, then apply for production release | 🔲 todo (after 8.4) |

## 9. Pre-upload build verification (run at upload time)

- [ ] `flutter analyze` clean.
- [ ] `flutter test` — all tests passing (currently 20).
- [ ] Release AAB built from GitHub Actions (not a debug APK).
- [ ] Version bumped in `pubspec.yaml` (`versionCode`/`versionName`).
- [ ] Release signing configured (§2), not debug signing.
- [ ] Package ID renamed (§1), keystore backed up (§2.4).
- [ ] Privacy-policy URL live (§3).
- [ ] Icon, screenshots, feature graphic, listing texts ready (§4–6).
- [ ] No secrets in the repo (keystore, `key.properties`, API keys).

## 10. Full blocker list (everything needing Abdo)

1. **Phone test verdict** — Abdo tests the APK on his phone and says he is convinced (§8.1). Everything in §8 waits on this.
2. **Final package ID** — he picks the ID (§1.7).
3. **Keystore backup custody** — where the keystore + passwords are kept (§2.4).
4. **Privacy policy approval** — he reviews the text (§3.3).
5. **Final app icon approval** (§4.3).
6. **Screenshot approval** (§5.8).
7. **Final app name + listing texts approval** (§6.1, §6.5).
8. **Play Console questionnaires** — completed under his account (§7.4).
9. **12 testers** — he recruits them and provides their emails (§8.2).
