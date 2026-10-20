# Pickr

Personal NFL survivor sheet for the 2026 season. One phone, one set of picks, saved on the device. No account and no server.

Weeks 1–6 are final. Week 7 is the open week. Weeks 8–18 can be looked at any time, with or without earlier picks. Weeks 1–7 have spreads; later weeks leave that spot blank until a line is posted. A week cannot be picked until every earlier week has a pick, and weeks 8–18 stay look-only. The app opens on Week 1. Tap a selected team again to clear that week only. A hollow star on a team marks a favorite; filled yellow means it is one. Favorites sort under the selected game.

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

## Test

```bash
flutter test
```
