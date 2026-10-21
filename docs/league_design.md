# League design (draft)

Status: draft. The migration `supabase/migrations/20261021120838_league_rules_rebuys_money.sql` has not been applied to any remote project.

## Goals

- A shared survivor league on top of the single-phone sheet.
- Every rule is a league setting with a default. Nothing is hard-coded in the app.
- Clients only read. Every write goes through a checked database function.
- No one sees another member's pick until that pick is locked.

## Schema

### `leagues` (extended)

| Column | Default | Meaning |
| --- | --- | --- |
| `season` | 2026 | Which season's `games` this league uses |
| `tie_counts_as_loss` | `true` | A picked team that ties is a loss |
| `max_rebuys` | 1 | Rebuys allowed per member |
| `last_rebuy_week` | 5 | Last week a rebuy can be approved |
| `entry_fee` | 0.00 | Shown to members; recorded in the ledger by an admin |
| `rebuy_fee` | 0.00 | Charged automatically when a rebuy is approved |
| `lock_mode` | `per_game` | Weekly lock rule, see **Lock rules** |
| `wipeout_rule` | `split` | What happens when everyone left is knocked out in the same week; see **Wipeouts** |
| `first_week` | 1 | First week the league plays; earlier weeks are never counted as missed |
| `lock_at` | null | League start. Joining closes after this time |
| `locked_at` | null | Set when an admin locks the league (roster frozen) |

These defaults mirror the app's settings (for example `tieCountsAsLoss` in `lib/data/season.dart`). An admin can change any of them with `update_league_rules`.

### `games` (global)

One row per NFL game: `season, week, away, home, kickoff, away_score, home_score, spread` (away side, like the app), `spread_source, spread_updated_at, site_note, is_international`. The import job sets `is_international` for games played outside the US (London, Germany, Brazil, and so on). Any signed-in user can read it. Only the service role (a weekly import job) can write it. A team can appear only once per week.

### `picks` (extended)

The table adds `result_override` (`win`/`loss`/`tie`), `override_by`, `override_note`, and `override_at` for admin corrections.

### Derived results

- `pick_result(league, week, team, override)` returns `pending`, `win`, `loss`, or `tie`. It is computed from `games` and the league's tie rule, and an override takes priority.
- The `pick_results` view uses the caller's permissions, so it shows only the picks the caller can see.
- `member_status(league)` returns, for each member: `losses`, `missed`, `rebuys`, `lives_used`, and `alive`. It is computed each time, not stored. It goes through the weeks in order starting at `first_week`:
  - A member starts with 1 life. A rebuy approved for week N adds a life from week N on.
  - While a member is alive, a lost pick uses a life, and so does a **missed week**: no pick once the week's pick deadline has passed.
  - Weeks spent out don't count, so a rebuy isn't eaten by the weeks the member sat out.

### `week_locks`

Used by `manual` mode. Each row holds `league, week, locked_at, locked_by` and is set with `lock_week`. Members can read it.

### `rebuys`

Each row records `league, user, week, approved_by, approved_at, paid`. Members see their own rebuys; admins see all of them.

### `league_rebuy_prices`

Each row holds `league, rebuy_number, price` and sets tiered rebuy prices. `approve_rebuy` charges the price for the member's nth rebuy. If there's no tier for that number, it uses `leagues.rebuy_fee`. The default is no tiers, `max_rebuys` = 1, and a single rebuy at `rebuy_fee`. Admins set tiers with `set_rebuy_price(league, n, price)`; a null price removes the tier. Members can read the prices.

### `money_ledger`

Each row records `league, user, kind (entry | rebuy | payout | adjustment), amount, paid, paid_at, rebuy_id, recorded_by, note, created_at`. Members see their own rows; admins see every row. Approving a rebuy adds a `rebuy` row at that tier's price, noted as "Rebuy #n for week w". Amounts are always positive; `kind` says which way the money moves.

### Prize pool

Any member can call `prize_pool(league)`. It returns:
- `entry_recorded`, `rebuy_recorded`, and `pool_recorded`: totals of every recorded row, paid or not;
- `entry_collected`, `rebuy_collected`, and `pool_collected`: totals of rows marked paid;
- `payouts_recorded` and `payouts_paid`: payouts, shown separately and **not** subtracted from the pool;
- `adjustments`: a separate total.

### Push reminders (groundwork only)

- **`device_tokens`:** each row holds `token` (the FCM registration token), `user_id`, `platform` (ios / android / web), and `updated_at`. You can read only your own rows. Register a device with `register_device_token(token, platform)`; a reused token moves to the current user. Remove it with `unregister_device_token(token)`.
- **`notification_prefs`:** each row holds `user_id`, `pick_reminders` (default on), and `reminder_minutes` (default `{1440, 60}`, meaning 24 hours and 1 hour before). A user with no row gets the defaults. Change them with `set_notification_prefs(reminders, minutes_before)`.

Planned flow (not built yet):
1. The app uses `firebase_messaging`. FCM covers Android directly and iOS through APNs, which needs an APNs key uploaded to Firebase. After sign-in, and whenever the token refreshes, the app calls `register_device_token`.
2. A Supabase cron job (`pg_cron` plus `pg_net`, or a scheduled Edge Function) runs every 5–15 minutes.
3. For each league week it reads `week_pick_deadline` and finds members who are alive, have no pick, and have reminders on. Because the default `per_game` deadline is the week's last kickoff, the reminder should also mention the next kickoff.
4. A reminder goes out when a deadline falls within one of the user's offsets (24 hours, 1 hour). A `notification_log (user, league, week, offset)` table, still to be added, stops duplicate sends.
5. The Edge Function sends through the FCM HTTP v1 API using a service account kept in Supabase secrets. Tokens that come back unregistered are deleted.

## Functions

Member functions:
- `submit_pick`
- `join_league`
- `member_status`
- `week_pick_counts(league, week)`: each team and how many members picked it
- `week_pick_players(league, week, team)`: display names and results for one team
- `prize_pool(league)`: the pot totals (see Prize pool)
- `register_device_token`, `unregister_device_token`, `set_notification_prefs`: push reminder setup

Admin-only functions (each checks `require_league_admin`):
- `lock_week(league, week, time default now())`: for `manual` mode. Passing null clears the lock.
- `update_league_rules`: a null argument leaves that setting unchanged. It can also set `current_week` and lock or unlock the league.
- `record_payment`
- `set_payment_paid`
- `approve_rebuy`: enforces `max_rebuys` and `last_rebuy_week`, and the member must be out.
- `override_pick_result`: locked picks only. Passing null clears the override.
- `week_pick_status`: who has picked, and when, without the team.
- `set_rebuy_price`: sets the tiered rebuy prices.
- `remove_member`: deletes the member's picks and rebuys but keeps their ledger rows.
- `set_member_role`: a league always keeps at least one admin.

## Lock rules

**Default `per_game`:** a player can make or change their pick any time until the game of the team they **currently hold** kicks off. At that moment the pick locks and becomes visible to the league. This runs through Monday night. A player with no pick can still take a Monday team, as long as it's unused, until that game starts.

**Missed week:** if a player still has no pick when the week's **last** game kicks off, that week counts as a loss and uses a life. A player with no lives left is out.

**League-wide modes** lock every pick in the week at one time, and every pick becomes visible at that time:

| Mode | Week locks at |
| --- | --- |
| `before_first_game` | the week's first kickoff |
| `before_thursday` | the first Thursday kickoff |
| `before_saturday` | the first Saturday kickoff |
| `before_sunday` | the first Sunday kickoff, international games included |
| `before_sunday_us` | the first Sunday kickoff that isn't international |
| `manual` | whenever an admin locks it with `lock_week`; until then it works like `per_game` |

In every mode, a pick also locks at its own game's kickoff if that comes first. So a Thursday pick under `before_sunday` locks on Thursday and shows on Thursday.

**How the lock time is worked out** (`week_lock_time`, from the `games` kickoff times):
- Days are judged in US Eastern time.
- **Fallback:** if the chosen day has no games, the week locks at the first game on a later day. With no Saturday games, `before_saturday` locks at the first Sunday kickoff (London if there is one). With no Thursday game, `before_thursday` locks at the next game, which could be on Friday.
- "Later" is measured from the week's first game day, so a Wednesday opener (Christmas, Week 1) counts as the start of the week.
- `before_sunday_us` skips only international games on Sunday. If every Sunday game is international, it falls to Monday.
- The missed-week deadline (`week_pick_deadline`) is the league-wide lock if there is one, otherwise the last kickoff. Under a league-wide lock nothing can be picked after that time, so a player with no pick is out at that point.
- `pick_lock_time` is the earlier of the pick's own kickoff and the week's lock time. `submit_pick` and pick visibility both use it.

**Edge cases**
- A team on bye can't be picked.
- Changing a pick needs both the current team and the new team to be unlocked.
- Once a week's last game starts, every team is locked, so no late picks are possible.
- A league that starts mid-season sets `first_week` so the earlier weeks don't count as missed.

`submit_pick` now:
- rejects a team with no game that week;
- rejects a pick once it has locked (game started or week locked), and rejects changing a pick that is already locked;
- no longer requires every earlier week to have a pick, because a missed week is a loss instead;
- rejects members who are out;
- rejects a team already used in **any** other week. It no longer silently deletes later picks.

## Visibility (RLS)

- Picks: you see your own. Everyone else, **admins included**, sees a pick only after it locks (`pick_is_locked`). Admins play blind.
- Admins can call `week_pick_status(league, week)`, which returns each member's `has_picked` and `picked_at` but **never the team**, so an admin can chase people who haven't picked.
- `override_pick_result` works only on locked picks.
- The aggregate functions count only locked picks, so the totals don't reveal picks before kickoff.
- `games`: any signed-in user can read; no client can write.
- `rebuys` and `money_ledger`: you see your own rows; admins see all.
- All tables block client insert, update, and delete.

## Locked-week screen

Once a week is locked (or game by game under `per_game`):

1. **Your matchup on top.** It's the same card as before lock, with your team highlighted and its result once final.
2. **Below it: every matchup where any member picked either team.** Sort by total picks, highest first.
3. The cards look like the pre-lock cards: team names, records, and spread. The area that showed the **last 2 results** now shows **the pick count for each team** (for example "4 picks"). Teams nobody picked show nothing.
4. **Tapping a pick count** opens a sheet listing those players' display names, with a ✓ or ✕ once the game is final (`week_pick_players`).
5. The data comes from one `week_pick_counts` call joined with `games` on the client. The player list is fetched only when someone taps.
6. Games that haven't locked yet show no counts.

## Wipeouts

A **wipeout** is a week where two or more members are alive going in, every one of them loses or misses, and every one of them would be out. `member_status` checks the league week by week and applies `wipeout_rule`:

| Rule | Result |
| --- | --- |
| `split` (default) | The losses stand. Everyone knocked out that week is flagged `co_winner` and they share the win |
| `revive` | That week's losses are ignored for those members, so they survive and go on to the next week. There's no charge and no rebuy is used |
| `admin_decides` | An admin calls `resolve_wipeout(league, week, 'split' or 'revive')`, and the choice is stored in `wipeout_resolutions`. Until then those members stay alive with `wipeout_pending = true`. A null choice clears the decision |

- `member_status` adds `co_winner`, `wipeout_week`, and `wipeout_pending` for each member.
- A game that hasn't finished doesn't count as a loss, so a wipeout is decided only once every alive member's result is final. A missed pick counts once its deadline passes.
- A member who still has a life left after losing isn't "out", so that week isn't a wipeout.
- There's no paid second chance; a wipeout never charges anyone. Rebuys stay their own feature.

## Future ideas

- **Consolation league:** once a set percentage of members is out, an admin can start a consolation league for the eliminated players, beginning the next week. It would have its own smaller pool and entry fee, kept separate from the main pot, with the same rules engine and its own `leagues` row linked to the parent league.

## Open questions

- **Late joiners:** does someone joining mid-season start at the current week (`first_week` is league-wide right now), or lose a life for each week they missed?
- **Rebuys:** which week does a rebuy re-enter? Does the member keep the teams they already used? Must it be paid before it's approved? Should tier prices be locked once the season starts?
- **Multiple admins:** are all admins equal? Should rule changes be locked once the league starts? Should there be an audit log of admin actions?
- **Payouts:** winner takes all, or a split? What if several survive week 18?
- **Payment methods:** is the ledger only a record (Venmo, cash) or connected to a payment service? Who confirms "paid"?
- **Ties:** league-wide only (current design), or also an option per week?
- **Games import:** which source and schedule fill `games` (scores and spreads)? The import needs a service-role job, and the app's local `schedule.dart` should eventually read from it.
