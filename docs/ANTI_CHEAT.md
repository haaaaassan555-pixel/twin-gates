# Anti-Cheat — Twin Gates (Phase 17)

> Applies to future online play. Local play (vs computer / same device)
> needs no anti-cheat: there is nobody to cheat against. All enforcement
> happens on the server; the client only reports and displays.

## 1. Principles

1. **Never trust the client.** The server re-validates everything
   (see `docs/ADMIN_SECURITY.md` §2).
2. **Reject, don't "fix".** An illegal action is refused and logged;
   the server never silently corrects it into a legal one.
3. **Punish patterns, not single mistakes.** One illegal tap can be a
   bug or a laggy finger. Repeated illegal actions are cheating.
4. **Evidence before punishment.** Bans use the replay log + server
   counter, not a single player's accusation.

## 2. Rules

### 2.1 Illegal move / wall rejection
- Every submitted action must pass server-side
  `validateAction(action, player)` (same checks as the client:
  correct turn, move in `legalMoves`, wall passes `wallError`
  including the BFS no-path rule).
- Rejected action → state unchanged, client receives an error, the
  attempt is logged with match ID, player ID, action, and timestamp.
- The client-side `cheatAttempts` counter in `TwinGatesGame` counts
  illegal calls to `applyMove`/`applyWall` locally (audit aid only).
  The server keeps its own authoritative counter per player — the
  client's number is never used for decisions.

### 2.2 Score / coin tampering detection
- Scores, coins, gems, XP and wall counts are computed/stored
  server-side only. Any client message that tries to set them is
  ignored and logged.
- Detection checks (run by the server after every match):
  - Final score does not match the score recomputed from the replay
    (stars × 10 + gates × 5 + start score).
  - Currency balance changed without a matching server transaction
    (match reward, shop purchase, admin grant, daily reward).
  - Match result reported by the client differs from the server's
    result.
- A mismatch freezes the reward for that match and flags the account
  for review. It does not auto-ban.

### 2.3 Timer enforcement (server-side)
- The 90-second turn timer runs on the server clock, not the phone's.
- A move received after the server deadline is rejected; the server
  applies `passTurn()` and the turn switches.
- The client timer is display only. Changing the phone clock, or
  sending "my timer had not run out", changes nothing.
- Repeated "just too late" moves from one player (e.g. always arriving
  1–2 s after the deadline) are logged as a timing-abuse pattern.

### 2.4 Rate limits
- Maximum actions per match: a 7×7 game cannot legitimately need more
  than a few hundred actions; cap submissions per match (e.g. 500)
  and per minute per player (e.g. 60). Above the cap → temporary
  block + log.
- Maximum matches started per hour per account (e.g. 30) and logins
  per hour per device, to stop farming/botting.
- Chat messages per minute per player capped (e.g. 20); above the cap
  → muted for a short period.
- Repeated failed logins → temporary lockout + admin-visible alert.

### 2.5 Replay verification
- Every online match stores a replay log in the format defined in
  `docs/ADMIN_SECURITY.md` §2.3.
- Verification (re-play from the start position with the same
  game-logic version) must reproduce every action as legal and the
  recorded result. Run automatically for:
  - every match a player reports,
  - every match with ≥ 1 rejected (illegal) action,
  - a random sample of matches each day.
- A failed verification freezes that match's rewards and queues the
  account for human review.

### 2.6 Reporting & blocking flow (players)
1. In the match / profile screen, a player taps **Report** and picks a
   reason: cheating, abusive chat/name, harassment, other.
2. The report attaches the match replay ID (or chat log) automatically
   — the reporter writes nothing except the reason.
3. The reported player is **not** told who reported them.
4. Admin reviews the replay/evidence in the admin panel
   (`docs/ADMIN_SECURITY.md` §1): dismiss, warn, mute, suspend, or ban.
5. **Block:** any player can block another player; blocked players
   cannot chat with, invite, or be matched with the blocker.
6. False reporting is itself tracked: many dismissed reports from one
   account → a warning to that account.

## 3. Escalation ladder

| Level | Trigger | Action |
|---|---|---|
| 1 — Log | 1 illegal action in a match | Logged only; player sees a normal "illegal move" message. |
| 2 — Warn | 3 illegal actions in one match, or 5 in a day | In-app warning message. |
| 3 — Match penalty | 5 illegal actions in one match | Match forfeited; no rewards. |
| 4 — Temporary suspension | Repeated level-3 in a week, or confirmed score tampering | Account suspended 24 h → 7 days (admin decides). |
| 5 — Permanent ban | Confirmed tampering after suspension, botting, or payment fraud | Permanent ban (admin only, with replay evidence attached). |

No level is automatic except 1–3 (mechanical, server-enforced).
Levels 4–5 always need a human admin decision with evidence.

## 4. Status

| Item | Status |
|---|---|
| Client hook (`validateAction`, `cheatAttempts`) | Done — `lib/game_logic.dart` |
| Server-side validation, counters, rate limits | TODO — no server yet |
| Replay verification job | TODO — format defined |
| In-game Report / Block buttons | TODO — UI not built |
| Escalation ladder enforcement | TODO — needs admin panel |
