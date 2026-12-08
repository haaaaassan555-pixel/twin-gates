# Admin & Security — Twin Gates (Phases 16–17)

> Checklist only — no code, no admin panel built yet. This document defines
> what the future admin panel and server must do before online play
> (friends, online matches, tournaments) can launch. Local/offline play
> needs none of this.

## 1. Admin panel checklist

The admin panel is a separate, access-controlled web dashboard — never part
of the game client, never shipped in the APK. Only Abdo (owner) and people
he explicitly appoints may access it, with their own login (not the game's
player login).

### Accounts
- [ ] List/search all player accounts (by name, ID, join date, last active).
- [ ] View one account: profile, stats, currency balances, match history,
      report history, ban/suspension history.
- [ ] Suspend an account temporarily (with reason + expiry) and unsuspend.
- [ ] Ban an account permanently (with reason); banned accounts cannot log
      in or join matches.
- [ ] Reset a player's password / unlink a device, only on a verified
      request from the account owner.
- [ ] Delete an account on request (privacy: erase personal data, keep
      anonymised match stats only if the privacy policy allows it).

### Reports & moderation
- [ ] Inbox of player reports (cheating, abusive name/chat, harassment),
      each linked to the match replay and chat log.
- [ ] Accept / dismiss a report, with a note; the reporter gets a short
      outcome message ("we reviewed it, thanks").
- [ ] Block/mute: admin can mute a player's chat, or block a player from
      contacting another player, after a report.
- [ ] Escalation: 3+ confirmed reports against one player → automatic
      review queue, not automatic ban (a human decides).

### Tournaments, challenges, rewards, shop
- [ ] Create/edit/cancel tournaments (entry, dates, prize, max players).
- [ ] Create daily/weekly challenges and event rewards.
- [ ] Manage shop items (characters, boards, wall skins): add, price
      (coins/gems), enable/disable, limited-time offers.
- [ ] Grant or revoke currency/items manually (compensation for a bug or
      a support case) — every grant is logged with admin name + reason.
- [ ] View and refund a purchase on a verified payment problem.

### Usage stats (read-only dashboards)
- [ ] Daily/monthly active players, new installs, retention (day 1/7/30).
- [ ] Matches played per day, average match length, abandon rate.
- [ ] Revenue: shop sales by item, currency earned vs spent.
- [ ] Errors/crashes per version, and cheat-attempt counts per day
      (from the server-side counter, never from client reports).
- [ ] Top reported players and most-reported reasons.

### Admin security rules
- [ ] Admin logins use a strong unique password + a second factor (2FA).
- [ ] Every admin action is logged (who, what, when, on which account).
- [ ] Admins cannot see player passwords and cannot change another
      admin's rights without owner approval.
- [ ] Admin panel is only reachable over HTTPS, and login attempts are
      rate-limited and logged.

## 2. Server-side validation rules

The golden rule: **the client is never trusted.** The phone app is a
display + input device; the server owns the truth. Every rule below is
mandatory before any online mode ships.

### 2.1 Every action is re-validated server-side
- The server keeps its own authoritative `TwinGatesGame` per match.
- For every action a client submits, the server calls the same checks
  as the client: `validateAction(action, player)` / `isLegalAction`
  in `lib/game_logic.dart` — turn ownership, `legalMoves`, and
  `wallError` (including the BFS rule: a wall must never close every
  path to a goal row for either player).
- If validation fails: reject the action, do **not** change state, log
  the attempt, increment the server-side cheat counter for that player.
- The server never applies an action the client claims is legal without
  running these checks first. The client-side check exists only to give
  instant feedback (glow, preview); it is not a security boundary.

### 2.2 Never trust client scores, coins, or timers
- **Scores:** stars (+10), gates (+5), win bonus are computed by the
  server from the validated move sequence. A client-reported score is
  ignored.
- **Coins/gems/XP:** balances live in the server database. The client
  may display them; it may never set them. Every grant/spend is a
  server transaction with a reason (match reward, shop purchase, admin
  grant, daily reward).
- **Timer:** the 90-second turn timer is enforced by the server clock.
  A move arriving after the server's deadline is rejected and the turn
  passes (`passTurn()` on the server). A client claiming "I moved in
  time" is not evidence.
- **Walls remaining / stars collected:** derived from server state,
  never from a client field.
- **Match result:** the winner is decided by the server's game state
  (pawn reached the goal row), never by a client "I won" message.
  Rewards are paid only after the server confirms the result.

### 2.3 Replay log format (every online match)
Every online match must store an append-only replay log so any disputed
match can be re-played and verified move by move. Minimum fields:

| Field | Meaning |
|---|---|
| `match_id` | Unique match ID (server-generated). |
| `version` | Game-logic version, e.g. `1.2.0+3` (rules must not change mid-match). |
| `player_teal` / `player_gold` | Account IDs, not display names. |
| `started_at` / `ended_at` | Server timestamps (UTC). |
| `seed` | Random seed if any randomness is used (AI difficulty, events). |
| `events[]` | Ordered list, one entry per action. |
| `result` | Winner account ID, or `draw`/`abandoned`, plus reason. |
| `server_checksum` | Hash of the event list, to detect tampering. |

Each event in `events[]`:

| Field | Meaning |
|---|---|
| `n` | Sequence number (0, 1, 2, …). No gaps, no duplicates. |
| `t` | Server timestamp of receipt. |
| `player` | `teal` or `gold`. Must equal the player whose turn it is. |
| `type` | `move`, `wall`, `pass` (timer expiry), `resign`. |
| `to` | For a move: `[row, col]`. |
| `wall` | For a wall: `[row, col, "h" \| "v"]`. |
| `legal` | `true`/`false` — result of server-side `validateAction`. |
| `state_hash` | Hash of the server game state after the event (optional but recommended). |

Verification procedure: start from the initial position, replay the
events in order with the same game-logic code, and confirm every event
was legal, every `state_hash` matches, and the final state produces the
recorded `result`. Any mismatch = the match is flagged for review and
its rewards are frozen.

### 2.4 Data & transport
- [ ] All client↔server traffic over HTTPS/WSS only; no plain HTTP.
- [ ] Players authenticate with a server-issued token; the token is
      never stored in plain text on the device beyond the platform's
      secure storage.
- [ ] Passwords (if any) are hashed server-side with a modern algorithm
      (never MD5/SHA-1, never plain text).
- [ ] Personal data (name, email) is collected only as the privacy
      policy states, and can be exported/deleted on request.
- [ ] Backups of the server database exist and are tested (restore at
      least once before launch).
- [ ] Secrets (API keys, signing keys, DB passwords) are never committed
      to GitHub — see `docs/PUBLISHING_CHECKLIST.md` (keystore rule).

## 3. Status

| Item | Status |
|---|---|
| Client-side validation hook (`validateAction` / `isLegalAction`, `cheatAttempts`) | Done — `lib/game_logic.dart` (v1.2.0+3) |
| Server (authoritative game state) | TODO — no server exists yet |
| Admin panel | TODO — checklist only, not built |
| Replay log storage + verification | TODO — format defined above |
| Privacy policy | TODO — see `docs/PUBLISHING_CHECKLIST.md` |
