---
name: android-providers-menus
description: "Changes formshot's Android app (android/, backend/formshot_android.py, setup/build_android, setup/android_wheels.py), its language model providers and Chat through them (backend/app/agent/providers.py, cmd_providers.py, local_model.py, frontend/src/ui/providers/), the shared key store (backend/app/form_secrets.py, keys.py), OpenCode, Ollama and Grok Build in the agent dock, the own titlebar on Linux and Windows with the Linux desktop-titlebar setting (src-tauri/src/titlebar.rs, frontend/src/shell/caption.ts), macOS global menus, and FormPortal's apps folder (backend/app/formportal_paths.py). Load for any of these."
---

# Android, providers and menus

## Purpose

The 0.24.0 suite sprint added these to FormShot. Each follows the family contracts (C1 to C5, C9, C10); keep that shape.

## Android

- The APK is FormPDF's shell (`android/`, package `ai.nodemode.formshot`, minSdk 34, ABI arm64-v8a). Chaquopy runs `backend/formshot_android.py`, which sets `FORMSHOT_PLATFORM=android`, the data folder, a free port, the window URL, the staged window (`formshot_dist`) and material library (`formshot_library`), seals keys with the Keystore-unwrapped data key and serves the same FastAPI app on 127.0.0.1. `start()` answers the address and the window key; the WebView injects the key as `__FORMSHOT_WINDOW_KEY` for that origin only.
- The engine is `fsh-py` built for `aarch64-linux-android` by `setup/android_wheels.py` (with pydantic-core). `backend/requirements_android.txt` pins `fsh-py` to `native/crates/fsh-py`'s version; `setup/build_android` stops when they differ, so the release bump changes both.
- `backend/app/android.py` holds what Android does not do, in FormShot's words: the terminal and agent programs (Termux instead), Claude Code in Chat (a provider instead), plugins, opening folders or an editor, and the downloaded programs (CAD worker, Open Image Denoise, ffmpeg). A new feature that starts a program adds its refusal there.
- `EngineProvider.kt`, `Termux.kt` and `SecretKey.kt` are the family's files: copy new versions unchanged but for the package line. `EngineProvider.clear()` runs on stop, failed start and unexpected exit; the row's MCP path is `/mcp`, which takes the window key.
- Intents take `content:` only, copied into `FormShot/Inbox` with a 2 GiB cap. Downloads (anchors with `download`) go to the device through `saveUrl` (service URLs) and `saveData` (blob contents, 64 MiB at most) in `frontend/src/ui/android/`.
- The window reads `__FORM_PLATFORM__` in the boot script (`data-platform`, `data-form`) and `frontend/src/styles/android.css`: desktop as is, touch-sized controls on tablets, one column on phones; the full menu row scrolls sideways when narrow. The dock on Android has Chat, a Termux tab (only the agents Termux has, or the two setup steps) and Ollama by address.
- FormShot has no screen capture, so the app asks for no capture permission.

## Providers and Chat

- `prefs.json` holds `providers` ({active, list}) and `assistant` ({enabled}); keys are never there. The nine presets and your own entries live in `providers.py`; OpenCode uses `https://opencode.ai/inference/openai/v1` with `/responses` for `gpt-` models, Anthropic messages for models the list marks so, chat completions otherwise; a stored `https://opencode.ai/zen/v1` keeps working.
- The earlier `chatEngine`, `localModelUrl`, `localModel` and plain `localModelKey` become your own provider `local` on first read; `chatEngine` stays the window's switch (`local` means the chosen provider) and maps to `assistant.enabled`.
- Keys go only through `keys.py` over `form_secrets.py` (copied unchanged from the family): the keychain first, else an AES-GCM 0600 file with its key in the config folder, on Android the Keystore key. A key that cannot be opened is an error, never "no key".
- `providers.*` commands are window-only agent-bus commands and never reach MCP.

## Agent dock

- `backend/app/agent/agent_extra.py` registers OpenCode and Ollama with the shared finder at run time and titles Grok as Grok Build; the finder and `frontend/src/dock/` stay byte-for-byte family copies. OpenCode tabs get an `opencode.json` with `formshot_tab` in their own folder; Ollama tabs run the model chosen under Providers.

## Titlebar and menus

- Linux and Windows: `decorations: false` and the page's own titlebar (brand, menus, centred title, `caption.ts` buttons, resize edges). Linux: "Use the desktop's titlebar" is kept in `titlebar.json` in the app's config folder and read by `titlebar.rs` before the window is built. macOS: the global menu only, decided in the boot script; there is no in-window menu bar on macOS in any state.
- New interface text goes through `t()` with every table filled (`frontend/src/i18n/modules/[module]/`), then `./formshot i18n check`.

## Verify

`./formshot i18n check`, `npm run build` in `frontend`, `cargo check --locked` in `src-tauri`, the backend tests, `formshot_android.start` run on the desktop with a random 32-byte key, `cd android && ./gradlew --no-daemon -q help`; the APK itself is built by formcompiler.
