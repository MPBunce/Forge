# Forge for Android

Kotlin / Jetpack Compose port of the iOS Forge lifting tracker (`../ios`). Package `com.mpbunce.forge`, minSdk 26.
This is a **trimmed first pass**: the lifting loop works end to end; much of the iOS app is not ported yet.

## Build

Needs JDK 17 and the Android SDK (platform 34). From this folder:

```
gradle assembleDebug testDebugUnitTest
```

Set the SDK path in `local.properties` (`sdk.dir=...`, git-ignored). The debug APK lands in `app/build/outputs/apk/debug/`.

## What's ported

- Programs: 5/3/1, 5/3/1 Big But Boring, Greyskull LP, Push Pull Legs, Upper Lower (4 day), Full Body (3 day). Training-max programs take their maxes from Settings and round weights to loadable plates.
- Cycles → training days → exercises → sets (Room). Tap a set to cycle not started → done → failed; edit weight and reps; add or remove sets and exercises; finish a day.
- Last weight used carries into the next session; double progression ("hit the top of the range, add weight next time").
- Personal bests by estimated one-rep max (Epley), bodyweight and timed-hold handling, new-PB detection when a workout is finished.
- Plate calculator and warm-up ramp, rest timer (+30s / skip), kg/lbs per cycle, bar and plate settings.
- Progress tab: estimated-1RM line charts per lift, strength goals (starter goals that tick themselves off from logged sets, plus your own), personal bests and per-lift history.
- Today tab: **Daily work** (presets or custom exercises; total-reps, ladder and sets methods; quick-add and exact logging; reorder and remove) and a **Steps** card with a daily goal (setting) and a 7-day chart. Steps use the phone's own step sensor (activity-recognition permission); a day's count is the counter minus where it stood when the day began. The emulator has no step sensor, so the steps path is covered by unit tests only, not run on a device.
- **Running** (Today › Running): the four built-in plans (Couch to 5K, 5K to 10K, Half Marathon, Hybrid Runs) with per-run tick-off and optional distance and time, race results with pace and personal bests per distance, one-off run log, and the running goals on the Goals tab (finish each distance, then a top-5% time) that tick themselves off from logged races. Finishing a race session with a time also logs the race.
- First-launch quote screen (the Farnese Hercules and the Carrel quote; once, tap or wait 3 seconds).
- Looks like the iOS app: system blue, grouped grey background, flat rows, large page titles, four tabs (Today, Training, Progress, Settings) and edge-to-edge drawing behind the system bars. Follows the phone's light/dark setting.
- 51 unit tests (rounding, programs, progression, PBs, last weight, plates, warm-ups, daily work, steps, goals, running).

## Not ported (yet)

The other 14 programs (nSuns, Candito, Monolith, Arnold, Menzer, Upper/Lower variants, dumbbell programs), exercise swaps and custom templates, next-cycle training-max suggestions, the guided run timer, custom run plans and Health run import, stretching, challenges, the activity grids and streak badges, workout export, Forge Plus (purchase), Health import, home-screen widgets and Live Activity, demo data and iCloud sync.
