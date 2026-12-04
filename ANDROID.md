# Android build (work in progress)

This branch ports YARG Real Guitar to Android (arm64, Android 7.1+ / API 25).
It is phase 1 of the port: the goal is a build that installs, reaches the main
menu and plays songs with a controller or keyboard. Touch gameplay, a system
folder picker and Real Guitar input on Android come later.

## What you need

- Unity **6000.6.12f1** with **Android Build Support** (including the bundled
  OpenJDK, Android SDK & NDK tools; the NDK is r27c).
- CMake 3.25+ and Ninja (`brew install cmake ninja` on macOS).
- An arm64 Android phone or tablet with USB debugging on.

## 1. Build the native libraries

```sh
scripts/android/build-native-libs.sh
```

This puts these files in `Assets/Plugins/Android/libs/arm64-v8a/`:

| File | Source |
|---|---|
| `libyarg_audio.so` | built from `Native/YargAudio` |
| `libSTB2CSharp.so` | built from `YARG.Core/STB2CSharp` |
| `libsqlite3.so` | built from the SQLite amalgamation (public domain) |
| `libbass.so`, `libbassmix.so`, `libbass_fx.so`, `libbassopus.so` | downloaded from [un4seen.com](https://www.un4seen.com/) |

BASS is free for non-commercial use only. Publishing a paid or ad-supported
build needs a BASS license from un4seen.

The script finds the NDK that Unity installs next to the editor (the version in
`ProjectSettings/ProjectVersion.txt`). Set `ANDROID_NDK_HOME` to use another
one; build with Unity's NDK so the libraries match the player.

## 2. Build the APK

1. Open the project in Unity 6000.6.12f1.
2. File → Build Profiles → Android → Switch Platform.
3. Check that Unity imported the `.so` files in
   `Assets/Plugins/Android/libs/arm64-v8a` with platform **Android** and CPU
   **ARM64** (select one and look at the Inspector).
4. Build, or Build And Run with the phone connected.

Or from the command line (macOS):

```sh
scripts/android/build-apk.sh
```

This writes `Builds/Android/YARG.apk` (a development build signed with the
debug key) and logs to `Builds/android-build.log`. NuGet packages
(`Assets/Packages`) are not in git; on a fresh checkout the script first opens
the project once with `-ignorecompilererrors` so NuGetForUnity can restore them,
since a batch build would otherwise stop at the missing-package compile errors.

Install it with `adb install -r Builds/Android/YARG.apk`.

Player settings already set on this branch: package `in.yarg.game.android`,
IL2CPP, ARM64 only, landscape only.

## 3. Add songs

The app scans `Android/data/in.yarg.game.android/files/Songs` on the phone's
shared storage automatically. Copy song folders there over USB (on macOS use
Android File Transfer or `adb push <folder> /sdcard/Android/data/in.yarg.game.android/files/Songs/`).

## What's different on Android

- Desktop-only native plugins (BASS desktop builds, WASAPI, ASIO, Discord,
  LibUSB, VLC, desktop SQLite and image libraries) are excluded from Android
  builds through their import settings.
- Background videos use Unity's VideoPlayer instead of VLC (the existing
  fallback), so only formats Android can decode will play.
- Real Guitar input (WASAPI/ASIO) is not available yet.

## Known gaps

- Builds, but not yet run on a device. Expect runtime issues to fix on the
  first device run (check `adb logcat -s Unity`).
- No touch controls for gameplay; menus need a controller, keyboard or mouse.
- The "Open folder" buttons copy the path to the clipboard instead.
