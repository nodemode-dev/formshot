# FormShot for Android

The Android app is FormShot's own window and service, not a second app. Chaquopy runs the service (`backend/app`,
started by `backend/formshot_android.py`) inside the app on `127.0.0.1`, with FormShot's Rust engine built for
`aarch64-linux-android` as the `fsh_py` Python module, and an Android WebView shows the window from that address.

## Build

```bash
export ANDROID_SDK_ROOT=/path/to/android-sdk
setup/build_android            # release-dist/formshot-<version>-android-arm64.apk
```

`setup/build_android` builds the window, builds pydantic-core and fsh-py for arm64 with `setup/android_wheels.py`,
stages the service, the window and the material library under `android/staged/python`, writes the APK's notices with
`setup/notices_android.py`, and runs Gradle. Versions: AGP 8.13.2, Kotlin 2.2.21, Chaquopy 17.2.0, Gradle 8.14.3,
Python 3.13, NDK 28.2.13676358, Java 17; `minSdk 34`, `targetSdk 35`, ABI `arm64-v8a`. The APK is signed with the
family's release key from `FORMAI_ANDROID_KEYSTORE`, `FORMAI_ANDROID_KEYSTORE_PASSWORD`, `FORMAI_ANDROID_KEY_ALIAS` and
`FORMAI_ANDROID_KEY_PASSWORD` (`FORMSHOT_ANDROID_*` and `FORMPDF_ANDROID_*` are read as fallbacks), else with the
debug key.

## Files

- `MainActivity.kt` the WebView, `window.__FORM_PLATFORM__` (desktop, tablet or phone), files opened from other apps
  (`content:` only, copied into `FormShot/Inbox` with a 2 GiB cap), saving to the device, and the Termux bridge.
- `Engine.kt` starts the service once per process with the Keystore-unwrapped data key, publishes it to
  `EngineProvider` and clears it on stop, a failed start and an unexpected exit.
- `Files.kt` the app's file types (`.fshot` and the model formats) and the copies in and out.
- `EngineProvider.kt`, `Termux.kt`, `SecretKey.kt` the family's shared files, unchanged but for the package line.

## What Android does not do

Android does not let an app run a program it downloads or the device's shell, so the terminal, Claude Code, Codex,
OpenCode and Grok Build tabs, plugins, opening folders or an external editor, reading STEP and IGES (FormCAD's worker),
Open Image Denoise and movie files through ffmpeg say so in the app. Claude Code, Codex, OpenCode and Grok Build run in
Termux, and the dock's Termux tab starts the ones Termux has. FormShot has no screen capture feature, so no capture
permission is asked for. Rendering, materials, lighting, cameras, shots, import and export of the formats the engine
reads itself, the material library, the render farm's dispatcher and Chat through a language model provider work.
