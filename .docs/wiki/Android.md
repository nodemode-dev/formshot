# Android

FormShot for Android (new in 0.24.0) is not a second app. It is the same window, the same FastAPI service and the same Rust engine, packaged in a Kotlin shell: Chaquopy runs the service (`backend/app`, started by `backend/formshot_android.py`) inside the app on 127.0.0.1, the engine is built for `aarch64-linux-android` as the `fsh_py` Python module, and an Android WebView shows the window from that address. It installs on Android 14 (API 34) and later, arm64 only.

## Layout

| Path | What lives there |
|---|---|
| `android/README.md` | The build and what Android does not do |
| `android/build.gradle.kts`, `android/settings.gradle.kts`, `android/app/` | The Gradle project (AGP 8.13.2, Kotlin 2.2.21, Chaquopy 17.2.0, Gradle 8.14.3) |
| `android/app/src/main/java/ai/nodemode/formshot/MainActivity.kt` | The WebView, `window.__FORM_PLATFORM__` (desktop, tablet or phone), files opened from other apps, saving to the device, the Termux bridge |
| `android/app/src/main/java/ai/nodemode/formshot/Engine.kt` | Starts the service once per process with the Keystore-unwrapped data key and publishes it to `EngineProvider` |
| `android/app/src/main/java/ai/nodemode/formshot/Files.kt` | The app's file types (`.fshot` and the model formats) and the copies in and out |
| `android/app/src/main/java/ai/nodemode/formshot/EngineProvider.kt`, `android/app/src/main/java/ai/nodemode/formshot/Termux.kt`, `android/app/src/main/java/ai/nodemode/formshot/SecretKey.kt` | The family's shared files, unchanged but for the package line |
| `backend/formshot_android.py`, `backend/app/android.py` | The service's Android entry and its platform switches |
| `backend/requirements_android.txt` | The service's packages on Android; it must pin `fsh-py` at the engine's version |
| `setup/build_android`, `setup/android_wheels.py`, `setup/notices_android.py` | The build, the arm64 wheels no index publishes, and the APK's notices |
| `frontend/src/ui/android/` | The window's Android layouts |

## How the APK is built

`setup/build_android [VERSION]` builds release-dist/formshot-VERSION-android-arm64.apk (a build output, not in git); VERSION defaults to the one in `src-tauri/tauri.conf.json`. It needs Java 17, the Android SDK in `ANDROID_SDK_ROOT` (or `ANDROID_HOME`), Node 22, Python 3.13 as `python3.13` (Chaquopy's build Python must match the app's) and Rust with the `aarch64-linux-android` target, which it adds if missing. It installs NDK 28.2.13676358 unless `NDK_HOME` names one. The steps:

1. Build the window (`npm run build` in `frontend/`).
2. Build pydantic-core and `fsh-py` (the engine) as Android wheels with maturin, through `setup/android_wheels.py`.
3. Stage the service, the window and the material library under android/staged/python (ignored by git).
4. Write the APK's notices with `setup/notices_android.py`.
5. Run Gradle.

The APK is signed with the family's release key from `FORMAI_ANDROID_KEYSTORE`, `FORMAI_ANDROID_KEYSTORE_PASSWORD`, `FORMAI_ANDROID_KEY_ALIAS` and `FORMAI_ANDROID_KEY_PASSWORD` (`FORMSHOT_ANDROID_*` and `FORMPDF_ANDROID_*` are read as fallbacks), or with the debug key. In a release, FormCompiler runs the same script as the experimental `android` extra of its registry entry apps/formshot.json and attaches the APK.

## What works and what does not

Works: the engine and rendering, materials and the library, lighting, cameras, shots, import and export of the formats the engine reads itself, the render farm's dispatcher, and Chat through a language model provider. The window takes the desktop layout on a wide screen with a mouse, touch-sized controls on tablets and one column on phones.

Does not work, and says so in the app: the terminal, plugins, opening folders or an external editor, reading STEP and IGES (FormCAD's worker), Open Image Denoise and movie files through ffmpeg. Android does not let an app run a program it downloads.

**Termux.** Claude Code, Codex, OpenCode and Grok Build run in Termux. The dock's Termux tab starts the ones Termux has, or shows the two setup steps; Ollama is reached by its address.

**Opening and saving.** Files from other apps arrive as `content:` URIs and are copied into the app's FormShot/Inbox folder (2 GiB cap). Every save to the device (exports and pictures) goes through `ACTION_CREATE_DOCUMENT` (`offer` in `android/app/src/main/java/ai/nodemode/formshot/MainActivity.kt`), so the person picks the place and name in the system's file picker. Refusals for what Android cannot do are worded in `backend/app/android.py` and answered with HTTP 501.

**Other Form apps.** Apps signed with the same key find FormShot's engine and its MCP endpoint through `EngineProvider`.

## The contract

1. Android runs the desktop service unchanged; platform differences go in `backend/app/android.py` and the window's Android layer, never in a fork of a route.
2. Keep `backend/requirements_android.txt` pinned to the engine version; `setup/build_android` stops otherwise.
3. Every save goes through `ACTION_CREATE_DOCUMENT`; never write to shared storage directly.
4. A feature that needs a separate program must say so on Android instead of failing silently.

## Gotchas

- Not run in this repository: the APK build (FormCompiler builds it), a device, and Termux. The 0.24.0 checks ran `cargo check` of the engine module for `aarch64-linux-android`, the Android service on a desktop, and `./gradlew help`.
- A wrong `python3.13` (or none) stops the build at the start, by design.

## Related

[Architecture](Architecture) · [Agents and MCP](Agents-and-MCP) · [Releasing](Releasing)
