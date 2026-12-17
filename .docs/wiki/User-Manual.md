# FormShot User Manual

This manual is for the person making product pictures with FormShot v0.24.0. It uses the labels the app shows and walks through the common jobs step by step. The repository's `docs/` folder holds the longer feature guides; each chapter below links the one it follows.

## Chapters

| Area | Page | Guide in `docs/` |
| --- | --- | --- |
| Every menu, item and right-click menu | [Manual: Menus and commands](Manual-Menus-and-Commands) | |
| Keyboard shortcuts and key maps | [Manual: Shortcuts](Manual-Shortcuts) | `docs/SHORTCUTS.md` |
| Every preference | [Manual: Preferences](Manual-Preferences) | `docs/PREFERENCES.md` |
| Chat, the agent dock and outside agents | [Manual: Assistant and agents](Manual-Assistant-and-Agents) | `docs/MCP.md`, `docs/HEADLESS.md` |
| Phones, tablets and touch | [Manual: Android and touch](Manual-Android-and-Touch) | |
| The viewport, view modes and navigation | [Viewport](Viewport) | `docs/VIEWPORT.md` |
| Importing models | [Import](Import) | `docs/IMPORT.md` |
| STEP, IGES and hand-offs from other Form apps | [CAD and Hand-offs](CAD-and-Hand-offs) | |
| Materials, texture slots, the node graph, labels | [Materials](Materials) | `docs/MATERIALS.md`, `docs/LABELS.md` |
| The material library | [Library](Library) | `docs/LIBRARY.md` |
| Lights, environment, sky and studio presets | [Lighting](Lighting) | `docs/LIGHTING.md` |
| Cameras and lenses | [Camera](Camera) | |
| Grading, lens effects and display transforms | [Image](Image) | `docs/IMAGE.md` |
| Final Render, passes, the queue and output files | [Rendering and Output](Rendering-and-Output) | `docs/OUTPUT.md` |
| How the path tracer works, CPU and GPU | [Rendering](Rendering), [GPU Engine](GPU-Engine) | `docs/GPU-ENGINE.md` |
| The denoiser | [Denoising](Denoising) | `docs/DENOISE.md` |
| Node editor, UV editor, Preferences, workspaces, presentation | [Editors](Editors) | `docs/GRAPH-EDITOR.md`, `docs/UV-EDITOR.md`, `docs/WORKSPACES.md`, `docs/PRESENTATION.md` |
| Shots, variants and configurations | | `docs/SHOTS.md`, `docs/CONFIGURATOR.md` |
| Animation, turntables and movies | | `docs/ANIMATION.md`, `docs/VIDEO.md` |
| Model export, web configurator, spin viewer | [Exchange](Exchange) | `docs/EXPORT.md`, `docs/WEB-CONFIGURATOR.md`, `docs/SPIN-VIEWER.md` |
| Scripts, plugins, the console, live links | [Agents and Scripting](Agents-and-Scripting) | `docs/SCRIPTING.md`, `docs/PLUGINS.md`, `docs/LIVE-LINK.md` |
| The command line | [Rendering and Output](Rendering-and-Output) | `docs/CLI.md` |
| Rendering on other machines | [Render Farm](Render-Farm) | `docs/FARM.md` |
| When something goes wrong | [Troubleshooting](Troubleshooting) | |

## The window

Home comes first: recent projects with previews, the five demo projects as templates (Headphones, Racing helmet, Chess set, Running shoe, Toy car, each opened as your own copy) and a Trash you can restore from. In a project, the Library is on the left, the viewport in the middle, and the Inspector on the right with the pages Scene (the scene tree of parts), Material, Environment, Lighting, Camera, Image, Shots and Configurator.

## Common tasks

**Make a first picture from your model.**

1. Drop the model anywhere in the window, or File > Import Model... (Mod+I). FormShot starts a project and sets the model in a studio.
2. Select a part in the viewport or the scene tree; double-click a Library preset to apply it, or right-click the tile for Apply to Their Groups or Apply to Every Part with the Same Material.
3. On the Lighting page, apply a studio preset.
4. Frame the shot (F, or a standard view with Alt+Mod+1 to 6), then Render > Final Render... and save the picture.

**Render every shot.** Make shots on the Shots page (each keeps a camera, a look and variants), then Render All Shots, or add them to Render > Render Queue....

**Show a customer.** File > Export Web Configurator... or Export Spin Viewer... writes a folder that opens in a browser. View > Presentation (F5) shows your shots full screen.

**Ask Chat to do it.** Agent > Chat with Claude (Alt+Mod+J). See [Manual: Assistant and agents](Manual-Assistant-and-Agents).

## Desktop and browser

The desktop app (macOS, Windows, Linux) and the browser window run from source are the same program. On Linux and Windows FormShot draws its own titlebar with the menus; on macOS the menus are in the menu bar at the top of the screen. Help > Check for Updates... is in the desktop app only.

## Related

[Home](Home) · [Getting Started](Getting-Started)
