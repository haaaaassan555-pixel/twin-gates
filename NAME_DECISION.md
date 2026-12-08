# Twin Gates — Final Name Decision (Phase 1)

**Date:** 8 Dec 2026
**Status:** Proposal — Abdo to pick one. Nothing renamed yet: package (`twin_gates`)
and repo (`twin-gates`) stay as they are until a name is chosen.

## Why rename?

The current temporary name is **not safe to ship**:

- **"Twin Gates" is already an existing Android game** — "TWIN GATES" by
  THOUSAND GAMES (2016, package `net.thousandgames.twingates`), a reflex
  game about matching balls to gates, plus a sequel "TWIN GATES 2"
  (2017). Same store, same English name, different game — a real clash.
- The Arabic name **"سباق البوّابتين"** has no exact match found, but it is
  tied to the clashing English name, so it should change together with it.

## Quick store checks (8 Dec 2026, web search only)

| Name searched | Result |
|---|---|
| "Twin Gates" | **Clash** — existing Android game (2016) + sequel |
| "Gate Race" | Crowded — Text Gate Race, Gem Gate Race, Gate Rush: Number Runner, Snail Race: Gate Rush, Arabic Letter Gate Race |
| "Foxgate" | Used — "FoxGate AntiVPN", a Minecraft server plugin (different field, but the word is taken) |
| "Crossgate" / "Cross Gate" | Taken — "Cross Gate: Adventure" RPG on Google Play |
| "Victory Gate" | Taken — "Football Victory Gate" arcade app |

> ⚠️ **This is NOT legal trademark verification.** These were quick web
> searches for obvious store clashes only. Before publishing, check the
> chosen name on Google Play + App Store search and, if the game earns
> money, a trademark register (e.g. OMPIC in Morocco / EUIPO / USPTO)
> or a lawyer. A name can still be refused by a store even if no clash
> shows up here.

## Option 1 — ⭐ RECOMMENDED

- **Arabic:** سباق الثعلب والذئب
- **English:** Fox & Wolf: Gate Duel
- **Rationale:** The fox-vs-wolf duel is the game's identity (default
  matchup, player cards, portraits) and the "Fox & Wolf" prefix makes
  the name unique and searchable, unlike generic "Gate" names. Works in
  Arabic and English, and still fits the 6-character roster (fox is the
  hero, wolf the rival).
- **Check note:** No exact "Fox & Wolf: Gate Duel" game found in the
  quick searches above; the "Gate Race/Duel" field is crowded, but the
  full name is distinctive. Re-verify on Google Play before publishing.

## Option 2

- **Arabic:** العبور الذهبي
- **English:** Golden Crossing
- **Rationale:** Original and evocative — the whole game is about
  crossing to the other side while blocking your opponent. Short,
  premium-sounding, no animal needed, easy to brand with the gold
  design. Less descriptive of the "gates/walls" mechanic, so the
  subtitle/tagline must explain the game.
- **Check note:** No obvious board-game clash found in a quick search,
  but this exact phrase was not exhaustively checked — verify on
  Google Play before publishing.

## Option 3

- **Arabic:** سباق الحواجز
- **English:** Barrier Race
- **Rationale:** Describes the game's real mechanic — racing while
  placing barriers — which no competitor name does. Simple Arabic,
  easy to remember, and honest about what makes the game different
  from Quoridor-likes.
- **Check note:** "Barrier" is a generic word; no exact "Barrier Race"
  board game found in a quick search, but verify on Google Play before
  publishing (generic words are harder to protect as a brand).

## Recommendation

**Option 1 — سباق الثعلب والذئب / Fox & Wolf: Gate Duel.**
It is the most distinctive, the most searchable, and the only option
that turns the game's actual characters into the brand. The logo
(`assets/images/logo.png`) was designed around exactly this identity:
fox + wolf + gates.

## After Abdo picks

1. Update the in-app title/home screen (another agent / UI pass).
2. Update `pubspec.yaml` description + README (not the package name).
3. Re-check the exact final name on Google Play + App Store search.
4. Only then consider the Play Store listing name.
