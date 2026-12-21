# Forge

This folder holds both native builds of Forge:

| Folder | Platform | Language / UI | Status |
|---|---|---|---|
| [`ios/`](ios) | iOS | Swift / SwiftUI | Source of truth (clone of github.com/MPBunce/Forge) |
| [`android/`](android) | Android | Kotlin / Jetpack Compose | Ported (core). Builds, 51 unit tests pass, runs on the Pixel 5 emulator. Trimmed: see android/README.md |

The Android build is a port of the iOS app: same features, same rules, same look, rebuilt with
Android-native tools. When the two disagree, the iOS app is the reference.

`ios/` is its own git checkout. Commit and push iOS changes from inside it.
