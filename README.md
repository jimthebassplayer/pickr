# Pickr

Personal NFL survivor sheet for the 2026 season. One phone, one set of picks, saved on the device. No account and no server.

Weeks 1–11 are final. Week 12 is in progress: the Wednesday and Thursday games have scores, and the rest of the slate is still open. Weeks 13–18 can be looked at any time, with or without earlier picks. Weeks 1–7 and 9–12 have spreads; week 8 and later weeks without a posted line leave that spot blank. A week cannot be picked until every earlier week has a pick, and weeks 12–18 stay look-only. The app opens on Week 1. Tap a selected team again to clear that week only. A hollow star on a team marks a favorite; filled yellow means it is one. The current pick floats to the top, then starred matchups; below that, unused favorites sort first, largest line first, and unused underdogs follow, smallest line first.

When a week ends, add that week's scores in `lib/data/schedule.dart` and set `currentWeek` in `lib/data/season.dart` to the next week. When you add a week's spreads, also add its source and pull time to `spreadSources` in `lib/data/schedule.dart`; the sheet shows that note above the matchups.

A picked team that ties counts as a loss (`tieCountsAsLoss` in `lib/data/season.dart`). Team records show ties, e.g. (3-1-1).

## Run

```bash
cd ~/flutterApps/pickr
flutter pub get
flutter run
```

iOS Simulator:

```bash
open -a Simulator
flutter devices
flutter run -d <device-id>
```

Android emulator:

```bash
flutter emulators
flutter emulators --launch <emulator-id>
flutter run -d <emulator-id>
```

## Leagues (local Supabase)

Sign-in, create league, and join league talk to Supabase. With no config the app opens straight to the personal sheet as before.

```bash
supabase start                 # local stack (Docker)
supabase migration up --local  # apply new migrations, keeps data
cp config/local.example.json config/local.json
# paste PUBLISHABLE_KEY from `supabase status` into config/local.json
flutter run --dart-define-from-file=config/local.json
```

`config/local.json` is gitignored. On the Android emulator the app swaps `127.0.0.1` for `10.0.2.2` automatically.

Sign-in uses a 6-digit email code. Locally the email lands in Mailpit at http://127.0.0.1:54324. The templates are in `supabase/templates/`, and you need to run `supabase stop && supabase start` after changing them.

End-to-end check against the local stack:

```bash
flutter test integration_test/join_league_e2e_test.dart -d <device> \
  --dart-define-from-file=config/local.json \
  --dart-define=E2E_EMAIL=bo@pickr.test --dart-define=E2E_JOIN_CODE=<code>
```

## Test

```bash
flutter test
```
