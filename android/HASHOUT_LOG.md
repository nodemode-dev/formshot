# android HASHOUT_LOG

Living log for the Android shell, _v0.24.0.

## The shell is FormPDF's, with FormShot's names

- refers-to: android/app/src/main/java/ai/nodemode/formshot/*.kt; android/app/build.gradle.kts; setup/build_android
- kind: decision
- logged: v0.24.0 · 2026-12-15

Copied from FormRig's copy of FormPDF's shell (the closest app: a Rust engine as a Python module behind a FastAPI
service), with the package `ai.nodemode.formshot`, the module `formshot_android`, the bridge `FormshotAndroid` and the
globals `__FORMSHOT_WINDOW_KEY`, `__formshotOpen` and `__formshotAndroidDone`. The window key is injected only for the
engine's own origin, at document start, under the name the desktop shell uses, so `window-key.ts` reads it unchanged.

## Saving to the device

- refers-to: MainActivity.kt :: Bridge.saveUrl, Bridge.saveData, offer; frontend/src/ui/android.ts
- kind: rationale
- logged: v0.24.0 · 2026-12-15

The window downloads by clicking an anchor with `download` set, to a signed URL of the service (exports) or to a blob
URL (the viewport picture, presets, key maps, UV layouts). A WebView can do neither, so on Android the window hands
service URLs to `saveUrl` (streamed from 127.0.0.1 after the person picks a place) and blob contents, base64, to
`saveData` (64 MiB at most). Only the engine's own origin is accepted.

## No capture permission

- refers-to: AndroidManifest.xml
- kind: decision
- logged: v0.24.0 · 2026-12-15

The sprint note asked for MediaProjection where the capture feature needs it. FormShot has no screen capture: its
"capture" commands save a scene's materials or lighting as presets, and its pictures come from its own renderer. So
the manifest asks for no capture permission and no foreground service; nothing desktop-only is lost here.

## Intake, saves and retries

- refers-to: MainActivity.kt; Engine.kt; Files.kt
- kind: change
- logged: v0.34.2 · 2026-12-25

An intent is taken once, not again when the system brings the app back. A failed save says so and removes the empty
document; after the process was ended during the save dialog the save cannot be finished, only reported. A failed
engine start is tried again at the next `onStart`. File names keep letters of any script. Kotlin type check only.
