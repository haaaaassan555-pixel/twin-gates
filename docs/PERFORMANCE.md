# Performance — Twin Gates (Phase 19)

> Notes for this codebase (Flutter v1.2.0+3). Target: a smooth game on a
> cheap Android phone, not only on a flagship.

## 1. Targets

| Metric | Target |
|---|---|
| Frame rate | 60 fps during play (animations, pawn hop, pulsing stars/gates). |
| AI thinking time | Easy/medium: instant (< 50 ms). Hard: < 100 ms per move (already pruned — see §2). |
| App size (APK) | < 40 MB (current release APK ≈ 22.6 MB — headroom is fine). |
| Install / cold start | < 2 s to the start screen on a mid-range phone. |
| Battery | No work while idle: no timers polling, no animations running on a static screen. |
| Supported devices | Android 7.0 (API 24) and above; test on at least one low-end device (see §4). |

## 2. Hot paths in this codebase

### 2.1 `allLegalActions()` — the expensive one
- Enumerates every legal action each time the AI thinks: up to ~4 moves
  plus up to ~70 candidate walls (6×6 positions × 2 orientations).
- **Every candidate wall runs `wallError()`, which runs BFS twice**
  (`distanceToGoal` for each player) to prove the wall does not close
  every path. BFS over a 49-cell board is cheap, but ×70 walls ×2 BFS
  per AI turn adds up — this is the single hottest path in the game.
- Already mitigated for hard AI: `_hardCandidates()` scores walls with
  `_wallValue()` and keeps only the **top 10 useful walls** (value > 0)
  for the 2-ply minimax, instead of searching all ~70 walls at depth 2
  (comment in `game_logic.dart`: "Searching all ~70 walls at depth 2
  would be far too slow on a phone"). Do not remove this pruning.
- Do **not** call `allLegalActions()` per frame or per tap in the UI.
  The UI only needs `legalMoves()` (≤ 4 results, no BFS) for the move
  hints; call `wallError()` only for the single wall the player is
  previewing.

### 2.2 BFS shortest path (`shortestPath` / `distanceToGoal`)
- Board is only 49 cells, so one BFS is trivial. Cost comes only from
  calling it in a loop (see §2.1) or from the AI's reply scoring
  (`_bestMoveReplyScore` clones the game per candidate move).
- Cloning is cheap (small sets, 7×7 board) but the hard AI clones once
  per candidate action and again per opponent reply — that is the
  intended cost of 2-ply search, and it stays under ~100 ms because of
  the §2.1 pruning. If hard AI ever feels slow on a weak device,
  reduce the pruned wall list from 10 to 6 before touching anything else.

### 2.3 UI / rendering
- The board is 49 cells + a handful of overlays (stars, gates, hints,
  walls). Rebuild only the board widget on a move, not the whole page
  (player cards, timer, chat stay untouched unless their values change).
- Animations: pawn hop (scale 0.6→1.0), pulsing stars/gates/move-hints,
  wall grow-in. All are short, transform-only animations — cheap.
  Keep them transform/opacity-only; never animate layout (width/height)
  per frame.
- Images: `fox.png`, `wolf.png`, `forest_bg.png` are the only large
  assets. Keep them compressed; do not add uncompressed PNGs. Sounds
  are 8 small WAV files in `assets/sounds/` — fine.

### 2.4 Persistence & audio
- `shared_preferences` reads/writes (coins, gems, XP, settings) happen
  on user actions (match end, purchase, setting change), never per
  frame. Keep it that way.
- `audioplayers` plays short sounds on events only. Never loop a sound
  for ambience without a mute setting that actually stops it.

## 3. Memory / battery notes
- The whole game state is a few hundred bytes (positions, ≤ ~30 walls,
  small sets). There is no leak risk in the logic layer; watch the UI
  layer instead: cancel the 90-second turn timer when the game screen
  is disposed, and dispose animation controllers.
- No background work: no polling, no location, no push handling in the
  game loop. The app should use ~0 battery when in the background.
- Avoid keeping large images in memory twice (e.g. the forest
  background as both a full-screen image and a blurred copy).

## 4. Weak-device testing checklist

Test before every release on the weakest device available
(a low-end phone, Android 7.0+, 2 GB RAM or less if possible):

- [ ] Cold start to start screen < 2 s; no white-screen hang.
- [ ] Play a full match vs hard AI: no visible stutter when the AI
      moves, no frame drop during the pawn hop / star pulse.
- [ ] Hard AI move time feels instant (no "frozen" pause > 0.5 s).
- [ ] Place walls rapidly in wall-preview mode: preview appears
      immediately, no lag between tap and highlight.
- [ ] Rotate / background / resume the app mid-match: state intact,
      timer behaves sensibly, no crash.
- [ ] APK size < 40 MB; installed size reasonable; app runs with
      < 150 MB RAM during play (check in Android Studio profiler).
- [ ] Works on Android 7.0 (minSdk) — do not raise minSdk without a
      reason, it cuts off the cheapest phones.
- [ ] Sounds play without delay or crackle; mute setting respected.
- [ ] No crash after 10 consecutive matches (no state accumulation).

## 5. If performance is bad — fix in this order
1. Reduce hard-AI pruned walls 10 → 6.
2. Cache `distanceToGoal` results inside one AI turn instead of
   recomputing per candidate (only if profiling shows BFS dominating).
3. Reduce animation work (fewer simultaneous pulses).
4. Only as a last resort: reduce AI depth (hard 2-ply → 1-ply).
   Never "fix" slowness by removing the BFS no-path wall rule — that
   rule is a correctness rule, not a performance knob.
