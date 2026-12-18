# Manual: Android and touch

FormShot for Android runs on Android 14 and newer on 64-bit ARM (arm64) devices. It is the same window and the same rendering engine as the desktop app, running inside the app, with no account.

## Installing

Download the APK (formshot-VERSION-android-arm64.apk) from a FormShot release that carries one and open it on the device; Android asks once to allow installs from that source. No release with an APK has been published yet; see [Android](Android) to build one.

## The three layouts

- **Desktop:** a wide screen with a mouse or touchpad (Samsung DeX, Chromebook-class devices). The same layout as on a computer.
- **Tablet:** the same layout with touch-sized controls.
- **Phone:** one column. The Library and the Inspector start closed; open them from the View menu.

On every size the full menu row stays at the top and scrolls sideways when narrow.

## Touch in the viewport

- One finger drags to orbit (as a left drag with the mouse).
- Two fingers drag to pan and pinch to zoom.
- Library tiles can be dragged onto a part with a finger, as with the mouse.

With a keyboard attached, the shortcuts work as on a computer ([Manual: Shortcuts](Manual-Shortcuts)). These gestures are written from the code and have not been checked on a device for this manual.

## Opening and saving

- `.fshot` projects and models open from other apps (a file manager, mail, cloud storage) with Open with FormShot. FormShot copies them into its own Inbox (up to 2 GiB) and opens them.
- Exports and pictures you save open Android's own save screen (ACTION_CREATE_DOCUMENT): pick a folder, change the name if you like, and tap Save. A notice says "Saved ... to the device."

## What is not on Android

The terminal, plugins, opening folders or an external editor, reading STEP and IGES, Open Image Denoise and movies through ffmpeg need programs Android does not let an app run. FormShot says so where you would use them. Rendering, materials, the library, lighting, cameras, shots, import and export of the formats the engine reads itself, the render farm's dispatcher and Chat work.

## AI on Android

- **Chat:** through a provider from Preferences > Agent Programs > Providers.
- **Termux:** Claude Code, Codex, OpenCode and Grok Build run in the Termux app. The dock's Termux tab starts the ones it finds, or shows the two setup steps.
- **Ollama:** reached by its address.

## Related

[User manual](User-Manual) · [Android](Android)
