# frontend HASHOUT_LOG

Living log for the window side, _v0.38.0. Read the map and the TOC first; entries are anchored by file and symbol, and removed code is quoted in full.

## Org-navi-map

```text
frontend/
  index.html                    the frame: every slot with a fixed id, pre-paint theme, accent, layout, dock and motion script
  public/splash.html            the desktop splash window's page, copied into dist/ by vite build
  vite.config.ts                host false, dev 5300 and preview 5301 strictPort, /api proxied to 127.0.0.1:8300 with ws
  package.json, package-lock.json  version 0.6.0, the family's pinned set, no icon libraries, no three.js
  public/formshot-icon.png      the FormShot icon's two bottles without the tile (256 px), the favicon and every brand mark in the window
  src/main.ts                   boot order: window key, language, shell, modules, translator, reveal, events
  src/version.ts                VERSION, a version site
  src/modules.ts                the fixed list of entry modules
  src/styles/tokens.css         tokens, spacing, radii, type, motion, layout tokens, the single z-index scale
  src/styles/base.css           fonts, reset, boot visibility, the app grid, shared controls, dialog and toast
  src/shell/dom.ts              patchList, setText, swapMedia, delayedIndicator, reveal, byId, setAttr, setPressed
  src/shell/window-key.ts       window key fetch patch (X-Formshot-Window-Key)
  src/shell/browser-menu.ts     the family's right-click rule: the browser's menu only where text is typed
  src/patina/                   the family's FormMaterials window and preset maker (same bytes in four apps); src/ui/patina/ is FormShot's side
  src/shell/api.ts              fetch helpers, cmd bus, health, catalogue, dispatch, ApiError
  src/shell/events.ts           SSE client with tickets
  src/shell/icons.ts            52 hand-authored currentColor icons, IconName
  src/shell/themes.ts           themes, accent, intensity, motion
  src/shell/toast.ts, dialog.ts toast and dialog, confirmDialog
  src/shell/brand.ts            names and the inline mark
  src/shell/registry.ts         commands, menus, panels, inspector pages, settings pages, topbar buttons
  src/shell/app-shell.ts        slots, ModuleContext, mounting, panel hosts, layout, data-cmd, the shortcut listener
  src/i18n/                     translator, langs, strings.json, locales/<code>.json, modules/<namespace>/
  src/dock/                     the shared agent dock 2.3.1, byte for byte from the family module, never edited
  src/shell/dock-adapter.ts     the dock's entry and FormShot's DockAdapter
  src/shell/chat-pane.ts        the Chat pane with its small Markdown streamer
  src/styles/dock-tokens.css    FormShot tokens onto --dock-*, Chat and Outside agents page styles
  src/shell/home.ts             the Home overlay and its commands
  src/shell/project-library.ts  client of /api/projects*, /api/project-templates, /api/project-library*
  src/styles/home.css           Home styles
  src/shell/menu.ts             PopupMenu, MenuBar, ContextMenus, menuCap
  src/shell/native-menu.ts      the macOS system menu through @tauri-apps/api/menu
  src/shell/menus.ts            FormShot's menus and the not-yet-built items
  src/shell/topbar.ts           top bar entry: buttons, document name, native menus
  src/styles/menu.css, topbar.css
  src/ui/menu-fit.ts, menu-fit.css  floor, cap and more-below hint shared by the menus that do not go through PopupMenu
  src/shell/settings.ts         the Preferences window entry
  src/shell/settings-pages.ts   the settings table, storage, row renderers, custom blocks
  src/shell/settings.ts         the Preferences window entry: search, Reset Page, export and import dialogs, settings.* commands
  src/shell/settings-pages.ts   the settings table (help, defaults, hooks), storage, row renderers with reset, custom blocks
  src/styles/settings.css
  src/ui/workspace.ts           the workspace entry
  src/ui/context.ts             Workspace object, frameLater, coalesce
  src/ui/viewport.ts            centre panel: frame box, engine frames, islands, navigation
  src/ui/library.ts             left panel: search, shelves, categories, empty state
  src/ui/inspector.ts           inspector rail and pages
  src/ui/pages/*.ts             page helpers, Scene tree, Camera, Environment and Image tables
  src/ui/params.ts, number-field.ts  table-driven parameter rows and the scrub field
  src/ui/statusbar.ts, glyphs.ts
  src/engine/types.ts, client.ts, render.ts, camera-nav.ts  engine client, render loop (the streamed viewport engine), orbit maths (no DOM)
  src/engine/viewport-engine.ts  ViewportEngine and provider registry, drawingKind, optional engines loaded by import.meta.glob
  src/engine/scene-graph.ts, devices.ts  parents, placement and axes from the summary; device and view parsing
  src/engine/raster/            WebGL2 raster renderer: math, gl helpers, shaders, scene data (scene.meshes, FSHM meshes)
  src/engine/gpu/               the WebGPU viewport engine: wasm package loader, probe, service mirror, engine, provider
  src/engine/pkg/               fsh_wasm.js and fsh_wasm_bg.wasm from ./formshot engine wasm, ignored by git, optional
  src/ui/viewport.ts, raster-view.ts, view-state.ts, view-camera.ts, view-commands.ts  modes, canvases, engine choice, view commands
  src/ui/navigation.ts, viewport-input.ts, picking.ts  presets, input router, pick and box select
  src/ui/gizmo.ts, gizmo-control.ts, overlay.ts, scene-outlines.ts, hud.ts  gizmo, guides, outlines, chip text
  src/ui/island-menu.ts, device-menu.ts, stacked.ts  island menus, the device and quality menu, stacked labels
  src/shell/commands.ts, command-palette.ts  app-level commands and the palette
  src/styles/workspace.css
  src/ui/import/                index.ts (file.import, import.files, reimport, recent, opens given at launch), engine.ts (probe and jobs),
                                sheet.ts (the import sheet), upload.ts, desktop.ts (Tauri panel, native drops, open-paths), drop.ts,
                                recent.ts, formats.ts, import.css
  src/ui/cad/                   index.ts, quality.ts, service.ts, picker.ts, settings.ts (CAD Import page), offer.ts (sheet hook),
                                parts.ts (which parts are CAD), retess.ts (the re-tessellate dialog), cad.css
  src/ui/handoff/               index.ts, service.ts, describe.ts, prompt.ts (the consent dialog), browse.ts (with Keep in sync), settings.ts, handoff.css
  src/ui/pages/material.ts      the Material inspector page: Materials, Parameters, Textures, Graph, Labels, Library sections
  src/ui/material/              model.ts, store.ts, edits.ts, swatch.ts, list.ts, popover.ts, glyphs.ts, rows.ts,
                                params.ts, slots.ts, image.ts, graph.ts, library.ts
  src/styles/material.css       the Material page's styles
  src/ui/graph/                 the node editor window: index.ts, editor.ts, model.ts, source.ts, window.ts, canvas.ts,
                                views.ts, fields.ts, ramp.ts, colour.ts, links.ts, interact.ts, commit.ts, menu.ts, help.ts,
                                keys.ts, status.ts, labels.ts, graph.css
  src/ui/labels/                the Labels section: index.ts (mountLabels), model.ts, image.ts, place.ts (Place on Surface), labels.css;
                                label placement in the viewport: tool.ts (mountLabelTool), footprint.ts, focus.ts, drop.ts
                                keys.ts, status.ts, labels.ts, graph.css; since 0.11.0 search.ts (add entries with operations),
                                browser.ts (the node browser and setups), preview.ts (the live preview), layout.ts (auto-layout
                                and Tidy), icons.ts (the Tidy icon)
  src/ui/labels/                the Labels section: index.ts (mountLabels), model.ts, image.ts, place.ts (Place on Surface), labels.css
  src/engine/gpu/textures.ts, texture-worker.ts  TextureFeed and its module worker: texture bytes and decoding for the window's engine
  src/ui/library/               the library panel: panel.ts, grid.ts (virtual grid), thumbs.ts, data.ts, state.ts, actions.ts,
                                details.ts, drag.ts, drop.ts (viewport drop target), save.ts, library.css
  src/engine/raster/materials.ts  MaterialSource: material.preview_maps for the raster material mode
  src/i18n/modules/             import, cad, handoff, material, graph, library and labels namespaces added
  src/ui/pages/lighting.ts, environment.ts  the Lighting page (lights, selected light, IES, links) and the Environment page
  src/ui/lighting/              model.ts, rows.ts, edits.ts, glyphs.ts, popover.ts, files.ts, lights.ts, light-editor.ts, ies.ts,
                                links.ts, env-store.ts, pins.ts, aim.ts, dome.ts, pictures.ts, studio.ts, sky.ts, lighting.css
  src/ui/pages/camera.ts, src/ui/camera/  the Camera page: model.ts, store.ts, edits.ts, rows.ts, list.ts, lens.ts, focus.ts,
                                pick.ts (pick focus), glyphs.ts, camera.css
  src/ui/pages/image.ts, src/ui/image/  the Image page: index.ts, model.ts, store.ts, edits.ts, section.ts, grade.ts, display.ts,
                                pick.ts (OpenColorIO configs), glyphs.ts, image.css
  src/ui/render/                the Final Render window and queue: index.ts, window.ts, store.ts, fields.ts, size.ts, output.ts,
                                passes.ts, denoise.ts, oidn.ts, jobs.ts, queue.ts, render.css
  src/engine/gpu/selfcheck.ts   the WebGPU self-check run, its stored verdict and the device menu's note
  src/i18n/modules/             lighting, camera, image and render namespaces added
  src/ui/pages/shots.ts         the Shots inspector page (the `snapshots` page id): shots, material variant sets, model sets
  src/ui/shots/                 model.ts, store.ts, shots.ts, variants.ts, models.ts, render.ts, commands.ts, popover.ts, rename.ts,
                                sortable.ts, glyphs.ts, shots.css
  src/ui/pages/configurator.ts  the Configurator inspector page (options, choices, rules, every configuration)
  src/ui/configurator/          model.ts, store.ts, options.ts, rules.ts, sheet.ts (the choice sheet), footer.ts, configurator.css
  src/ui/templates/             material templates: model.ts, dialog.ts, editor.ts, index.ts (commands and the import sheet hook), templates.css
  src/ui/measure/               the measure tool: index.ts, draw.ts (overlay painter), panel.ts (floating list), model.ts, icons.ts, measure.css
  src/ui/timeline/              the timeline bar: index.ts, panel.ts, model.ts, store.ts, rigs-source.ts, player.ts, view.ts, lanes.ts,
                                curves.ts, keying.ts, rigs.ts, edits.ts, popover.ts, glyphs.ts, timeline.css
  src/ui/movie/                 Render Animation: settings.ts, anim.ts, ffmpeg.ts, ffmpeg-view.ts, dialog.ts, rows.ts (sequence rows), index.ts, movie.css
  src/ui/render/motion.ts       the Motion blur section of Final Render and its store
  src/i18n/modules/             shots, configurator, measure, animation and movie namespaces added
  src/ui/transport/             light transport in the window: features.ts, badge.ts, vector.ts, material.ts, doc.ts, cutaways.ts, transport.css
  src/ui/render/transport.ts    the Light transport section of Final Render (spectral switch, CPU note)
  src/ui/render/source.ts, source.css  render.source: sources for Final Render, the Draw measurements check
  src/ui/timeline/follow.ts, keyed-camera.ts, keyed-camera.css  posed reads, the playback preview switch, keyed camera navigation
  src/i18n/modules/             transport namespace added
  src/ui/shortcuts/             the shortcuts editor: index.ts (window, app.shortcuts), editor.ts (KeyMapEditor, shared with Preferences),
                                keymap.ts (chords, conflicts, presets, export and import), presets.ts, conflict.ts, files.ts, glyphs.ts, shortcuts.css
  src/i18n/modules/keys/        the shortcuts editor's strings
  src/ui/present/               presentation mode: index.ts (commands, View menu), presenter.ts (enter, leave, the history group),
                                session.ts (engine reads), strip.ts (the control strip), fullscreen.ts, glyphs.ts, present.css
  src/i18n/modules/present/     present namespace (strings.json only)
  src/ui/workspaces/            the Workspace menu: index.ts (commands, menu, Full View), store.ts (local and service copies), layouts.ts (built-ins,
                                capture, apply), keys.ts (the Space, M and Tab gate), sections.ts (inspector section order), dialogs.ts, workspaces.css
  src/i18n/modules/workspaces/  workspaces namespace added
  src/ui/uv/                    the UV editor window: index.ts (view.uvEditor, lazy load), editor.ts (UvEditor: toolbar, engine calls, drags, seams, export),
                                view.ts (UvCanvas: canvas, pan and zoom, rulers, picking, handles), model.ts (uv.layout decoding, hit tests), icons.ts, uv.css
  src/i18n/modules/uv/          uv namespace (strings.json only)
  src/ui/exchange/              exchange: index.ts (file.exportScene, file.exportWeb, file.exportSpin, file.importMaterial, File menu),
                                sheet.ts (ExchangeDialog), files.ts (places, downloads, Show in Folder), model.ts (Export Scene),
                                web.ts (web configurator), spin.ts (spin viewer), material.ts (Import Material sheet, uploads),
                                drop.ts (material drops and drop card captions), exchange.css
  src/i18n/modules/exchange/    exchange namespace (strings.json only)
  src/ui/console/               the console: index.ts (console.toggle, console.clear, console.run, View menu, bus listeners), panel.ts (Console:
                                log, input, history, completion, help, filters, resize), parse.ts (typed lines), traffic.ts (bus events to rows),
                                icons.ts, console.css
  src/i18n/modules/console/     console namespace (strings.json only)
  src/ui/plugins/               the Plugins window and plugin UI: index.ts (plugins.window, the Plugins menu, the controller),
                                service.ts (contract E's routes, typed), store.ts (list, logs, panel values, bus events),
                                window.ts (PluginsWindow), permission.ts (PermissionCard), commands.ts (plugin commands and menus,
                                key normalising), panels.ts (PanelWindow and the nine field kinds), install.ts (template and
                                example dialogs), icons.ts, plugins.css
  src/i18n/modules/plugins/     plugins namespace (strings.json only)
  src/ui/farm/                  the render farm: index.ts (render.farm, Render menu, hooks, end toasts), service.ts (farm.* commands,
                                dispatch.rs shapes read tolerantly), store.ts (FarmStore: workers, batches, token, polling),
                                window.ts (FarmWindow), form.ts (PlanForm), plan.ts (jobs choice, refusals, submit args),
                                section.ts (Render on farm in Final Render), actions.ts (send, blocked, follow), labels.ts, icons.ts, farm.css
  src/i18n/modules/farm/        farm namespace (strings.json only)
  src/i18n/modules/demos/       demos namespace: the five demo templates, the Demo category, the Templates page line
```

## Contents

- [The frame and the shell](#the-frame-and-the-shell)
- [The agent dock](#the-agent-dock)
- [Home](#home)
- [Menus and the top bar](#menus-and-the-top-bar)
- [Preferences](#preferences)
- [The workspace](#the-workspace)
- [Engine commands the window sends](#engine-commands-the-window-sends)
- [The splash](#the-splash)
- [Translations](#translations)
- [Seams pass](#seams-pass)
- [The live viewport](#the-live-viewport)
- [Import and opening files](#import-and-opening-files)
- [CAD and hand-offs](#cad-and-hand-offs)
- [Materials](#materials)
- [The material library](#the-material-library)
- [Labels, window textures and translations](#labels-window-textures-and-translations)
- [The polish pass](#the-polish-pass)
- [Lighting, camera, image and final render](#lighting-camera-image-and-final-render)
- [Shots, variants and the configurator](#shots-variants-and-the-configurator)
- [Measurements in the window](#measurements-in-the-window)
- [The timeline and Render Animation](#the-timeline-and-render-animation)
- [Translations of the shots work](#translations-of-the-shots-work)
- [Light transport in the window](#light-transport-in-the-window)
- [The render route and the timeline polish](#the-render-route-and-the-timeline-polish)
- [The last translations](#the-last-translations)
- [The shortcuts editor](#the-shortcuts-editor)
- [Menus under the bar (v0.11.0)](#menus-under-the-bar-v0110)
- [Presentation mode](#presentation-mode)
- [Workspaces](#workspaces)
- [Preferences from one table](#preferences-from-one-table)
- [Label placement in the viewport](#label-placement-in-the-viewport)
- [The node editor window at 0.11.0](#the-node-editor-window-at-0110)
- [The UV editor](#the-uv-editor)
- [Lead fixes and the editors' translations](#lead-fixes-and-the-editors-translations)
- [Exchange in the window](#exchange-in-the-window)
- [Hand-off sync in the window](#hand-off-sync-in-the-window)
- [The console and the Agents and Scripting page](#the-console-and-the-agents-and-scripting-page)
- [Plugins in the window](#plugins-in-the-window)
- [The render farm in the window](#the-render-farm-in-the-window)
- [The family's window (0.34.0)](#the-familys-window-0340)
- [Right-click in the window (0.34.1)](#right-click-in-the-window-0341)
- [Patina materials and shapes (0.35.0)](#patina-materials-and-shapes-0350)
- [FormMaterials and own presets (0.36.0)](#formmaterials-and-own-presets-0360)
- [3,000 presets in the window (0.37.0)](#3000-presets-in-the-window-0370)

## The frame and the shell

### index.html, src/shell/app-shell.ts · static slots, one owner each
- refers-to: index.html :: slots, pre-paint script; src/shell/app-shell.ts :: mount, registerPanel, layout
- kind: rationale
- logged: v0.2.0 · 2026-12-02
Slots are static markup in `index.html`, not created by script, so first paint already has the final frame; the app stays hidden (`shell-pending`) until the modules mount, then is revealed once. Library, viewport and status accept only shell-created panel hosts (`registerPanel`); top bar zones, rail, inspector page, dock and Home have one owner each, so two modules never write into one container. Widths and the dock size are CSS variables on `<html>` read by the grid; collapsing a region swaps a variable. The inspector rail stays visible when the page is closed. The pre-paint script duplicates the theme table from `themes.ts` (family pattern): keep both in step.

### src/shell/app-shell.ts, src/styles/tokens.css · shortcuts and stacking
- refers-to: src/shell/app-shell.ts :: shortcut listener; src/styles/tokens.css :: --z-*
- kind: rationale
- logged: v0.2.0 · 2026-12-02
The single shortcut listener runs in the bubble phase, so the shared dock (which stops keys at its roots) needs no `keeps()` hook. The z-index scale was reordered from the family's so `#overlay-root` (menus, dialogs) sits above the Home overlay without extra Home layers.

### src/i18n/ · module tables
- refers-to: src/i18n/index.ts :: t; src/i18n/langs.ts; src/i18n/modules/<namespace>/
- kind: rationale
- logged: v0.2.0 · 2026-12-02
The family's English-keyed translator, extended with `t(english, vars)` and module tables under `src/i18n/modules/<namespace>/<code>.json` found by `import.meta.glob`, so no two modules edit one file. 25 language files beside English were first written as English placeholders, then 23 of them were translated (see Translations); `es-MX` and `fr-CA` are `{}` (variants hold only differences). The module tables of dock, home, menu, settings and workspace were generated from each module's `strings.json` by short scripts kept outside the repository, since they are identical placeholder data. A string already in another namespace's table is not repeated.

### (shell) · verification
- refers-to: src/main.ts :: (boot)
- kind: verification
- logged: v0.2.0 · 2026-12-02
With an empty module list: `npx tsc --noEmit` passed, `vite build` succeeded, the dev server served on 5300, headless Chrome loaded and revealed the page (`body.app-ready`) and the screenshot showed the empty frame with brand and version.

## The agent dock

### src/dock/ · the shared dock 2.2.1 from FormVis
- refers-to: src/dock/** :: (module); src/dock/MANIFEST.json
- kind: rationale
- logged: v0.2.0 · 2026-12-02
All five family docks (formsurface, formvis, formsculpt, formdeck, formfabric) carry MANIFEST.json 2.2.1 with identical hashes. Taken from FormVis (the app that writes the manifest, per CONTRACT.md) with `cp -p`; `diff -r` against FormVis was empty at copy time and again at the end, and every SHA-256 in MANIFEST.json matched. Nothing in `src/dock/` is edited: fix type errors in the adapter, never in the dock.

### src/shell/dock-adapter.ts · FormShot's adapter
- refers-to: src/shell/dock-adapter.ts :: mount, DockAdapter, keys, errors, consent; src/styles/dock-tokens.css
- kind: rationale
- logged: v0.2.0 · 2026-12-02
Placement `own` with storage key `formshot.agentDock` (the key `index.html` pre-reads), sizes min 140, default 280, 70% high and min 320, default 440, 60% wide, matching the clamps in `index.html` and `tokens.css`. `isDockChord` is the combo the registry binds to `view.dock`, so rebinding it moves the dock's chord; `passKey` lets `edit.palette`, `app.settings`, `app.shortcuts`, `agent.claude`, `agent.chat` and `view.terminal` out to the shell. The adapter's `t` fills `{app}`, `{noun}`, `{example}` and `{start}` before lookup, so translators get whole FormShot sentences. Errors: status 0 or 502 to 504 is `unreachable`, 403 `refused`, 424 `notInstalled`, 404 "Unknown command", 404 "Not Found" or 405 `oldEngine`, 409 `busy`. A contract below 2.2.0 shrinks the tabs to chat, shell and claude. Consent requests come from `consent.asked`, are withdrawn on `consent.withdrawn` and `consent.answered`, and are recovered from `GET /api/agent/consent` on subscribe, `hello` and `resync`. On `terminal.opened` the adapter calls `dock.sync()`. Commands: `view.dock` (Mod+J), `view.terminal`, `view.newTerminal`, `agent.claude` (Shift+Mod+J, robot head button), `agent.chat` (Alt+Mod+J, speech bubble button), `agent.codex`, `agent.cursor`, `agent.antigravity`, `agent.guide`, `agent.outside`; settings page `dock.agents` ("Outside agents", order 70) chooses ask, allowed or blocked.

### src/shell/chat-pane.ts · the Chat pane
- refers-to: src/shell/chat-pane.ts :: ChatPane
- kind: rationale
- logged: v0.2.0 · 2026-12-02
FormSurface's pane over `chat.*` commands and events, with its small Markdown streamer inlined because FormShot has no shared markdown module. On the Chat tab a line goes to `chat.send`; on other tabs it goes to Claude Code as a prompt. The window context sent with each request is `workspace.state` turned into "FormShot window: open project <title>".

### src/shell/dock-adapter.ts · contract gaps
- refers-to: src/shell/dock-adapter.ts :: tabs, firstRun, storedChoice
- kind: stub
- logged: v0.2.0 · 2026-12-02
Clause 14: `tabs()` is static, shrunk only for an old engine; the service gives no cheap "PTY available here" answer, and `firstRun()` is not given, so the guide may show on first open. Clause 15: the stored choice is not sealed, so `changedOutside` is always false. `keyHeaders` is not given (febase's patched `fetch` adds the key). FormSurface's window relay on `/api/live` for `target: "window"` is not opened by anyone yet. Type check with the strict flags passed over dock.ts, dock-adapter.ts and chat-pane.ts; nothing has run in a browser with a real terminal, Claude Code tab, Chat turn or consent prompt.

## Home

### src/shell/home.ts · the Home overlay
- refers-to: src/shell/home.ts :: mount, templates, card menu; src/shell/project-library.ts :: registerLibraryCommands
- kind: rationale
- logged: v0.2.0 · 2026-12-02
Mirrors FormDeck's and FormSurface's Home: resizable side nav (Start, Recent, Templates, Trash with counts, Open project, Agents, Back to Workspace, Local only, Preferences), greeting with Open and New project, the drop hero, one row of recents, template grid with category chips and search, Recent and Templates pages, Trash with Restore, Delete permanently and Empty Trash, and a card menu (Open, Rename, Duplicate, Pin, Hide or Show on Start, Move to Trash) with multi-select and Undo in the toast. FormShot's four templates (Empty studio, Product on white, Dark studio, Turntable) are defined in home.ts with a hand-drawn preview each, so the grid is complete at first paint; each maps to the first service id listed (`empty-studio|empty`, `product-white|studio-light`, `studio-dark|dark-studio`, `turntable`), else the project is created without one and the FormShot id travels in `workspace.load`. A dropped `.fshot` becomes a new library project (create, PUT file) and a model becomes a project with the model stored; both then go through `workspace.load`, because the browser cannot give a path. Layout stays still: a skeleton card holds the recent row, previews are 16:9 boxes, names have fixed heights, thumbnails change with `swapMedia`. The card menu is Home's own glass menu in `#overlay-root` because its rows depend on the selection. Escape is handled on the Home root. Commands: `app.home`, `file.new` (Mod+N), `file.open` (Mod+O), `file.recent`, `home.templates`, `home.trash`, `home.importModel`, and the palette-hidden library seam `library.projects`, `library.create`, `library.saveInfo`, `library.saveThumb`, `library.saveFile`, `library.storeMesh`, `library.urls`. Events emitted: `ui.home.shown`, `hidden`, `opened`, `created`, `trashed`; listened: `ui.workspace.loaded`, `closed`, `saved`, `resync`. Hand-authored icons `cloudOff` and `pin` live in home.ts for febase to adopt. Type-checked; not run in a browser or against the service.

### src/shell/home.ts, src/shell/project-library.ts · the demos are Home's templates
- refers-to: src/shell/home.ts :: ShotTemplate.demo, TEMPLATES, GALLERY, CATEGORIES, create, useTemplate, renderTemplates, renderCounts; src/shell/project-library.ts :: TemplateSummary, CreatedProject, library.demoThumbUrl
- kind: decision
- logged: v0.15.0 · 2026-12-05
The owner asked for the five demo projects (headphones, racing helmet, chess set, running shoe, toy car) to replace the templates. They are entries of `TEMPLATES` with `demo` set, category `Demo` and the service id `demo:<id>`, and `GALLERY`, the entries with a demo, is what the grid, the chips, the search and the Templates count show; the four built-in templates stay in `TEMPLATES` so New project, a model import and `file.new {template}` still start from them, but no card shows them. With one category the chip row is hidden. A demo card's preview is an `img` of `library.demoThumbUrl(id)` in the same 16:9 box as a project card (the box is reserved by CSS, the `img` hidden until it has a `src`, set at creation), and an image that fails turns the card into the blank scene icon. Choosing a demo opens the same title dialog with the demo's credit line from the service under its description (names and licences, not translated); Use template creates the project from `demo:<id>`, whose service copies the demo's project file and preview, and loads it as a saved project (`saved: true`, `isNew: false`), so the engine opens the copy rather than building a sample. The Templates page's line now says the projects open as copies. New strings are in the `demos` namespace in the 25 languages; the old line "Starting scenes FormShot builds itself..." stays in the home tables, unused.

## Menus and the top bar

### src/shell/topbar.ts · the top-right buttons
- refers-to: src/shell/topbar.ts :: mount; src/shell/registry.ts :: registerTopbarButton
- kind: rationale
- logged: v0.2.0 · 2026-12-02
Follows FormSurface, the closest sibling in shell structure. In `#fsh-topbar-end`, by order: palette (10, `edit.palette`), terminal (20, `view.terminal`, pressed while the dock is open), Claude Code (30, robot head), Chat (40, speech bubble), settings (50, sliders), a separator, then Render (100, primary, becoming Stop with `render.stop` while that is enabled), then the version label. A button whose command is missing or disabled is drawn disabled. No caption buttons: the main window keeps native decorations on Linux and Windows and macOS uses the overlay title bar. The document name sits in `#fsh-topbar-start` with an accent dot while dirty, re-read 120 ms after registry changes, and sets the window title.

### src/shell/menu.ts · menu placement and the more-below hint
- refers-to: src/shell/menu.ts :: PopupMenu, MenuBar, ContextMenus, menuCap, openUnder, openAt, openBeside
- kind: rationale
- logged: v0.2.0 · 2026-12-02
Bar menus open under their button and never above the bar; height is capped at 75% of the window and never past its bottom less 4 px. Point menus floor at the bar, keep the pointer-corner flip and the same cap; submenus use the root's floor and cap. RTL mirrors alignment, chevrons and arrow keys. The hint fades the bottom rows (`min(88px, 40%)` to `min(22px, 10%)`) with a 56 by 12 pill 6 px above the bottom, 160 ms out and 490 ms back, `--fsh-menu-more` registered with `@property`, both switched off under reduced motion. Rows are rebuilt only while the menu is closed; while open, labels, keys, checks and enabled states are patched in place. Entries whose command is not registered are disabled rows with a fallback label and the tooltip "Not built yet: this arrives in a later FormShot version"; the moment a module registers the id the row becomes the real command.

### src/shell/native-menu.ts · the macOS system menu
- refers-to: src/shell/native-menu.ts :: wantsNativeMenus, MENUS_IN_WINDOW_KEY, accelerator
- kind: rationale
- logged: v0.2.0 · 2026-12-02
FormSurface's system menu through `@tauri-apps/api/menu`, ported to the registry. Used on macOS desktop unless `formshot.menusInWindow` is `'1'` (the same test as the pre-paint script). Rebuilt only when the menu signature changes; enabled and checked states refresh 150 ms after input or registry changes. App menu: About (Copyright 2026 NodeAgentc, Inc. Apache-2.0), Settings, Services, Hide, Hide Others, Show All, Quit. Undo, redo, cut, copy, paste and select all route to the `text_edit` Tauri command while a text field has focus. If building fails, the in-window bar shows.

### src/shell/menus.ts · command ids reserved for later
- refers-to: src/shell/menus.ts :: menus, notYet
- kind: stub
- logged: v0.2.0 · 2026-12-02
Shown disabled until registered: `file.saveAs`, `file.importCad`, `file.exportScene`, `edit.duplicate`, `edit.delete`, `view.resetCamera`, `view.mode.render`, `view.mode.material`, `view.mode.solid`, `view.mode.wireframe`, `scene.addLight.area`, `.point`, `.spot`, `.sun`, `scene.addCamera`, `scene.environment`, `scene.studioPresets`, `scene.group`, `scene.snapshot`, `render.region`, `render.saveImage`, `render.turntable`, `render.queue`, `agent.connect`. femenu registers `menu.context`, `view.menusInWindow`, `file.exit`, `window.theme.<id>` for the 29 themes, `help.about`, `help.checkUpdates`, and the text-field `edit.cut`, `edit.copy`, `edit.paste`, `edit.selectAll` only when nobody else did.

### (menus) · verification
- refers-to: src/shell/menu.ts :: (module)
- kind: verification
- logged: v0.2.0 · 2026-12-02
`npx tsc --noEmit` clean at the time of the run. A harness outside the repo (/home/claude/scratch-femenu/harness, the repo's Vite, febase's shell plus this module and stub commands) in headless Chrome at four window sizes: every bar menu under the bar, capped, hint exactly when cut off; the Theme submenu capped with the hint behaving on End and Home; arrowing 28 rows never left the focused row inside the fade; a 40-row context menu flipped at the edges; RTL aligned and opened to the left; the top bar tooltips, Terminal pressed state, Render turning into Stop, and the document name and dot. Not run: the macOS system menu, `text_edit`, `check_for_update`, `file.exit` in Tauri, the 4x throttled first-frame check.

## Preferences

### src/shell/settings.ts, settings-pages.ts · one window, one table
- refers-to: src/shell/settings.ts :: mount; src/shell/settings-pages.ts :: PAGES, SETTINGS
- kind: rationale
- logged: v0.2.0 · 2026-12-02
FormDeck, FormFabric and FormCAD share one Preferences dialog, and FormShot follows it with `fsh-settings-*` names: title, close, a floating rail of page tabs left of the window (fold state in `formshot.prefsRailCollapsed`), the wire from the active tab to the window edge, all pages stacked as cards with scroll-spy, rows label left and control right, not-ready items disabled with a reason, and "Reset All Preferences..." at the end of General. No search (none of the family dialogs has one). Pages: General (10), Interface (20), Workspace (30), Keyboard Shortcuts (40), Rendering (50), registered pages (default 100; Outside agents is 70), Agent Programs (75), About (990). Built once at mount and hidden; opening flips `hidden`, so nothing moves. Commands: `app.settings` (Mod+,), `app.shortcuts`, `settings.get`, `settings.set`; every change emits `ui.settings.changed`.

### src/shell/settings-pages.ts · where each setting is stored
- refers-to: src/shell/settings-pages.ts :: SETTINGS, read, write, remote load
- kind: rationale
- logged: v0.2.0 · 2026-12-02
`formshot.prefs` (localStorage JSON) holds homeAtLaunch, homeOnLastClose and updateAtStart (disabled), and caches the service keys so reads are synchronous. Service keys through `POST /api/settings`: autosave, author, render.device (cpu; gpu disabled "Coming in a later version"), render.samples (1 to 65536, default 128), render.viewportDenoise, codexBin, cursorBin, antigravityBin; the render object is always sent whole because the service replaces it. Shared family keys: theme, accent and intensity in `nodemode_ui_settings`. Others: `formshot.language`, `formshot.motion`, `formshot.shortcuts` (mirrored to the service key `keys`), `formshot.layout`, `formshot.agentDock`, `formshot.menusInWindow`; claudeBin, claudeFolder, claudeFirstMessage and externalEditor through `prefs.set`/`prefs.get`. A value written after a remote load began is not overwritten by it; a failed save toasts "Could not save the preference: ..." and keeps the local value. Nothing applies renderDevice, renderSamples or viewportDenoise yet. Four hand-authored icons (`interface`, `workspace`, `keyboard`, `fold`) live in `LOCAL_ICONS` for febase to adopt. Type-checked; not run in a browser.

## The workspace

### src/ui/workspace.ts, src/ui/viewport.ts · the window draws no scene pixels
- refers-to: src/ui/viewport.ts :: frame box, swapMedia, islands, navigation; src/ui/context.ts :: frameLater, coalesce; src/engine/camera-nav.ts
- kind: rationale
- logged: v0.2.0 · 2026-12-02
The viewport shows the engine's frames in an `<img>` swapped with `swapMedia`, in a frame box sized to the output aspect by a ResizeObserver (CSS variables, no shift). Solid, Wireframe and Material preview are listed disabled ("Arrives with the GPU viewport"). Navigation keeps a local pose and sends `camera.set` through `coalesce` (at most one request per animation frame, the newest pose wins), re-reading the pose from the summary only when not dragging. Focal length to field of view assumes a 24 mm sensor height. The screenshot downloads the last frame as a PNG; inside Tauri this may need the save dialog later.

### src/engine/client.ts, render.ts · engine state and the render loop
- refers-to: src/engine/client.ts :: state, dispatch, summary; src/engine/render.ts :: start, poll, frame, stop
- kind: rationale
- logged: v0.2.0 · 2026-12-02
Engine states connecting, ready, unavailable and offline, with back-off from 2 s doubling to 30 s. Disabled is honest: a control whose command is missing from the catalogue, or whose engine is down, is disabled with the reason as its tooltip, and the viewport shows the service's 503 sentence verbatim. `render.start`, `render.stop` and pause are enabled from the loop's real state, so the top bar never reads Stop while the engine is missing. The preview starts with `{preview: true, width, height}` in device pixels of the frame box, never larger than the output; pause is `render.stop` and resume restarts accumulation. The engine is expected to restart accumulation itself after an edit of level region or full; the window only polls.

### src/ui/library.ts, inspector.ts, pages · panels
- refers-to: src/ui/library.ts :: shelves, categories; src/ui/inspector.ts :: pages; src/ui/pages/scene.ts; src/ui/params.ts
- kind: rationale
- logged: v0.2.0 · 2026-12-02
Library: search, shelves (All, Favorites, Recent, In project, persisted in `formshot.library.shelf`), 12 categories at count 0 and the empty state "Materials arrive in 0.5.0", with a splitter calling `ctx.shell.setWidth('library')`. Inspector: seven pages mounted lazily once each and toggled by `hidden`, active page in `formshot.inspectorPage`; empty pages name their version (Material 0.5.0, Lighting 0.7.0, Snapshots 0.9.0). Scene page: a keyed tree with select, visibility, lock and rename. Camera, Environment and Image pages are parameter tables only, built by `params.ts` from `{label, command, field, kind, ...}`. Hand-authored icons in `src/ui/glyphs.ts` (`part`, `group`, `cutaway`, `shading`, `frame`, `screenshot`, `star`) for febase to adopt.

### (workspace) · verification
- refers-to: src/ui/workspace.ts :: (module)
- kind: verification
- logged: v0.2.0 · 2026-12-02
`npx tsc --noEmit` no errors with all five entry modules present; `vite build` built. Against the real service with no engine: chip, status bar and Scene note read "Engine not available" and the viewport showed the service sentence. Against a stand-in JSON-lines engine outside the repo, in headless Chrome: catalogue loaded, scene tree showed 4 nodes, the preview converged ("Settled · 128 samples") with frames shown, a drag changed the engine camera, a row click selected, the eye toggle hid the node and the render re-converged, ArrowUp on Focal length gave 51 mm and Mod+Z returned 50 mm, Mod+K opened the palette with engine commands. Not verified: the real engine, `workspace.load` from Home end to end, pan and wheel zoom by hand, the screenshot inside Tauri, light themes.

## Engine commands the window sends

### src/ui/*, src/shell/commands.ts · names and fields the engine must match
- refers-to: src/shell/commands.ts :: run, undo, redo; src/ui/pages/*.ts :: CAMERA_TABLE, ENVIRONMENT_TABLE, IMAGE_TABLE, RENDER_TABLE
- kind: rationale
- logged: v0.2.0 · 2026-12-02
All through `POST /api/engine/dispatch {name, args}`: `scene.summary {}` (after load, after every mutating dispatch with an 80 ms debounce, on events); `camera.set` with `{position, target, up}` from navigation or one of `{focal_length_mm}`, `{f_number}`, `{focus_distance_m}`; `camera.frame {}` when present; `environment.set` with one of `{mode: "sky"|"color"}`, `{color: "#rrggbb"}` (display sRGB), `{rotation_deg}`, `{intensity}`; `image.set_style` with `{exposure_ev}` or `{tone_map: "agx"|"aces"|"neutral"|"standard"}`; `render.set_settings` with `{width}`, `{height}` or `{samples}`; `selection.set {ids}`; `node.set_visible`, `node.set_locked`, `node.rename`; `history.undo`, `history.redo` (falling back to `undo`/`redo` or `edit.undo`/`edit.redo`); `document.open {path}`, `document.new {path, title, template}`, `document.import {path, name}`, `document.save {}`, `document.close {}`. The summary is read tolerantly (`revision`, `document`, `nodes`, `selection`, `camera`, `environment`, `image`, `render`, `bounds`, `can_undo`, `can_redo`); ids are best sent as decimal strings, since u64 keys do not survive JSON numbers past 2^53. Replies may carry `change: none|display|region|full`, else the catalogue entry's level decides. Seam note: fsh-scene's own commands take `{index, values}` for `camera.set` and `{values}` for `environment.set` and `image.set_style`, with other field names (`focus_distance`, `exposure`), and use `scene.set_visible`, `scene.set_locked`, `scene.rename`; fsh-commands must map the window's shapes, or one side changes.

## The splash

### public/splash.html · the desktop splash page
- refers-to: public/splash.html :: formshotSplashDone; ../src-tauri/src/reveal.rs :: show_main; ../src-tauri/tauri.conf.json :: windows[splash].url
- kind: rationale
- logged: v0.2.0 · 2026-12-02
The family's splash (FormSculpt, FormSurface and FormFabric are the same file with their names): a 360 by 200 rounded dark card, the mark, "Starting FormShot" and the family gradient bar that eases to 92% over 2.6 s, then completes when the shell calls `window.formshotSplashDone()`. The mark is the FormShot logo inlined as SVG (the family points at `favicon.png`, which FormShot does not have), so the page needs no other file. Literal colours are the family's splash values: the page loads before the app's tokens exist. As in the family, the page lives in `frontend/public/splash.html`, so Vite serves it at `/splash.html` in development and copies it into `dist/` for `"url": "splash.html"` (moved there from `frontend/splash.html` by the seams pass, since `vite build` did not copy it from the root).

## Translations

### src/i18n/ · cs, hu, uk, tr
- refers-to: src/i18n/locales/{cs,hu,uk,tr}.json; src/i18n/modules/{dock,home,menu,settings,workspace}/{cs,hu,uk,tr}.json
- kind: rationale
- logged: v0.2.0 · 2026-12-02
All six tables translated (locales 44, dock 131, home 115, menu 78, settings 111, workspace 132 keys). Menu, settings, dock and Home wording reused from formsurface and formdeck where the same English key exists (about 165 keys per language). "Chat" stays untranslated as a product name. Plural-bearing strings ("Move {n} projects...", "{n} parts") are written count-neutral, because a table has one value per key. 3D terms: cs render, vzorky, clonové číslo; hu renderelés, minták, tónusleképezés; uk рендер, семпли, тональне відображення; tr render, örnekler, ton eşleme. Unsure: cs "Cutaway", cs, uk and tr "Turntable", uk "Gem" and "Shelves", the theme names "Mono Ink" and "Rose Noir"; a native review of the long dock help texts is advisable. Checked by a throwaway script outside the repo: valid JSON, keys and order equal to English, placeholders and ellipses kept, no em dash.

### src/i18n/ · es, pt-BR, fr, de
- refers-to: src/i18n/locales/{es,pt-BR,fr,de}.json; src/i18n/modules/*/{es,pt-BR,fr,de}.json
- kind: rationale
- logged: v0.2.0 · 2026-12-02
24 files, 611 keys per language. Register: es tu, pt-BR você, fr vous, de du (the sibling de Home used Sie; changed to du to match dock and settings). "Agent Dock" is Panel de agentes, Painel de agentes, Panneau des agents, Agentenleiste. Viewport: es and fr "Vista 3D", pt-BR and de keep "Viewport". de writes "..." with a leading space as the sibling de tables do. Unsure: "Paint" (material category, as a noun), "Shelves", "Cutaway", "Settled", "It asked to {what}." (word order depends on how {what} is built), pt-BR "Accent" as Destaque. Checked by a read-only script: keys, order, placeholders, no em dash, indentation identical to the English table.

### src/i18n/ · id, th, vi
- refers-to: src/i18n/locales/{id,th,vi}.json; src/i18n/modules/*/{id,th,vi}.json
- kind: rationale
- logged: v0.2.0 · 2026-12-02
18 files, all six tables. Terms follow formsurface and formdeck where they exist (id Anda, Agen, Templat, Tempat Sampah; th เอเจนต์, เทมเพลต; vi Tác nhân, Mẫu, Thùng rác). Values left in English are product names, a few neutral words (OK, Menu, Status, ACES, AgX, PBR Neutral) and loanwords. Unsure: th "Samples" (แซมเปิล, Blender style, where siblings used ตัวอย่าง), vi Viewport (Khung nhìn), "It asked to {what}." (needs {what} to be a verb phrase), id "Tone map" and "f-number".

### src/i18n/ · it, nl, da, fi
- refers-to: src/i18n/locales/{it,nl,da,fi}.json; src/i18n/modules/*/{it,nl,da,fi}.json
- kind: rationale
- logged: v0.2.0 · 2026-12-02
24 files, all six tables, original indentation kept (1 space in locales, dock and settings; 2 in home, menu and workspace). Terms reused from formsurface, formdeck and formsculpt where they exist. it: Light object is Luce (theme Light is Chiaro), Turntable Piatto rotante. nl: Home (shell) and the Start page are both Start, as the family. da: Viewport kept. fi: Viewport Katseluikkuna, kept apart from View (Näkymä). Unsure: nl "Settled" (Uitgekristalliseerd, could be Voltooid), fi "Agent Dock" (Agenttitela).

### src/i18n/ · nb, sv, ru, pl
- refers-to: src/i18n/locales/{nb,sv,ru,pl}.json; src/i18n/modules/*/{nb,sv,ru,pl}.json
- kind: rationale
- logged: v0.2.0 · 2026-12-02
24 files, all six tables, validated for JSON, key set and order, placeholders, no em dash, ellipses and spaces. Terms reused from formsurface, formsculpt and formdeck. Values left in English on purpose: names, ACES, AgX, PBR Neutral, the Apache copyright line, and words that are the same in the target language. Unsure: nb and sv "Turntable", ru "Tone map" (Тональная компрессия) and "Look" (Стиль), pl "Viewport" (Widok 3D), "Settled", "Shelves", "sweep" in the template description.

### src/i18n/ · zh-CN, zh-TW, ja, ko
- refers-to: src/i18n/locales/{zh-CN,zh-TW,ja,ko}.json; src/i18n/modules/*/{zh-CN,zh-TW,ja,ko}.json
- kind: rationale
- logged: v0.2.0 · 2026-12-02
24 files, 611 keys per language; 197 strings reused from formsurface and formdeck. zh-CN 渲染, 材质, 采样, 色调映射, 视口; zh-TW 算繪 (Blender's zh-TW term), 取樣, 視埠; ja レンダリング, マテリアル, F値; ko 렌더, 머티리얼, F값. Unsure: "It asked to {what}." word order in ja, ko and zh; ko "Focus distance" (초점 거리(대상), kept apart from Focal length); zh-TW "Data folder" (資料目錄); "Shelves" and "Paint" translated literally; the sibling "Open project" meant "opened project" and is translated here as the action.

## Seams pass

### src/shell/commands.ts, src/ui/workspace.ts, src/engine/render.ts · Home and Preferences wiring
- refers-to: src/shell/commands.ts :: preference, thumbnail, file.save, workspace.load, workspace.close; src/ui/workspace.ts :: render.options; src/engine/render.ts :: RenderLoop.options, begin
- kind: decision
- logged: v0.2.0 · 2026-12-02
The workspace already emitted `ui.workspace.loaded`, `saved` and `closed`. Added: `workspace.load` keeps Home's `project` id (cleared by `workspace.close`); after `document.save`, Save scales the last preview frame to 480 px wide (WebP, PNG where the webview cannot encode WebP) and sends it to `library.saveThumb`, then emits `ui.workspace.saved {title, project}`. `library.saveFile` is not called: `document.save {}` writes `project.fshot` at the path Home gave (`<projects folder>/<id>/project.fshot`), which is the library's own file, and the window never holds the bytes. Home's `file` and `meshUrl` arguments stay unused for the same reason (the engine reads paths). Preferences are read through `settings.get` (`preference(key)`): a new document gets `render.set_settings {samples}` from `renderSamples` when it differs from the summary, and the preview's `render.start` carries `denoise` from `viewportDenoise` (`RenderLoop.options`); changing that preference restarts the preview. The engine side of `render.start {denoise}` is not defined in RUST_SEAMS yet: fsh-commands must accept or ignore it.

### src/shell/home.ts · Home's two preferences
- refers-to: src/shell/home.ts :: PREF_LAUNCH, PREF_CLOSE, pref, setPref
- kind: decision
- logged: v0.2.0 · 2026-12-02
Home read and wrote its own localStorage keys (`formshot.autoShowHome`, `formshot.homeOnLastClose`), so its toggles and the Preferences window's `homeAtLaunch` and `homeOnLastClose` disagreed. `pref` now reads `settings.get` and `setPref` writes `settings.set` with those two ids (missing values count as on). Removed code:
```ts
const PREF_LAUNCH = 'formshot.autoShowHome';
const PREF_CLOSE = 'formshot.homeOnLastClose';
function pref(key: string): boolean {
  try { return localStorage.getItem(key) !== 'false'; } catch { return true; }
}
function setPref(key: string, on: boolean): void {
  try { localStorage.setItem(key, JSON.stringify(on)); } catch { return; }
}
```
Home's template fallback (`service` ids on each template) stays: removing it touches the type, four entries and the lookup. The service now lists exactly Home's four ids, so the first id of each list matches.

### src/ui/glyphs.ts, src/shell/settings-pages.ts, src/shell/home.ts · icons for the shared registry
- refers-to: src/ui/glyphs.ts :: part, group, cutaway, shading, frame, screenshot, star; src/shell/settings-pages.ts :: LOCAL_ICONS; src/shell/home.ts :: cloudOff, pinIcon
- kind: stub
- logged: v0.2.0 · 2026-12-02
Hand-drawn icons outside `src/shell/icons.ts`, left where they are and candidates for the shared icon module: the workspace's `part`, `group`, `cutaway`, `shading`, `frame`, `screenshot`, `star` (unused so far), the Preferences window's `interface`, `workspace`, `keyboard`, `fold`, and Home's `cloudOff` and `pin`.

## The live viewport

### src/engine/raster/*, src/ui/raster-view.ts · raster modes in WebGL2
- refers-to: src/engine/raster/renderer.ts :: RasterRenderer, cameraMatrices, rayAt; src/engine/raster/scene-data.ts; src/engine/raster/gl.ts :: Program, Target; src/engine/raster/shaders.ts; src/engine/raster/math.ts; src/ui/raster-view.ts
- kind: rationale
- logged: v0.3.0 · 2026-12-02
The entry "the window draws no scene pixels" above is superseded: the window now draws Solid, Wireframe and Material preview itself with WebGL2, and an outline overlay over the path-traced frame. Geometry comes from `scene.meshes` (instances with row-major world matrices, display colours, metalness and roughness) and `GET /api/engine/mesh/{key}` (FSHM v1 binary: 16-byte header `FSHM`, version 1, vertex count, index count, then f32 positions, f32 normals, u32 indices, little endian), falling back to `scene.mesh_data` base64 when the route answers 404 or 405; meshes are cached by key and revision and normals computed when absent. `RasterRenderer` draws into a 4x MSAA target (capped by MAX_SAMPLES) blitted to the canvas, builds one VAO per mesh once and wireframe edge buffers lazily, and redraws only on invalidation (camera, instances, selection, size, style, lines). Shaders: a camera-relative studio matte for Solid, an analytic studio light with an environment-BRDF approximation for Material preview (from the engine's metalness and roughness, else `material_params`, else nothing; the old type-name guess table is gone), a top-down contact shadow with a separable blur, the ground, and an id pass (RGBA8, index + 1, alpha marks selection) that serves picking, box selection and the selection outline. The path tracer is stopped (`render.stop`) while a raster mode shows; returning to Rendered holds the raster picture until a fresh streamed frame arrives (at most 5 s), so the old position never flashes.

### src/ui/navigation.ts, viewport-input.ts, view-camera.ts, view-commands.ts · navigation, presets and framing
- refers-to: src/ui/navigation.ts :: presets; src/ui/viewport-input.ts :: input router, regionArmed, region; src/ui/view-camera.ts :: onInteraction; src/ui/view-commands.ts; src/ui/view-state.ts
- kind: rationale
- logged: v0.3.0 · 2026-12-02
The FormShot preset: left drag orbits, middle or right drag pans, Alt with right or middle drag dollies, the wheel zooms, Alt+wheel changes the focal length, Ctrl+wheel or pinch dollies toward the cursor; trackpad scroll orbits and Shift+scroll pans; touch orbits with one finger, pans and pinches with two. Because a plain left drag orbits in this preset, box selection is Shift or Ctrl with a left drag; presets that leave the left button free box-select with a plain drag (`view.navigation.<preset>`). Camera drags send `camera.set` at most once per animation frame, `render.interaction {active: true}` before the first and `{active: false}` then `history.barrier` at release. Commands: `view.mode {mode}` and `view.mode.render|material|solid|wireframe`, `view.frame` (F: the selection, else everything), `view.frameAll` (Shift+F), `view.resetCamera` (Home), `view.look.front|back|left|right|top|bottom` (Alt+Mod+1 to 6), `view.guides.thirds` (O), `center` and `safe`. The shell's label for `view.frame` is now "Frame Selection", so the View menu no longer shows two "Frame All" rows.

### src/ui/picking.ts, gizmo.ts, gizmo-control.ts, overlay.ts, scene-outlines.ts, src/engine/scene-graph.ts · picking, selection and the gizmo
- refers-to: src/ui/picking.ts; src/ui/gizmo.ts :: handles, placement.axes; src/ui/gizmo-control.ts :: drag, interacting; src/ui/overlay.ts; src/ui/scene-outlines.ts :: lightOutline, camera outlines; src/engine/scene-graph.ts :: SceneGraph, Placement
- kind: rationale
- logged: v0.3.0 · 2026-12-02
A click runs `view.pick` and falls back to the raster id buffer; Shift adds, Ctrl toggles, Ctrl+Shift removes, Alt or a double click selects at group level; box selection reads the id buffer (visible parts only). The selection outline is drawn from the id pass in every mode, over the path-traced frame too. `SceneGraph` reads local placement from the summary's `trs`, then the 16-number `transform`, then a legacy Trs object, and world placement from `world`; `Placement.axes` gives orthonormal local axes for local-space handles. Gizmo modes: universal (Q), move (W), rotate (E), scale (R), world or local space (`gizmo.space`). Drags preview locally, send `scene.set_transform` at most once per frame in order, wrap several nodes in `history.begin_group`/`end_group`, and send `history.barrier` and `render.interaction` at release; a press that does not move sends nothing. Ctrl snaps to a decade grid, 15 degrees and 0.1 scale. Light outlines come from node `shape` and `size` (spot emitter, cone and blend ring; disc; point radius; sun angular diameter; rectangle), cameras from `fov_x`, `fov_y` and `aspect`, orthographic cameras as a box; lights hidden through a parent are skipped.

### src/ui/viewport.ts, hud.ts, device-menu.ts, stacked.ts, statusbar.ts, src/engine/devices.ts · the chip, the device menu and a stable frame
- refers-to: src/ui/hud.ts :: hudTitle, regime labels; src/ui/device-menu.ts :: DeviceMenu; src/engine/devices.ts :: parseDevices, parseEngineView, qualityOf, regionArgs; src/ui/stacked.ts :: stackedHtml, showStacked; src/ui/viewport.ts
- kind: rationale
- logged: v0.3.0 · 2026-12-02
The state chip reads the engine that is drawing on every paint (no cached label), so after a fallback it names the streamed engine, and its tooltip says "Not drawing in the window because: {reason}". It shows the regime with the resolution scale and converged share (Moving · 60% resolution, Refining · n of 256 · 80% converged, Settled · n samples). The frame's `data-engine` follows the drawing engine and hides a stale canvas. The island's device menu lists `render.devices` (unavailable rows disabled with their reason), a quality radio (smooth, balanced, sharp), an adaptive sampling checkbox, a region row, a link to Preferences > Rendering, a header "Drawing: device · backend · engine" and a reserved two-line note; its changes apply to the session (`render.set_device`, `render.viewport`), saved choices stay on the Preferences page. The window command `render.region` is enabled only when the engine catalogue has `render.region`, which it does not yet, so the row and the Render menu item are disabled with that reason; proposed arguments are `{x, y, width, height}` as fractions of the image, `{clear: true}` to clear. Text that changes (chip, status segments, shading labels) is laid out with all its labels stacked in one grid cell, so the width is the widest label's and nothing shifts. Seven labels shared with other namespaces are not added to the workspace tables, because namespaces merge alphabetically and workspace English placeholders would hide their translations.

### src/shell/settings-pages.ts · Rendering preferences
- refers-to: src/shell/settings-pages.ts :: device block, Viewport group; src/shell/commands.ts :: view.frame label
- kind: rationale
- logged: v0.3.0 · 2026-12-02
Render device is a block filled from `render.devices` ("Best graphics card (GPU)" when one is available, unavailable adapters disabled with their reason), applied through `render.set_device` with its note shown. The Viewport group has Viewport quality (smooth, balanced, sharp) and Adaptive sampling, sent with `render.viewport` and stored per machine in the service's `render` settings, which the service re-applies at each engine session start. 15 strings went into the settings namespace. There is no `formshot.viewportEngine` setting on this page yet, so the WebGPU choice is read from localStorage (see the next entries).

### (viewport) · verification of the raster side
- refers-to: src/ui/viewport.ts :: (module)
- kind: verification
- logged: v0.3.0 · 2026-12-02
`npx tsc --noEmit` clean; `vite build` passes; the i18n key-set check passes with 204 workspace keys in every table. Against a service with the release engine and lavapipe (render.devices: cpu, gpu:0 Vulkan with ray queries, gpu:1 GL), in headless Chrome with SwiftShader WebGL2, screenshots looked at: solid, wireframe, material and rendered agree in framing; click pick and box select with outlines; F, Shift+F, top view, pan and zoom; gizmo move with one undo step that Mod+Z restored, a snapped 90 degree rotation, a local-axis drag on a rotated cube moving by the tangent of its rotation; spot, disc and camera outlines; a material change previewed as polished metal; the chip going Moving, Moving · 60% resolution, Refining, Settled; gpu:0 and gpu:1 drawing streamed frames from the device menu. DOM stability with a 4x CPU throttle and a cache-ignoring reload, then mode switches, pick, gizmo drag, orbit and the device menu: layout-shift entries went from 14 (CLS 0.00733) to 2 (CLS 0.00015), both from the top bar's Render/Stop button, which changes width with its label; 0 of 277 sampled frames were black while moving. Not run: a real GPU, Tauri, trackpad, touch and Safari gestures (code paths only), the region drag (no engine command), context loss, child nodes under scaled parents.

### src/engine/viewport-engine.ts, render.ts · two viewport engines behind one seam
- refers-to: src/engine/viewport-engine.ts :: ViewportEngine, ViewportEngineProvider, registerViewportEngine, viewportEngines, chooseViewportEngine, loadOptionalEngines, drawingKind; src/engine/render.ts :: RenderLoop (kind 'streamed'), streamedProvider, suspend
- kind: decision
- logged: v0.3.0 · 2026-12-02
A viewport engine has `start(canvas)`, `stop()`, `setCamera`, `status()`, optional `onStatus`, `setInteraction`, `suspend`, `label` and `fallbackReason`. `RenderLoop` is the streamed engine: it polls `/api/render/status` and draws `/api/render/frame` PNGs into its canvas, reads `regime`, device, backend, `resolution_scale` and the converged share, fetches frames only when samples are above 0, and treats the film as empty after `render.start` while `render.status` still repeats the start reply's stats (the engine keeps the previous job's numbers for about half a second). Optional engines join through `import.meta.glob` of `src/engine/gpu/viewport.ts` (`provider` or `register(add)`), so `vite build` passes when they are absent; the highest-priority available provider wins (WebGPU 10, streamed below) and the reasons the others gave reach the chip's tooltip.

### src/engine/gpu/* · WebGPU in the window, the guard and the fallback
- refers-to: src/engine/gpu/wasm.ts; src/engine/gpu/probe.ts :: viewportEngineChoice, ENGINE_KEY, guardMs, failedEarlier, rememberFailure, maxSide, parseRefusals; src/engine/gpu/engine.ts :: GpuEngine, rawStatus, picture; src/engine/gpu/mirror.ts :: ServiceMirror; src/engine/gpu/viewport.ts :: provider, register
- kind: rationale
- logged: v0.3.0 · 2026-12-02
`wasm.ts` loads `../pkg/fsh_wasm.js` through `import.meta.glob`, so the package is optional at build and at run time. The probe answers in order: the choice (`?gpuview=auto|window|streamed`, the older force and off accepted; then `settings.get {key: "formshot.viewportEngine"}`; then localStorage `formshot.viewportEngine`; then the older `formshot.gpuview`; default auto), a failure remembered in this tab (sessionStorage `formshot.viewportEngine.failed`, skipped when the choice is window), `navigator.gpu` and an adapter, the package and its init, and the scene's Feature refusals. Any "no" keeps streamed frames and gives the plain reason. `GpuEngine` then mirrors the service into its own `Session` (exact `.fshot` bytes from `GET /api/engine/snapshot`, falling back to `file.snapshot` over dispatch, then to the lossy mesh rebuild for engines without either), creates the viewport on its own canvas (`formshot.gpuview.maxSide`, default 1280) and draws from requestAnimationFrame. The guard: `create_viewport` (the kernel compile) and the first completed pass race a timer (`formshot.viewportEngine.guardMs`, default 45,000 ms); on timeout or error it falls back to streamed frames with "The GPU path tracer did not start within 45 s; the window shows streamed frames", remembers the reason for the tab, and frees a viewport that arrives late. At run time a thrown `frame()` (device lost, GPU error) also hands over to the streamed engine and emits `ui.gpuview.fallback {reason}`. While it runs, the mirror polls every 600 ms: with `content_revision` in the summary it reloads only when that moves (one summary call per poll), otherwise it compares summary and mesh listings without camera, selection, history and revision. The camera never goes through the poll: `setCamera` writes `camera.set` into the local session and one uniform. Edits still go to the service, and the poll brings them back. `rawStatus()` adds startup times (`createMs`, `firstPassMs`), the mirror mode, bytes and notes; `?gpuview-debug` keeps the engine at `window.__formshotGpuview`. The gpuview namespace has 17 strings, with English placeholders in the 23 language tables and es-MX and fr-CA empty, as in other namespaces.

### src/engine/gpu/* · what ran in the browser
- refers-to: src/engine/gpu/engine.ts :: (module)
- kind: verification
- logged: v0.3.0 · 2026-12-02
`npx tsc --noEmit` clean; `vite build` passes with the package (it emits `fsh_wasm_bg-*.wasm`) and without it; `setup/i18n.py check` 100%. Headless Chromium 1243 with SwiftShader WebGPU, the real built app and a service with the release engine, each browser in a memory cgroup: WebGPU was chosen by default (chip "Starting · google swiftshader · WebGPU in the window") and the mirror loaded the exact snapshot (549,663 bytes, no notes); the megakernel never finished compiling and was OOM-killed at the 4,000 MB limit at about 107 s. With the 45 s guard it fell back with the sentence above and CPU frames drew; with a 20 s guard it fell back at 18 to 20 s, and the next visit in the same tab went straight to streamed frames with no GPU engine made. Preference streamed: "WebGPU viewport not used: WebGPU in the window is turned off". Package absent: "The browser engine package is not built (run ./formshot engine wasm)". Destroying the GPUDevice mid-run (with the earlier placeholder kernel, which did draw): the chip's nodes switched to "cpu · Streamed frames (WebGPU off)" with the loss in the tooltip. A WebGPU canvas is never composited by these headless builds, so the drawn pictures were read back with `read_picture()`. Not run: a real GPU browser, so the path tracer in the window has drawn no frame; the content-revision reload, a run-time loss after a real start and the moving regime with the real kernel (the poll starts after the first pass); Safari, Firefox, Tauri; HDRI environments (the snapshot carries a path on the service machine).

## Import and opening files

### src/ui/import/index.ts · taking over file.import
- refers-to: src/ui/import/index.ts :: mount, openGiven; src/shell/commands.ts :: file.import; src/shell/registry.ts :: getCommand
- kind: decision
- logged: v0.6.0 · 2026-12-02
The workspace (src/shell/commands.ts) still registers `file.import` before this module mounts, and the registry throws on duplicates, so `mount` takes the registered spec from `getCommand('file.import')` and replaces its label, description, icon, enabled and run in place (Mod+I stays); when the id is free it registers it itself. Args: none opens the picker, `{path}` or `{paths}` open the sheet for those paths, `{files}` (File objects) upload first. Also registered: `import.files {files?, paths?, path?}`, `file.reimport` (the `scene.summary` selection as `nodes`, else every part), `import.recent {path}`, `import.clearRecent`, File menu entries Reimport and Recent Imports (localStorage `formshot.import.recent`, 8 at most). After `done` the module emits `scene.changed` and `document.changed` locally (the workspace refreshes and kicks the render) and `ui.import.done {name, path}`; framing is the engine's `frame` option so the import stays one undo step. Closing the sheet while an import runs leaves the job running and its toast still arrives; queued files are dropped with a toast.

### src/ui/import/engine.ts, sheet.ts · probe, jobs and the sheet
- refers-to: src/ui/import/engine.ts :: probe, ImportJob, parseProbe, resultCounts; src/ui/import/sheet.ts :: ImportSheet
- kind: decision
- logged: v0.6.0 · 2026-12-02
The module keeps its own catalogue view (reloaded on `hello` and `resync`) and falls back when commands are missing: no `import.start` means a direct `file.import`, no `file.reimport` disables Reimport. `ImportJob` runs `import.start`, polls `import.status` every 200 ms and sends `import.cancel`. Reply parsing is tolerant (counts as numbers or arrays, warnings as strings or `{message}`). The sheet (a wide `Dialog`) sends `path, units, up_axis, stand_on_floor, center, frame, merge` and `cad_quality` only for .step, .stp, .iges and .igs. Units default to the probed unit (declared, else guessed) while untouched, and a guess shows a plain warning under the field; up axis, the four switches and CAD quality persist in localStorage `formshot.import.options` (defaults auto, floor on, centre on, frame on, merge off, medium). Import All applies the options to the remaining files with units staying automatic unless changed. Every row has a fixed height, the CAD and progress rows are reserved with `visibility`, the bar moves by `transform: scaleX(var(--fsh-imp-fraction))`: a PerformanceObserver saw zero layout shifts during imports. cad-ui added one region at the end of `open()` (`runCommand('cad.sheet', {select, row})`, plus the registry import line) and reads the selected option's `data-quality` JSON in `options()`.

### src/ui/import/upload.ts, desktop.ts, drop.ts, src/shell/home.ts · browser uploads, desktop paths and drops
- refers-to: src/ui/import/upload.ts :: groupFiles, droppedFiles, Sending, removeUpload; src/ui/import/desktop.ts :: listenOpens, expandPaths; src/ui/import/drop.ts; src/shell/home.ts :: Home.openFiles
- kind: decision
- logged: v0.6.0 · 2026-12-02
In a browser the model goes to `POST /api/imports` (part `main` plus sibling parts `files` with relative names, only for glTF and OBJ, which read files beside them) with progress and abort through XMLHttpRequest; a cancelled, failed or aborted upload, or a sheet closed before import, deletes its folder, while a finished import keeps it for Reimport (the service sweeps it after 24 hours). On the desktop the real path from the open panel (`plugin:dialog|open`) or the native drop (`onDragDropEvent`) is used, never an upload, and folders go through `/api/imports/scan`. The drop overlay lives in `#overlay-root` at `var(--z-modal)`. Home's `openFiles` gained one hunk: with `import.files` registered, a model dropped or picked on Home starts a new project from the default template named after the file and imports into it; the model then lives in `.imports/<id>/` instead of `mesh.<ext>` in the project folder. A native drop on Home creates the project with `file.new {title}` unless a DOM drop happened within 600 ms.

### src/ui/import/desktop.ts, index.ts · files given at launch
- refers-to: src/ui/import/desktop.ts :: listenOpens; src/ui/import/index.ts :: openGiven
- kind: decision
- logged: v0.6.0 · 2026-12-02
Inside Tauri, `listenOpens` listens to `formshot://open-paths` first and then drains `take_pending_opens` (which also tells Rust the window is ready), so nothing is lost or doubled; outside Tauri it does nothing. `openGiven(paths)` serialises batches and waits up to 60 s for the import catalogue, because files given at launch arrive before the engine is up. The first `.fshot` opens through `workspace.load {path, title, saved: true}` after a confirm when the open document has unsaved changes; extra `.fshot` files get a toast. Models go to the sheet (several with Import All) when a document is open, else `file.new {title: stem}` first; when Home covers an open document, `ui.workspace.loaded` closes it. Rust's `OPENABLE_EXTS` in src-tauri/src/main.rs lists every import format and `.fshot`, but only files: folders given by the system never reach the window.

### src/i18n/modules/import/ · strings
- refers-to: src/i18n/modules/import/strings.json and the language tables
- kind: decision
- logged: v0.6.0 · 2026-12-02
88 strings (83 for the sheet, drops and menus, 5 for opening given files). es.json was written by hand and the 22 other placeholder tables are byte copies of it, the repository's precedent for placeholder tables; es-MX and fr-CA are `{}`. The translators' pass has since filled the 23 non-regional tables (see the translations entry under The material library).

### (import window) · verification
- refers-to: src/ui/import/ :: (module)
- kind: verification
- logged: v0.6.0 · 2026-12-02
`npx tsc --noEmit` and `vite build` clean; `./formshot i18n check` exits 0. Headless Chrome against a stand-in engine (the 0.4.0 engine wrapped to answer `import.*`), screenshots looked at: Mod+I picker, a GLB uploaded and probed (10,240 triangles, Millimetres preselected with the guess warning), progress, done toast and the framed render; Cancel mid-import deleting the upload; three files with Import All; a three-file drop on the viewport; Recent Imports; Reimport reaching `file.reimport`; a degraded catalogue; a damaged GLB's reason in the sheet; a drop on Home making a new project; a throttled 11 MB upload with its percentage and Cancel removing the partial folder. Launch opens ran with a stubbed `__TAURI_INTERNALS__` and a stand-in engine: a pending model at launch on Home, a `.fshot` event, two models in a workspace (sheet "1 of 2"), a dirty document asking first. Not run: anything inside real Tauri (the open panel, native drag and drop, real open-paths payloads), browser folder drops through `webkitGetAsEntry`, the real `import.*` commands from the window.

## CAD and hand-offs

### src/ui/cad/index.ts, quality.ts, picker.ts, settings.ts · the CAD Import page and the default quality
- refers-to: src/ui/cad/index.ts :: mount; src/ui/cad/quality.ts; src/ui/cad/picker.ts :: QualityPicker; src/ui/cad/settings.ts; src/ui/cad/service.ts :: worker
- kind: decision
- logged: v0.6.0 · 2026-12-02
The module `cad` registers the Preferences page "CAD Import" (id `cad`, order 62, group Files), `cad.settings` (File menu), `cad.fetchWorker`, `cad.sheet` (palette false), `scene.retessellate` (Scene menu and `context.part`) and `file.importCad`, which the File menu had listed as not built and which now opens the import picker. Presets mirror the engine's (draft 0.002 and 30, medium 0.0005 and 20, high 0.00015 and 12, ultra 0.00005 and 6); custom chord and angle are checked against 0 < chord <= 0.1 and angle 1..90, and chord is shown as a percentage of the model size. The default lives in localStorage `formshot.cad.quality` (a preset name or the object) and `ui.cad.quality` announces a change. The page shows status, version, program path (truncated from the left in a `bdi`), where it was found, this computer's triple and what is published, a reserved two-line reason, Download, Cancel (enabled only when the service says `cancellable`, which it never does today), Check the worker (`cad.status {probe: true}`), and a reserved progress row moved by `scaleX`. `service.ts` is one store for the page and the sheet over `GET /api/cad/worker`, `POST /api/cad/worker/fetch` and the `cad.worker` events.

### src/ui/cad/offer.ts, parts.ts, retess.ts · the sheet hook, CAD parts and re-tessellation
- refers-to: src/ui/cad/offer.ts :: attachSheet; src/ui/cad/parts.ts :: cadIndex, zipMember; src/ui/cad/retess.ts :: openRetessellate
- kind: decision
- logged: v0.6.0 · 2026-12-02
`cad.sheet` sets the sheet's CAD quality to the stored default (a custom default adds an option "Custom (0.03%, 15°)" carrying `data-quality`) and inserts one reserved 36 px line under the CAD row, shown only while the file is STEP or IGES and the worker is missing, downloading or just installed, with a Download button and progress; it is inserted in the same task as `dialog.open()` so the sheet opens at its final height. `scene.summary` carries no node metadata, so `cadIndex` reads `scene.json` from the project snapshot (a 40-line stored-zip reader) and keeps parts with `source.cad`; it re-reads the cheap summary on events and fetches the snapshot again only when the part ids, triangle counts or document path change. The re-tessellate dialog offers Selected CAD parts or All CAD parts with counts, shows the source files, the quality now and triangles now, takes a new quality, and asks `cad.estimate` only if the engine lists it (no engine does). Apply runs `scene.retessellate {quality, nodes?}`; the engine sends no progress, so the reserved row is indeterminate with elapsed seconds, and success closes with a toast naming the triangle change and an Undo action. The command is disabled with the reason when the engine lacks it, when nothing came from STEP or IGES, or when the selection holds no CAD part. The Scene inspector page has no hook for extra rows, so no CAD source line was added there.

### src/ui/handoff/ · the consent prompt and Open a Hand-off
- refers-to: src/ui/handoff/index.ts; service.ts; describe.ts; prompt.ts; browse.ts; settings.ts; handoff.css
- kind: decision
- logged: v0.6.0 · 2026-12-02
One `fsh-scrim`/`fsh-dialog` built once in `#overlay-root` and patched per offer: title, "1 of n", "<App> is handing over <title>: <what>.", Sent as, Contents, Maps and From (from `POST /api/handoff/inspect`), Add to this document or As a new document, then Decline, Open once, Always allow <App> (hidden when the app is unknown); Escape declines; its size is reserved so it keeps one box between offers. `handoff.browse` ("Open a Hand-off...", File menu) lists `GET /api/handoff/available` or takes a path; `handoff.settings` opens the Preferences page `handoff` with ask, always or block per app and the watched folders. 60 strings in the `handoff` namespace; the tables were first written by a script as new files with English placeholders and later translated.

### (CAD and hand-off window) · verification
- refers-to: src/ui/cad/, src/ui/handoff/
- kind: verification
- logged: v0.6.0 · 2026-12-02
CAD: headless Chrome over CDP against a release engine and a real cache: the page showed Not installed with the published record (7,061 files, 955 MB); Download fetched occt-8.0.1 for real (download about 20 s, unpack and verify about 60 s) and the facts switched to Installed; Check the worker gave "occt-8.0.1, OpenCascade 8.0.1, protocol 2"; the sheet with an empty cache offered and ran the download; an import at Custom 0.03 % and 15 degrees gave 4,882 triangles; re-tessellation Draft (2,276), High (7,438) and Undo back with the old part id; the disabled reason with only a plain sphere selected; a worker hello timeout shown in the dialog. The import itself ran through a stand-in hiding `import.start`, since the engine of that base did not route STEP to jobs. Hand-offs: real FormSculpt sends and FormSurface exports during a session gave "1 of 4" prompts; Open once, Always allow, Decline and a blocked app behaved; the dialog kept the same top and height across offers; Open a Hand-off listed seven and opened FormFabric's dress as a new document, path-traced. Not run: Tauri, a download cancel, byte counts, `cad.estimate`, `context.part` (nothing opens it yet).

## Materials

### src/ui/pages/material.ts, src/ui/inspector.ts · the Material page
- refers-to: src/ui/pages/material.ts :: mountMaterialPage; src/ui/inspector.ts
- kind: decision
- logged: v0.6.0 · 2026-12-02
inspector.ts's material page line now mounts `mountMaterialPage` (two lines changed). Sections in order, each mounted once: Materials, Parameters, Textures, Graph, Labels, Library. The page follows the viewport selection (active part, else the first selected part, groups walked down to parts) only when the selection changes, and keeps a just-created key for 4 s until the summary lists it. Labels: `mountLabels` once into a 120 px reserved host, `show(key)` only when the material changes; the labels module is still the reserved stub.

### src/ui/material/store.ts, edits.ts, swatch.ts · reading materials and editing them in one undo step
- refers-to: src/ui/material/store.ts :: MaterialStore; src/ui/material/edits.ts :: Edits; src/ui/material/swatch.ts :: Swatches; src/ui/material/zip.ts; src/ui/material/model.ts
- kind: decision
- logged: v0.6.0 · 2026-12-02
No engine command returns one material's params, slots and graph, so `MaterialStore` uses `material.get {key}` when the catalogue lists it and otherwise reads `GET /api/engine/snapshot` as a stored ZIP (`scene.json` textures, `materials/<key>.json`), skipped when `X-Formshot-Content-Revision` is unchanged. Reads happen only while the page is visible, debounced 90 ms, never during a gesture, and a read that started before a local patch is dropped. It marks itself stale on every mutating dispatch (and asks for a summary refresh when the change level is none, since `material.create` and `material.rename` otherwise never refresh). `Edits.live` coalesces to one command per frame per target and `commit` sends `history.barrier`, so a drag is one undo step. Swatches are 56 px balls drawn into each row's existing canvas: constant materials shaded locally from their params (live while dragging), others from `material.preview_maps`, cached by key and an FNV-1a signature (256 entries), two requests at a time.

### src/ui/material/list.ts, params.ts, slots.ts, image.ts, graph.ts, library.ts · the sections
- refers-to: src/ui/material/list.ts; params.ts; slots.ts; image.ts; graph.ts; library.ts; rows.ts; popover.ts; glyphs.ts; src/styles/material.css
- kind: decision
- logged: v0.6.0 · 2026-12-02
List: fixed 40 px rows patched in place, inline rename on F2 or double click; New (a type picker grouped by category, measured metals under Metal), Assign to selection, Duplicate, Rename, Delete (kept clickable while in use so a toast can say why; a disabled button shows no tooltip in most webviews). Parameters: the Type select with a keep values or reset to type popover (`material.set_type keep`), rows keyed by field from the type's `shown` specs and reused across materials and types, and a collapsed All parameters block (33 fields) built on first open; graph-driven fields are disabled with a Graph tag, slotted fields carry a Texture tag. Textures: one editor per slot with every `TextureSlot` field (rotation in degrees) through `material.set_slot` partials and `material.clear_slot`; Add a map for any free slottable input. Images: the Tauri dialog path on the desktop, a file input and `POST /api/textures` in a browser, the upload deleted when `set_slot` fails. Graph: node count, inputs driven, and Edit graph (`openGraphEditor`). Library: Save to library (`library.save {material, name, category}`), disabled with the reason until the catalogue lists it. Hand-drawn icons (copy, pencil, assign, graph, texture, unlink, bookmark) are in material/glyphs.ts. 152 strings in the `material` namespace.

### src/ui/graph/ · the node editor window
- refers-to: src/ui/graph/index.ts :: openGraphEditor; editor.ts :: GraphEditor; model.ts; commit.ts :: Committer; canvas.ts :: GraphCanvas; views.ts :: NodeView, OutputView; window.ts :: EditorWindow; links.ts :: LinkLayer; interact.ts; ramp.ts; menu.ts :: PickMenu
- kind: decision
- logged: v0.6.0 · 2026-12-02
One editor window per workspace (an overlay panel at `--z-popover`, moved by its header, resized from eight edges, its box in `sessionStorage['formshot.graph.window']`). The editor keeps a local graph and sends it whole with `material.set_graph` after each finished gesture, skipping sends that would not change the last accepted graph; value drags run inside `history.begin_group` (at most one send per frame) so a drag is one undo step. Refusals the window can see (type mismatches using the same conversion table as fsh-scene, loops, self links, output to output) are refused before sending with the reason; a graph the engine still refuses stays on screen with the offending link dashed red, both nodes badged and Revert offered. Outside changes (undo, agents, other views) mark the editor stale and it re-reads 120 ms later and patches only nodes whose shape changed. The output node and the view are kept per material for the session only (the graph has no field for them). The output node shows the `material.preview_maps` base colour; per-node swatches are not built. Keys: Tab or Shift+A add, L connect or disconnect, Delete, Mod+D, copy, cut and paste between materials, F frame, arrows move focus, ? help. A node drag writes one style per node and one `d` per touching link per frame (MutationObserver). 189 strings in the `graph` namespace, 14 others left to the namespaces that already translate them. Like the page, it reads materials through the snapshot when `material.get` is missing.

### src/engine/raster/scene-data.ts, materials.ts, renderer.ts, shaders.ts, src/ui/raster-view.ts · preview maps in the raster material mode
- refers-to: src/engine/raster/scene-data.ts :: MeshData.uv0, MeshData.tangents, FLAG_UV0, FLAG_TANGENTS, SceneMeshes.materials, RasterInstance.tinted; src/engine/raster/materials.ts :: MaterialSource, PREVIEW_SIZES; src/engine/raster/renderer.ts :: setMaterial, hasMaterial, keepMaterials, setEnvironmentTint; src/engine/raster/shaders.ts :: MESH_VS, SURFACE_FS; src/ui/raster-view.ts
- kind: decision
- logged: v0.6.0 · 2026-12-02
The Material preview mode now samples the engine's baked `material.preview_maps` by mesh uv0, so it agrees with where the tracers put a material's colour, roughness, metalness and normal detail on uv-mapped parts. Meshes upload uv0 at attribute 2 and tangents at 3; maps are mipmapped REPEAT textures with trilinear filtering and up to 4x anisotropy (base colour `SRGB8_ALPHA8`, the others `RGBA8`, units 1 to 4), sampled at `(u, 1 - v)` because the bake's row 0 is v = 1. A new upload replaces the old textures only after all four exist, so an edit never flashes the constant look. Constant materials and parts without uv0 use the answer's `values` (or the part colour when tinted). The normal map is tangent space in T = mesh tangent (Gram-Schmidt) and B = sign * cross(N, T), or the screen-derivative frame without tangents (the CPU's dpdu/dpdv fallback). The four Gaussian light lobes became GGX lights (height-correlated Smith, Schlick Fresnel) with roughness widened by each light's size, `a = sqrt(r^4 + 0.5 w0)`; environment terms are scaled by an environment tint (the summary environment's average relative to 0.55). Solid mode is byte for byte the old path. Preview sizes follow the viewport quality (64, 128, 256). Maps are fetched only for materials visible parts wear, one request per material at a time, freed when unused. `?raster-debug` exposes the view at `window.__formshotRaster`.

### (materials window) · verification
- refers-to: src/ui/pages/material.ts, src/ui/material/, src/ui/graph/, src/engine/raster/
- kind: verification
- logged: v0.6.0 · 2026-12-02
Material page, headless Chrome with the CPU throttled 4x against a debug engine: swatches; rubber, copper, ceramic, glass, emissive, fabric, gem, wood and metallic paint created; duplicate, rename, delete refused with the reason; the list followed viewport clicks; roughness drags gave history depth 0, 1, 2 and one undo restored the first; plastic to rubber reset and rubber to metal kept; 33 All parameters rows; an uploaded PNG on base colour with box projection, scale and rotation drags one step each, mirror, linear, multiply, a normal map added and a slot cleared; 22 marked nodes unchanged across edits and switches; zero layout shift during drags. Graph editor: a wood-like graph built by pointer and keys compiled with base_color, specular_roughness and normal outputs; refusals shown before and after the engine; undo and redo without rebuilding nodes; copy and paste into a second material; window box restored from sessionStorage; Add image as one undo step through a stand-in upload route. Raster view: maps matched the baked base colour in orientation on a plane; a material edit fetched only that material with no constant-look frame; a transform edit fetched nothing; texture memory dropped on `material.remove` and came back on undo; quality changes refetched at 64, 128 and 256; the WebGPU mirror read flagged mesh blocks. Not run: Tauri, `library.save` from the page, `material.get` (it does not exist), real touch or trackpad, the WebGPU path tracer (SwiftShader timed out compiling). Swatches and maps of procedural materials were grey on that base; image slots show their fallbacks because the preview bake passes `NoTextures`.

## The material library

### src/ui/library.ts, src/ui/library/panel.ts, grid.ts, thumbs.ts · the panel and its virtual grid
- refers-to: src/ui/library.ts; src/ui/library/panel.ts :: mountLibraryPanel; grid.ts :: VirtualGrid; thumbs.ts :: ThumbLoader; data.ts; state.ts
- kind: decision
- logged: v0.6.0 · 2026-12-02
library.ts now hands its host to `mountLibraryPanel` and keeps only the splitter; the static shelves, categories and empty state of 0.4.0 are gone, and the new state file reads the old `formshot.library.shelf` key once. The grid is virtual: a scroll container with `contain: strict` holds a spacer sized by a CSS variable, tiles are absolutely positioned by `translate3d`, the pool is `(visible rows + 1 + 2 overscan rows) * columns` nodes and item i lives in slot `i % pool`, so scrolling and new results rebind the same nodes in place; tile sizes are fixed per step (72, 96, 128 px plus a 22 px name line). Thumbnails are `<img>` without `src` over a placeholder of the same size, requested only when an IntersectionObserver sees the tile (newest first, three at a time, cancelled when the tile leaves, aborted when nobody waits), at `/api/library/thumbnail/<id>?size=128|256&h=<sha256>` so cached pictures are immutable. One `library.list {shelf?, query?}` per shelf or search change; categories and their twelve counts are computed locally from that reply. Shelves: All, Favorites, Recent, In project (the summary's materials), User. State (shelf, category, query, size, scroll, active tile) is in `localStorage['formshot.library.panel']` and scroll and the active tile are restored only after the first real list arrives. The removed 0.4.0 panel body, quoted in full (the `t` import and the splitter code around it stayed):

```ts
import { el, q, setAttr, setClass } from '../shell/dom';
import { icon } from '../shell/icons';

const SHELF_KEY = 'formshot.library.shelf';
const SHELVES: ReadonlyArray<readonly [string, string]> = [
  ['all', 'All'],
  ['favorites', 'Favorites'],
  ['recent', 'Recent'],
  ['project', 'In project'],
];
const CATEGORIES: readonly string[] = ['Metal', 'Plastic', 'Glass', 'Paint', 'Rubber', 'Fabric', 'Wood', 'Stone', 'Ceramic', 'Liquid', 'Gem', 'Emissive'];

function storedShelf(): string {
  try {
    const v = localStorage.getItem(SHELF_KEY);
    return SHELVES.some(([id]) => id === v) ? v as string : 'all';
  } catch {
    return 'all';
  }
}

function saveShelf(id: string): void {
  try { localStorage.setItem(SHELF_KEY, id); } catch { return; }
}
      const shelves = SHELVES.map(([id, label]) => `<button class="fsh-ws-shelf" type="button" role="tab" data-shelf="${id}" aria-selected="false">${t(label)}</button>`).join('');
      const cats = CATEGORIES.map((c) => `<li><button class="fsh-ws-cat" type="button" data-cat="${c}" aria-pressed="false"><span class="fsh-ws-cat-name">${t(c)}</span><span class="fsh-ws-cat-count fsh-tabular" data-no-i18n>0</span></button></li>`).join('');
      const root = el(`<div class="fsh-ws-lib">
<div class="fsh-ws-lib-head"><span class="fsh-ws-lib-title">${icon('library', 14)}<span>${t('Library')}</span></span></div>
<label class="fsh-ws-lib-search">${icon('search', 14)}<input class="fsh-input" type="search" placeholder="Search materials" aria-label="Search materials" spellcheck="false" autocomplete="off"></label>
<div class="fsh-ws-lib-shelves" role="tablist" aria-label="Shelves">${shelves}</div>
<div class="fsh-ws-lib-body">
  <ul class="fsh-ws-lib-cats" aria-label="Categories">${cats}</ul>
  <div class="fsh-ws-lib-grid" role="list">
    <div class="fsh-ws-empty is-center">${icon('material', 28)}<p>${t('Materials arrive in 0.5.0')}</p></div>
  </div>
</div>
<div class="fsh-ws-splitter" role="separator" aria-orientation="vertical" aria-label="Resize the library" tabindex="0"></div>
</div>`);
      host.appendChild(root);

      let shelf = storedShelf();
      let category = '';
      const paint = (): void => {
        for (const b of root.querySelectorAll<HTMLElement>('.fsh-ws-shelf')) {
          const on = b.dataset.shelf === shelf;
          setAttr(b, 'aria-selected', on ? 'true' : 'false');
          setAttr(b, 'tabindex', on ? '0' : '-1');
        }
        for (const b of root.querySelectorAll<HTMLElement>('.fsh-ws-cat')) setAttr(b, 'aria-pressed', b.dataset.cat === category ? 'true' : 'false');
      };
      q(root, '.fsh-ws-lib-shelves').addEventListener('click', (e) => {
        const b = (e.target as HTMLElement).closest<HTMLElement>('.fsh-ws-shelf');
        if (!b?.dataset.shelf) return;
        shelf = b.dataset.shelf;
        saveShelf(shelf);
        paint();
      });
      q(root, '.fsh-ws-lib-cats').addEventListener('click', (e) => {
        const b = (e.target as HTMLElement).closest<HTMLElement>('.fsh-ws-cat');
        if (!b?.dataset.cat) return;
        category = category === b.dataset.cat ? '' : b.dataset.cat;
        paint();
      });
      const search = q<HTMLInputElement>(root, 'input[type="search"]');
      search.addEventListener('keydown', (e) => {
        if (e.key === 'Escape' && search.value) { search.value = ''; e.stopPropagation(); }
      });
      paint();
```

### src/ui/library/actions.ts, details.ts, drag.ts, drop.ts, save.ts, src/ui/viewport.ts · applying, dragging and saving
- refers-to: src/ui/library/actions.ts; details.ts :: DetailsPopover; drag.ts :: PresetDrag; drop.ts :: attachPresetDrop, dropTarget; save.ts; src/ui/viewport.ts :: inputs
- kind: decision
- logged: v0.6.0 · 2026-12-02
Window command ids are `preset.*` (`preset.apply`, `preset.applyGroup`, `preset.applySameMaterial`, `preset.favorite`, `preset.details`, `preset.remove`, `preset.saveSelected`) because Home already registers `library.*` ids for the project library; the tile menu is `context.library.tile`. Double-click or Enter applies to the selection at part scope through `library.apply`; In project tiles are document materials applied with `material.assign`, the scope resolved in the window. Drag uses pointer events, not HTML drag and drop, so modifier keys and the hint update while dragging: after 5 px a glass hint follows the pointer in `#overlay-root` at `--z-drag`, the part under the pointer is picked each frame from the raster id buffer (or `view.pick`, one request in flight), and the parts a drop would change are shown with the raster selection outline (the viewport has no hover highlight); a drop applies at part scope, Alt group, Shift same material, and a drop on empty space toasts. viewport.ts gained two lines: the import of `attachPresetDrop` and one call after `attachInput` in `inputs()`. Save (`preset.saveSelected`, hidden unless the engine has `library.save`) asks for a name and a category. The grid is one tab stop (`role="listbox"`, `aria-activedescendant`), arrows, Page Up and Down, Home and End move, Enter applies, the menu key or Shift+F10 opens the tile menu. 96 strings in the `library` namespace; a string another namespace already translates keeps that translation.

### (library window) · verification
- refers-to: src/ui/library.ts, src/ui/library/
- kind: verification
- logged: v0.6.0 · 2026-12-02
Headless Chrome with the CPU throttled 4x: 1992 tiles (the 249 presets copied 8 times by a stand-in) scrolled through with 20 tile nodes before, during and after, median frame 16.7 ms; search, category, counts, every shelf, the menu, favourites, details, tile size, keyboard and reload restore all worked; no layout-shift entries. Against lib-engine's real commands and routes with engine-rendered thumbnails (about 12 s each on the loaded machine): ranked search, favourites, the user shelf, details; on the sample scene double-click and Enter applied Gold, polished, one Ctrl+Z restored the old material, a drop applied, Recent listed it; on the product scene a Shift-drop changed Body and Shoulder, an Alt-drop all four parts of the group, one Ctrl+Z undid it. Without library commands the grid says the engine has no `library.list` and the save button is hidden. Not run: Tauri, a real pointer, touch drag (off), `library.thumbnails` batch queueing (unused).

## Labels, window textures and translations

### src/ui/labels/ · the Labels section
- refers-to: src/ui/labels/index.ts :: mountLabels, LabelsSection; model.ts :: placeFromHit; image.ts; place.ts :: PlaceMode; labels.css; src/ui/pages/material.ts
- kind: decision
- logged: v0.6.0 · 2026-12-02
The reserved stub became the Labels section the Material page already mounted (`mountLabels(host, ws)` once into a 120 px reserved host, `show(key)` on material change). It shows the label list (grip, visibility, name, file name, remove) read through `material.labels`, a status line of reserved height and the selected label's fields; the fields block stays laid out (visibility hidden) when nothing is selected and the list reserves three rows, patched with `patchList`. Width and height in mm with a link toggle (proportions from the image size when known), rotation in degrees, depth in mm, opacity, and own roughness and metalness (a checkbox, then the value). Scrubbing sends coalesced `material.label_set` calls that merge, and release or any discrete edit sends `history.barrier`, so a drag is one undo step. Reordering is pointer based (no HTML drag and drop, which the Tauri webview may take for file drops): the row moves by transform, a drop line marks the slot, release sends `material.label_move`. Place on Surface takes the next pointerdown inside `.fsh-ws-vp-frame` through a window capture listener (so selection never sees it; Escape cancels), asks `view.pick` for the node, world point and normal, then `scene.meshes` for that instance's world matrix and material; it refuses a part that does not wear the shown material, and sends one `label_set {origin, normal, up}` in object space (up from world +Y, or world -Z on faces pointing up or down). Add from Image picks an image (the Tauri dialog path, or `POST /api/textures` in a browser) and sends `label_add` with 0.1 m width at the image's proportions; on the desktop the size is unknown until the engine reads it, so a second `label_set` fixes the height (two undo steps there). 40 strings in the `labels` namespace, first English placeholders, translated into the 23 languages by a later pass (tr-7). Verified in headless Chrome against an engine built from the labels branch through a harness copy of the page: empty state, two rows, unchanged section height with 0, 2 and 1 labels, Place on Surface on a cube's front face without changing the selection, a proportional width scrub as one undo step, reorder with the same nodes, hide, own roughness, removal; the shipped page's mount was checked after the merge only by type-checking. Not run: the desktop dialog path.

### src/engine/gpu/textures.ts, texture-worker.ts, wasm.ts, engine.ts · textures for the window's engine
- refers-to: src/engine/gpu/textures.ts :: TextureFeed, WORKER_IDLE_MS; texture-worker.ts; wasm.ts :: compiled; engine.ts :: TEXTURE_CHECK_MS, rawStatus
- kind: decision
- logged: v0.6.0 · 2026-12-02
`TextureFeed` gets embedded bytes from the session (`take_embedded`) and outside files from `GET /api/engine/texture?path=` with `If-None-Match` (a file is fetched once per size and modified time, 304 after), decodes one image at a time in a module worker (`initSync` on the same compiled module the window uses: `wasm.ts` now compiles the `.wasm` itself and passes the module to init, so `compiled()` can hand it over), re-decodes every use of a file only when its ETag changed and otherwise only new uses, forgets validators of paths the document dropped, and stops the worker after 15 s idle (`WORKER_IDLE_MS`); without a worker it decodes in the window with a task yield between images. The engine loads textures after the first mirror sync and before `create_viewport`, and after each mirror change (and every 5 s for outside files, `TEXTURE_CHECK_MS`) before `set_scene`, so the viewport keeps refining the old picture and restarts once. A failed texture samples its fallback and becomes a note in the device menu ("Texture {name} could not be used ({reason}); its material shows the fallback" or the count form) and one console warning; the report survives a fallback to streamed frames. These two strings were in no i18n table at first; they are now in the `gpuview` namespace in every language (tr-7). Run with a stubbed viewport (SwiftShader cannot compile the kernel): textures ready before the viewport was created, all decoded in the worker; a 2048 px, 11.4 MB PNG gave exactly one `set_scene` 913 ms later with 55 frames drawn meanwhile and a largest gap of 45 ms; held texels went 12.9 MB, 35.0 MB, back to 12.9 MB when the image was dropped; a file rewritten on disk re-decoded once, unchanged files got 304. No textured picture was drawn by the real GPU viewport.

### src/i18n/modules/{import,handoff,cad,material,graph,library}/ · translations
- refers-to: src/i18n/modules/*/<code>.json
- kind: decision
- logged: v0.6.0 · 2026-12-02
Six translators filled the six namespaces in 23 languages (de, fr, it, es; nl, sv, da, nb; fi, pl, cs, hu; ru, uk, tr, pt-BR; ja, ko, zh-CN, zh-TW; th, vi, id): 674 strings per language (import 88, handoff 60, cad 89, material 152, graph 189, library 96). Each kept its values in tables outside the repository and wrote the files with a script that asserted every key, the key order, identical `{placeholder}` sets and no en or em dash; registers follow the existing tables (de du, fr vous, it tu, es tu, pt-BR você). es-MX and fr-CA stay `{}`. `./formshot i18n check` passes, though it reports only the shell tables, so the module checks are the scripts' assertions. The interface lookup is one table across modules, so a key shared by two namespaces gets one translation: the graph help's Space key and the material page's object or world Space collided, and the graph help now asks for "Space bar" (lead commit ad44afb). The `labels` namespace (40 strings) and the two texture notes of the GPU viewport (now in `gpuview`) were translated afterwards into the same 23 languages by one more pass (tr-7), with terms taken from each language's material, graph and workspace tables; es-MX and fr-CA stay `{}`.

## The polish pass

### src/ui/material/store.ts, src/ui/graph/source.ts, src/ui/cad/parts.ts · engine reads instead of the project snapshot
- refers-to: src/ui/material/store.ts :: MaterialStore; src/ui/graph/source.ts :: GraphSource; src/ui/cad/parts.ts :: cadIndex
- kind: decision
- logged: v0.6.0 · 2026-12-02
This supersedes the snapshot reading described in the Materials and CAD entries above. The Material page and the graph editor read a material only through `material.get` (its `textures` give the document's texture references), and the page loads `material.types` when its store is built; the CAD module builds its index from `cad.parts`. None of them reads `GET /api/engine/snapshot` any more (checked in headless Chrome: zero snapshot reads while the page, the node editor and the re-tessellate dialog worked). The two stored-ZIP readers they used were deleted. Removed `frontend/src/ui/material/zip.ts`, quoted in full:

```ts
const EOCD = 0x06054b50;
const CENTRAL = 0x02014b50;
const LOCAL = 0x04034b50;

export interface StoredMember { name: string; bytes: Uint8Array }

export function readStoredZip(buf: ArrayBuffer, want: (name: string) => boolean): StoredMember[] {
  const view = new DataView(buf);
  const bytes = new Uint8Array(buf);
  const names = new TextDecoder();
  let end = -1;
  for (let i = buf.byteLength - 22; i >= Math.max(0, buf.byteLength - 22 - 65535); i--) {
    if (view.getUint32(i, true) === EOCD) { end = i; break; }
  }
  if (end < 0) throw new Error('The project snapshot is not a ZIP archive');
  const count = view.getUint16(end + 10, true);
  let at = view.getUint32(end + 16, true);
  const out: StoredMember[] = [];
  for (let i = 0; i < count; i++) {
    if (view.getUint32(at, true) !== CENTRAL) throw new Error('The project snapshot has a damaged directory');
    const method = view.getUint16(at + 10, true);
    const size = view.getUint32(at + 20, true);
    const nameLen = view.getUint16(at + 28, true);
    const extraLen = view.getUint16(at + 30, true);
    const commentLen = view.getUint16(at + 32, true);
    const local = view.getUint32(at + 42, true);
    const name = names.decode(bytes.subarray(at + 46, at + 46 + nameLen));
    at += 46 + nameLen + extraLen + commentLen;
    if (method !== 0 || !want(name)) continue;
    if (view.getUint32(local, true) !== LOCAL) continue;
    const start = local + 30 + view.getUint16(local + 26, true) + view.getUint16(local + 28, true);
    out.push({ name, bytes: bytes.subarray(start, start + size) });
  }
  return out;
}
```

Removed `frontend/src/ui/graph/zip.ts`, quoted in full:

```ts
const EOCD = 0x06054b50;
const CENTRAL = 0x02014b50;
const LOCAL = 0x04034b50;

export function zipMembers(bytes: Uint8Array, want: (name: string) => boolean): Map<string, Uint8Array> {
  const out = new Map<string, Uint8Array>();
  const dv = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  let end = -1;
  for (let i = bytes.byteLength - 22; i >= Math.max(0, bytes.byteLength - 22 - 65535); i--) {
    if (dv.getUint32(i, true) === EOCD) { end = i; break; }
  }
  if (end < 0) throw new Error('not a project file');
  const total = dv.getUint16(end + 10, true);
  let at = dv.getUint32(end + 16, true);
  const decoder = new TextDecoder();
  for (let i = 0; i < total; i++) {
    if (at + 46 > bytes.byteLength || dv.getUint32(at, true) !== CENTRAL) throw new Error('damaged project file');
    const method = dv.getUint16(at + 10, true);
    const size = dv.getUint32(at + 20, true);
    const nlen = dv.getUint16(at + 28, true);
    const elen = dv.getUint16(at + 30, true);
    const clen = dv.getUint16(at + 32, true);
    const local = dv.getUint32(at + 42, true);
    const name = decoder.decode(bytes.subarray(at + 46, at + 46 + nlen));
    at += 46 + nlen + elen + clen;
    if (method !== 0 || !want(name)) continue;
    if (dv.getUint32(local, true) !== LOCAL) continue;
    const start = local + 30 + dv.getUint16(local + 26, true) + dv.getUint16(local + 28, true);
    out.set(name, bytes.subarray(start, start + size));
  }
  return out;
}

export function memberJson(members: Map<string, Uint8Array>, name: string): unknown {
  const b = members.get(name);
  if (!b) return null;
  try { return JSON.parse(new TextDecoder().decode(b)) as unknown; } catch { return null; }
}
```

### src/shell/commands.ts, src/ui/graph/editor.ts, commit.ts · history refreshes and merged value drags
- refers-to: src/shell/commands.ts (client.onDispatch hook); src/ui/graph/editor.ts :: changed; src/ui/graph/commit.ts :: Committer
- kind: decision
- logged: v0.6.0 · 2026-12-02
Commands that answer `change: none` (undo or redo of an edit to an unused material, `material.create`, `set_graph` on an unused material, `history.end_group`) did not refresh the summary, so Undo and Redo went stale. One hook in the workspace commands now schedules a summary refresh after any mutating dispatch that answers change none, from every module, and the material store's and graph editor's own workarounds were removed. The graph editor's value drags now send `material.set_graph {merge: true}` at most once per frame and end with `history.barrier`, instead of a history group, so another view dispatching during a drag no longer joins the group (Add image still uses a group, being two different commands); a 13-call scrub was one undo step. Its quiet list gained `material.get` and `material.labels`, and `changed(live)` lost its label argument; the strings "Change a node value" and "Change a node setting" are no longer used but stay in the graph tables. Outside edits (agents, MCP) now arrive as change events from the service, so the window follows them (checked: an `/api/agent` create and an MCP rename appeared in the open material list).

## Lighting, camera, image and final render

### src/ui/pages/lighting.ts, src/ui/lighting/ · the Lighting page
- refers-to: src/ui/pages/lighting.ts; src/ui/lighting/lights.ts, light-editor.ts, ies.ts, links.ts, model.ts :: newLight, rows.ts, edits.ts, files.ts, popover.ts, glyphs.ts, lighting.css
- kind: decision
- logged: v0.7.0 · 2026-12-03
Lights (keyed 40 px rows, the eye is node visibility, an Add light popover with five shapes placed at three times the product radius aimed at its centre, delete), Selected light (name, type, sizes, cone and softness, angular diameter, power and unit, temperature or colour, spread angle and edge softness for area lights, the five visibility flags, all through `scene.set_light` with shape fields sent as `{kind, field}` so concurrent scrubs merge), IES profile (`light.load_ies` from a desktop path or a browser upload through `/api/textures`, name and lumens from `light.ies_info {}`, multiplier, rotation and intensity through `light.set_ies`, clear; point and spot only) and Light and shadow links (four lists shown as "Lights only", "Never lights", "Shadows only from", "No shadows from", with chips, "Add the selected parts" and a picker, through `light.set_links`). The edited light follows the scene selection when it holds a light. Gestures: live sends coalesced per frame, the commit drains then sends `history.barrier` (one undo step per scrub), and `hold/shown` keeps the user's value on screen until the engine agrees (1.5 s cap) so fields never bounce. Strings that already meant something else elsewhere got their own English ("Light power", "Add light", "Spread angle", "Pin luminance", "IES file", "Studio backdrop"). Glyphs are hand-authored 24 by 24 currentColor SVG. Run in headless Chrome against a release engine: five lights added and edited, each scrub one undo step, IES through a stubbed desktop dialog, links by selection and picker; under a 4x CPU throttle 0 new nodes and 0 layout shifts while switching lights and scrubbing.

### src/ui/pages/environment.ts, src/ui/lighting/env-store.ts, pins.ts, aim.ts, dome.ts, pictures.ts, studio.ts, sky.ts · the Environment page
- refers-to: src/ui/pages/environment.ts; src/ui/lighting/env-store.ts, pins.ts, aim.ts, dome.ts, pictures.ts, studio.ts, sky.ts
- kind: decision
- logged: v0.7.0 · 2026-12-03
The Background rows stay (the mode select gains "Studio backdrop" and transparent), then Sky, Studio presets, Pins, Finite dome, Backplate and Background image. Studio presets: `studio.list` with skeleton rows reserved from the remembered count (`localStorage['formshot.lighting.presetCount']`, default 7) and an empty state; Apply with options (selected parts only, centre, stand, front, keep cameras, keep lights) through `studio.apply`; "Apply a preset file..."; "Save as preset" (desktop save dialog then `studio.capture {name, path}`; browser `studio.capture {name}` and a JSON download); user presets marked "(yours)", invalid ones shown with their error and not applicable. Pins: list and editor through `environment.add_pin`, `set_pin` (latitude and longitude always sent as a pair), `remove_pin`; Aim takes one click on the viewport (capture-phase listener, the labels Place mode pattern, no viewport file edited), picks with `view.pick`, reflects the view ray about the normal and sets the pin there without changing the selection. Dome and pictures through `environment.set`, `environment.load_image` and `environment.set_image`. `env-store.ts` reads pins, dome and pictures from `scene.summary.environment` when present and otherwise falls back to `studio.capture` (dome sizes multiplied back by the bounds radius) and to what this window set in this session: the summary does not list them yet in this tree. Sky rows (model simple or hosek_wilkie, sun elevation, azimuth, size in degrees shown and radians sent, turbidity, ground albedo, sun strength) show when the source is sky, with an exposure hint for the physical sky. Pin dragging in the viewport was not built.

### src/ui/pages/camera.ts, src/ui/camera/ · the Camera page
- refers-to: src/ui/pages/camera.ts; src/ui/camera/model.ts :: CMD, LensKinds, FALLBACK_KINDS, coverageOf, fovFromFocal, focalFromFov; store.ts :: CameraStore; edits.ts :: CameraEdits; list.ts; lens.ts; focus.ts; pick.ts :: FocusPicker, ARM_COMMAND; rows.ts; glyphs.ts; camera.css
- kind: decision
- logged: v0.7.0 · 2026-12-03
Cameras (keyed list; click or the arrows run `camera.set_active`; Add, Duplicate, Rename inline with F2 or a double click, Delete disabled on the last with its reason), Lens (a "Camera projection" select from `camera.lens_kinds`, falling back to perspective and orthographic for older engines; a coverage line computed in the window from camera.md's formulas so a switch never shows the previous projection's angles; focal length or field of view with a swap remembered in `localStorage['formshot.camera.lensBy']`, sensor width, shift, view height, fisheye mapping, image circle and crop, each row shown only when the projection reads its field, in a block reserved for the longest projection) and Depth of field (toggle, f-number, focus distance with a follow-target switch, keep focus, Pick focus, squeeze, aperture shape, blades and rotation; rows disabled, not hidden, on projections without a lens, so the section never changes height). Every edit is `camera.set {index, values}` coalesced per frame with a barrier at the end of a gesture. Pick focus: no viewport hook existed, so while armed a window capture-phase `pointerdown` listener takes the next primary press inside `.fsh-ws-vp-frame`, stops it, and runs `camera.pick_focus` with the press as fractions of the frame; Escape or a press elsewhere disarms; the palette command `camera.armPickFocus` exists once the page has mounted. A proper `pickArmed`/`pick` pair in `InputHooks` would remove the dependence on the frame's class name. Run in headless Chrome: all six projections, a focal drag as one undo step, field of view 60 giving 31.177 mm, pick focus on the bottle, zero layout shifts under a 4x throttle after the first-paint fixes.

### src/ui/pages/image.ts, src/ui/image/ · the Image page
- refers-to: src/ui/pages/image.ts; src/ui/image/index.ts :: mountImage; model.ts :: SECTIONS, FIELDS, toEngine, toShown; store.ts :: ImageStore; edits.ts :: ImageEdits; section.ts :: collapsible; grade.ts :: mountGrade; display.ts :: mountDisplay; pick.ts :: pickConfig, recentConfigs, rememberConfig
- kind: decision
- logged: v0.7.0 · 2026-12-03
The old Look table is replaced by collapsible sections (state in `localStorage['formshot.image.collapsed']`, a reset button always present and disabled at the defaults) for exposure, white balance, tones, saturation and contrast, and the effects, plus the display transform: the five built-ins from `image.display_transforms` and "OpenColorIO config" (disabled without a backend), with a config path field (recent paths as a datalist, Choose... on the desktop only, since the browser cannot give a path and the service has no `.ocio` upload), a reserved status line (the engine's error verbatim, a no-ACEScg warning, or the config's counts), display and view selects and a looks checklist. Reading a config applies its default display and view; changing the display keeps the view when the new display has it. Rows fill from the field's default to its value, so untouched rows show no fill and bipolar rows fill from the centre. The style is read from `image.display_transforms` (the summary carries only exposure and the tone map) and marked stale by outside dispatches, history events and the summary's revision. Every `image.set` and `history.barrier` goes through ONE first-in first-out chain: with a slow engine separate per-field streams interleaved and the end of one drag merged into the next drag's undo step. "Highlight tones" and "Shadow tones" leave "Shadows" free for cast shadows. The streamed viewport now fetches a frame when `render.status`'s `revision` moves too (src/engine/render.ts, lead, c7d59d7), so a display-only change shows on a settled render. Run: 18 fields dragged, each exactly one history step; transforms and OpenColorIO configs (cg-config v2.0.0, SPI nuke-default with the warning, v4.0.0) reached the engine; twenty display edits kept job 1 and its samples.

### src/ui/render/ · the Final Render window and the render queue
- refers-to: src/ui/render/index.ts; window.ts :: RenderWindow; store.ts; fields.ts; size.ts; output.ts; passes.ts; denoise.ts; oidn.ts; jobs.ts; queue.ts; render.css; src/ui/viewport.ts (size chip), src/ui/statusbar.ts (size)
- kind: decision
- logged: v0.8.0 · 2026-12-03
A non-modal window in `#overlay-root` at `var(--z-popover)`, moved by its header (place kept in sessionStorage `formshot.render.window`), with two tabs sharing one grid cell: Output Settings and Render Queue. Size, samples, passes, AO distance and denoising are document settings (`render.set_settings`, denoising as `{denoising: {denoiser, quality_final, strength}}`); format, its options, the name template, folder, overwrite, transparent and camera are per-machine settings (`localStorage['formshot.render.output']`) sent with each job; the folder defaults to `<project folder>/renders` and an unsaved project leaves the buttons disabled with a sentence. Size presets, an aspect lock, swap, and the camera choice (active, every camera, one by name); the four pass classes as mixed-state group boxes over all 23 passes built at mount; denoise with the FormShot denoiser or Open Image Denoise, whose block reads `GET /api/denoise/oidn`, downloads through `POST /api/denoise/oidn/fetch` and follows `denoise.oidn` events in a reserved progress row. Render Now is `render.queue_add`, then `render.queue_move` ahead of other waiting jobs, then unpause; it never interrupts a running job. The queue polls `render.queue_list` (400 ms visible and busy, up to 5 s hidden and idle) and skips unchanged revisions; rows are keyed, 68 px, with a progress variable, and thumbnails come from `GET /api/output/thumbnail` with `render.output_thumbnail` as a fallback. Commands `render.window` ("Final Render...", Render menu and top bar), `render.queue`, `render.outputSize` (the viewport's size chip and the status bar's size run it) and a status segment while jobs are active. Run against the real engine for settings and OIDN and a stand-in for the queue commands (they were not yet in that engine): every action, a real OIDN 2.5.1 download, zero layout shifts while a job progressed under a 4x throttle. `render.output_formats` is not read (formats fixed to match jobs.md); the window is not resizable; seven unused placeholders remain in the language tables.

### src/engine/gpu/selfcheck.ts, engine.ts, probe.ts, src/engine/client.ts, src/ui/device-menu.ts · the WebGPU self-check and the device choice
- refers-to: src/engine/gpu/selfcheck.ts :: needsCheck, runCheck, checkFailure, checkNote; src/engine/gpu/engine.ts :: selfCheck, fallBack; src/engine/gpu/probe.ts; src/engine/client.ts (ui.dispatched); src/ui/device-menu.ts
- kind: decision
- logged: v0.7.0 · 2026-12-03
After the first finished pass, and after each scene reload whose check class was not yet checked, the window's WebGPU engine traces a 32 by 18 view at 64 samples on its own device and on the CPU in WebAssembly (stepped 4 samples per task) and compares them (fsh-wasm check.rs); a mismatch falls back to streamed frames with the reason. Verdicts are stored in `localStorage['formshot.gpuview.selfcheck']` keyed by app version and adapter (passes per class, a failure per machine); `probe.ts` refuses WebGPU for that version and adapter afterwards unless the choice is window, and the device menu says "WebGPU in the window is off on this computer: {reason}". Address parameter `gpuview-check=mismatch|always|reset` for development. The device menu now switches what draws: `client.ts` emits `ui.dispatched {name}` after every dispatch, and the WebGPU engine falls back to streamed frames on `render.set_device` (not remembered as a failure), so choosing a device no longer leaves the window drawing with WebGPU. Exercised in headless Chrome with a stand-in GPU half (no GPU kernel runs there); typechecked, not run with a live WebGPU engine. Four workspace strings added.

### src/i18n/modules/{lighting,camera,image,render}/ · translations
- refers-to: src/i18n/modules/lighting/, camera/, image/, render/
- kind: decision
- logged: v0.8.0 · 2026-12-03
Each page created its namespace with strings.json (at the base commit: lighting 157, camera 56, image 50, render 134 strings) and the 25 language files as English placeholders (`es-MX` and `fr-CA` as `{}`), generated by short scripts outside the repository; strings already defined elsewhere with the same meaning were reused, and words whose meaning differed got their own English. The translator pass (tr1 to tr6) then filled the language tables before the base commit.

## Shots, variants and the configurator

### src/ui/pages/shots.ts, src/ui/shots/ · the Shots page
- refers-to: src/ui/inspector.ts :: PAGES (`snapshots`); src/ui/pages/shots.ts :: mountShotsPage; src/ui/shots/store.ts :: ShotsStore; shots.ts; variants.ts; models.ts; render.ts :: renderShots, renderProblem, openRenderSettings; commands.ts :: registerShotCommands, connectShots; sortable.ts; rename.ts; popover.ts
- kind: decision
- logged: v0.9.0 · 2026-12-03

The inspector page `snapshots` (id kept so a stored page choice still opens it) is now titled Shots and holds three sections over one `ShotsStore`: Shots, Material variants and Model sets. The store reads `shot.list`, `variant.list` and `model_set.list` (through `ws.client.dispatch`, so reads raise no toast) whenever the summary revision moves and the page is visible, and marks itself stale otherwise (a MutationObserver on the host's `hidden` attribute reads again when the page is shown); every edit goes through `ws.run` followed by `history.barrier`, so one gesture is one undo step (`shot.apply`, `variant.select` and `model_set.select` are one command each). Lists are patched in place with `patchList` keyed by id and a row's nodes are touched only with `setText`, `setAttr` and `setClass`; names, include flags, active marks and orders are held optimistically for up to 2 s or until the engine agrees, and the three counts are kept in `localStorage['formshot.shots.counts']` so each section reserves its loaded height before the first read (the current mark is hidden with `visibility`, never removed). A shot row has a grip, an inline name (a span and an input swapped with `hidden`, no node created), the engine's own `summary` text (English, `data-no-i18n`) and apply and options buttons; click selects (Ctrl or Cmd toggles, Shift ranges), double-click or Enter applies, F2 renames, Alt+Up and Alt+Down move, Delete removes; the options popover recaptures from the current view (`shot.update`), duplicates, moves, and sets the seven include flags with `shot.set {include: {flag: on}}`. Variant sets are bordered blocks of chips with a two-colour swatch, the active chip marked and a dashed chip for a variant chosen but no longer applied; a hover or focus hint runs `variant.diff`, cached per summary revision; "Add set from selection" covers the selected parts and groups. Model sets are rows with a chosen mark and "Shows n nodes", and "Add from what is shown" runs `model_set.add` without nodes. New ids come from the reply's string `id`, with a before and after listing as the fallback for an older engine. Rendering: the Final Render window cannot be asked to queue another window's job (`RenderWindow` and `submit` are private), so `renderShots` reads Final Render's last per-machine settings from `output.job(folder)` (`localStorage['formshot.render.output']`), takes size, samples and passes from each shot's captured render settings (`shot.render`), puts `{shot}` into the name template (before `_{pass}` or at the end, since Final Render's own `nameProblem` refuses `{shot}`), says why and opens Final Render's settings when there is no folder or the template is invalid, then opens the Render Queue tab. Palette commands `shots.new` and `shots.renderAll`. Namespace `shots`. Run against the release engine 0483753 in headless Chrome: add, rename, apply by double-click and by button, reorder by grip, duplicate and remove; variant capture, switching and the hover diff text; two model sets that showed and hid a part; Render All Shots wrote two PNGs from two different views; under a 4x CPU throttle every gesture gave zero layout shifts and no element added or removed (only text-node swaps), and after a reload the three reserved heights equalled the loaded ones. Not run: the desktop shell, a real GPU, long translations, dozens of shots. A seam hook that lets the window queue shots itself would replace the stored-settings read.

### src/ui/pages/configurator.ts, src/ui/configurator/ · the Configurator page
- refers-to: src/ui/pages/configurator.ts :: mountConfiguratorPage; src/ui/configurator/model.ts :: ruleSentence, blockingRules, movedOptions; store.ts :: ConfigStore, CONFIG_CMD; options.ts; rules.ts :: problemList; src/ui/inspector.ts :: PAGES (`configurator`)
- kind: decision
- logged: v0.9.0 · 2026-12-03

A second inspector page (order 75, icon `sliders`, merged after Shots) that edits the document's configurator. `ConfigStore` reloads `config.get`, `config.check` and `config.list {limit 1}` together whenever the summary revision moves (undo, an agent, the Shots page, this page) and only while the page is visible, queues one more reload if a change lands mid-load, and keeps the shape (option count, chips per option, rules) in `localStorage['formshot.configurator.shape']` for skeleton rows. Options are sections of role-radio chips with arrow-key movement; a choice that `config.check` reports as `never_chosen` is disabled with the reason as its title, while a choice the current configuration merely does not allow stays selectable and is drawn dashed with a title that names the blocking rules, because `config.select` moves the other options; after a select (then `history.barrier`) the status line says which options moved ("Green moved Parts to Plain to keep the rules.", two lines reserved) from a `config.get` before and after, and the moved badges drop once an option no longer holds that choice (after undo, say). Rules are sentences ("When Colour is Green, Parts must be Plain or Stand" or "cannot be") with an add form (`config.add_rule`) and remove; Edit options mode adds rename (`config.set_option`), move (`config.move_option`), remove, Add choice (`config.add_choice`, then the sheet opens on the new choice) and Add option (focus goes to its name). Problems are listed under the option they name and the chips they name are outlined; general problems sit above Options. Ids come from the reply's `id`, else from a before and after listing. Engine messages from `config.check` are shown as given, in English, with ids. Namespace `configurator`. Run in headless Chrome against the 0483753 engine with two options and one rule: count 8, Green moved Parts to Plain and the badge and status line said so, Ctrl+Z restored Red and Handle in one step; rename, move, add and the sheet round trips read back with `config.get`; a removed node showed under its option; under a 4x throttle an agent select, a page select, undo, an agent rename and an agent undo added or removed no option, chip or rule node (the only shift, 0.0003, was a rule sentence re-wrapping after a rename). Not run: the desktop shell.

### src/ui/configurator/sheet.ts, footer.ts · the choice sheet and Render all configurations
- refers-to: src/ui/configurator/sheet.ts :: ChoiceSheet; footer.ts; src/ui/render/output.ts :: output; src/ui/pages/configurator.ts
- kind: decision
- logged: v0.9.0 · 2026-12-03

`ChoiceSheet` is a non-modal glass sheet left of the inspector at the popover layer, so the scene tree and viewport selection stay usable while it is open. It edits one choice: name, Move earlier or later (`config.move_choice`, immediate), "Default choice of this option" (`config.set_option`, immediate, one undo step), the choice's `config.check` problems, and an ordered list of actions (variant set and variant from `variant.list`, model set from `model_set.list`, shot from `shot.list` with Show in Shots, show or hide nodes and material on parts, the nodes taken from the current selection with Use the selection, the material from the summary's materials or the default material) that can be reordered with Run earlier and removed; Save sends one `config.set_choice` with the name and the actions, so it is one undo step, Cancel discards, and a stale id shows as "Missing: <id>". Show in Shots runs `inspector.page {id: 'snapshots'}` and emits the window event `ui.shots.reveal {kind, id}`; nothing in this tree listens to that event yet, so the Shots page does not scroll to the item. The footer shows the count ("8 valid configurations", "At least n" when the search was capped, from `config.list {limit 1}`), a file name template (default `{project}_{config}_{pass}`, in `localStorage['formshot.configurator.renderName']`, which must contain `{config}`), and Render all configurations, which sends `config.render_all` with `output.job(folder)` read from Final Render's exported store (format and options, transparent, overwrite, camera) and the folder Final Render uses, its own or `<project folder>/renders`; size, samples and passes are document settings the queue reads anyway. A toast offers the Render Queue; Final Render... opens the window. Run: eight jobs wrote eight PNGs named `Empty studio_Colour <c> - Parts <p>_beauty.png`, checked against a montage; replacing a hide action by the selection, a variant, model set and shot action, and a default choice each read back and undid as one step. Not run: the desktop shell.

### src/ui/templates/ · the material template dialogs
- refers-to: src/ui/templates/model.ts; dialog.ts :: TemplateDialog; editor.ts :: RuleEditor; index.ts :: registerTemplates (`templates.open`, `templates.sheet`); src/ui/import/sheet.ts :: open; src/ui/import/engine.ts :: args
- kind: decision
- logged: v0.9.0 · 2026-12-03

`TemplateDialog` (a wide shell dialog) lists FormShot templates and Your templates from `template.list` (skeleton rows from `localStorage['formshot.templates.count']`), shows a template's rules in order (`template.get`), a scope of Selected parts (n) or Whole scene (`formshot.templates.scope`), the counts and a per-part preview (`template.preview`: part, source material, target, "already"), and Apply (`template.apply` through the workspace `run`, so the summary refreshes, one undo step). FormShot's templates offer Edit a copy, yours Edit rules and a confirmed Remove, and Capture from this scene (`template.capture {name}`) opens the editor as an unsaved draft. `RuleEditor` edits name, description and rules (look at material name, part name or part data plus key, a pattern, and a library preset grouped by category or "Keep this material: <name>" for stored materials), with add, move up and remove; local checks run first, then `template.save` (with `id` when replacing a user template) and engine errors appear inline. The module needs no workspace handle: read-only and file commands go through `api.dispatch`, document changes through the shell `run`, and `registerTemplates()` runs at load of the Configurator page module. Commands: `templates.open` "Material Templates..." (palette and Scene menu) and `templates.sheet`, a hook the import sheet runs in `open()` that inserts a "Material template" select (valid templates, yours marked "(yours)", last pick in `formshot.templates.import`) before the CAD row; `import/engine.ts` `args()` reads that select and adds `template`. One line each in files this work does not own. The Material page has no registry hook, so the dialog opens only from the palette and the Scene menu. Namespace `configurator` (shared with the page). Run: an OBJ with four named materials previewed 4 of 4, Apply dressed all four and Ctrl+Z restored them; the selection scope previewed only the lens; capture, rule edits, save, preview and remove worked; an import with "CAD and engineering materials" came in dressed and one undo removed it. Not done: the engine's synchronous STEP and IGES import does not apply `template` (a service-side gap noted by the templates work); the dialog is not on the Material page.

### src/ui/inspector.ts, src/ui/import/sheet.ts · lines in shared files
- refers-to: src/ui/inspector.ts :: PAGES, imports; src/ui/import/sheet.ts :: open; src/ui/import/engine.ts :: args
- kind: decision
- logged: v0.9.0 · 2026-12-03

Three shared files got one small region each for this work. In `inspector.ts` the `snapshots` entry now mounts the Shots page (title "Shots", command "Shots Page", order 70) and a `configurator` entry follows it (order 75); the two import lines are adjacent, and the lead merged the two branches' regions in that order. In `import/sheet.ts` `open()` runs `templates.sheet` with the options element, the same hook pattern as `cad.sheet`. In `import/engine.ts` `args()` adds `template` from the sheet's `select[data-o="template"]`. Not touched: the Material page and `ui/render/`.

## Measurements in the window

### src/ui/measure/index.ts, src/ui/viewport-input.ts · the measure tool
- refers-to: src/ui/measure/index.ts :: MeasureTool; model.ts :: LIST, PICK, ADD_DISTANCE, ADD_SIZE, ADD_ANGLE, SET, REMOVE, CLEAR; icons.ts; src/ui/viewport-input.ts :: ViewportTool, ViewportSession, withTool, attachInput; src/ui/view-camera.ts :: ViewCamera.ws
- kind: decision
- logged: v0.9.0 · 2026-12-03

A small Measure island at the bottom left of the viewport (a toolbar of three pressed-state buttons: Measure Distance, Measure Angle, Measure Size Box) and the controller behind it. The tool is mounted from `viewport-input.ts` because `viewport.ts` is not this work's file: `attachInput` now starts with `const hooks = withTool(target, camera, view, given)`, and `withTool` mounts the measure module once and wraps `click` and `hover`; the module reaches the Workspace through the camera it receives, which needed one visibility change in `view-camera.ts` (`private readonly ws` to `readonly ws`). Clicks run `measure.pick` (the engine's pick plus the point in the part's own space, the part, and whether it snapped; Shift snaps to a vertex of the picked part) and then `measure.add_distance` (two points), `measure.add_angle` (corner, then the two arms) or `measure.add_size` (a clicked part, or the selected parts when the tool is chosen again); the pending point and a rubber band are drawn, a hint line says what to click ("Esc stops measuring." and the Shift snap sentence included), M toggles the tool and Escape stops it. Measurements are change level none in the engine, so nothing restarts a render; the window refreshes `measure.list` on its own dispatch notices (not list, pick, view, camera, render, selection, summary or mesh reads) and on summary refreshes, with one request in flight and one queued, which is why a part moved with the gizmo updates the value during the drag and undo restores it. Two choices (list open, own axes) are kept per machine in `localStorage['formshot.measure']`. Commands `measure.tool` ("Measure", key M, View group) and `measure.panel` ("Measurements List"). Namespace `measure`. Run in headless Chrome against an engine built for the measure work: two-click distance with a Shift snap, three-click angle, pending point and hint, Escape twice, the size box of a selection, M, a gizmo drag updating values (144.5 cm mid-drag, 156.6 cm after) and undo; a 60-step orbit drag at 4x CPU throttle gave zero layout shifts and no node added or removed in the island, panel or hint. Not done: edge snapping, adding several parts to one size box by clicking (select them first), and a switch for drawing measurements in `render.queue_add` renders (the engine draws them only through `measure.render`). The GPU viewport was not available in the headless run.

### src/ui/overlay.ts, src/ui/measure/draw.ts, panel.ts · overlay layers and the measurements list
- refers-to: src/ui/overlay.ts :: addOverlayLayer, invalidateOverlays, paintLayers; src/ui/measure/draw.ts :: paintMeasurements; src/ui/measure/panel.ts :: MeasurePanel
- kind: decision
- logged: v0.9.0 · 2026-12-03

`overlay.ts` gained a small layer API at its end (`addOverlayLayer(layer)` returns a remover, `invalidateOverlays()`, `paintLayers`) and one call in `paint()`, so a module can paint on the viewport's overlay canvas without owning it. `paintMeasurements` draws the engine's evaluated points, axes and value text for each visible measurement, projecting with `cameraMatrices(camera.raster(), w/h, null)` from the live `ViewCamera`, the same matrices the raster view and the gizmo use, so the lines follow an orbit at once while the streamed picture lags under load; labels that overlap are moved apart from each other only (not from other lines), and a hidden measurement stays hidden while its row is hovered. The list is a floating panel of its own above the island (the Scene page has no registry hook) with a row per measurement: show and hide, an inline name field (double-click), the value, remove, a Decimals field (the document precision, sent as `measure.set` without an id), Own axes, and Remove All (`measure.clear`); a measurement whose part was deleted reads "Part removed" with "Missing nodes: {ids}" in its tooltip and comes back on undo; the empty state is a sentence in the list. Rows are keyed and updated in place. Namespace `measure`. Run: the existing measurements drew in register with the picture, rename, hide, Remove All and decimals worked, and the removed-part row appeared and recovered; the zero-shift orbit run is the one in the entry above. Not run: WebGPU in the window, other camera types (fisheye, equirectangular and cylindrical cameras are not drawn by the engine's render drawing either).

## The timeline and Render Animation

### src/ui/timeline/ · the timeline bar: status, playback and scrubbing
- refers-to: src/ui/timeline/index.ts :: mountTimeline; panel.ts :: Timeline; model.ts :: TIME_EVENT, parseStatus, parseRigs; store.ts :: TimelineStore; rigs-source.ts :: readRigs; player.ts :: Player; view.ts :: TrackView; edits.ts :: TimelineEdits; src/ui/workspace.ts :: mountTimeline call
- kind: decision
- logged: v0.9.0 · 2026-12-03

`mountTimeline(ws)` registers a `timeline` panel in the viewport slot, placed under the viewport, and the commands `timeline.toggle` ("Timeline", also in the View menu), `timeline.play` ("Play Animation") and `timeline.addTurntable` ("Add Turntable"); `workspace.ts` gained the import and the call right after `mountViewport(ws)`. The bar reserves its height before first paint through `--fsh-tl-reserved` on the slot (34 px folded, 224 px open, stored in `localStorage['formshot.timeline.open']`, default folded so a document with no animation shows a 34 px bar with Animate); the viewport panel's bottom follows that variable, so the stage moves only when the user folds or opens the bar (measured: exactly 190 px). Animate and the transport share one grid cell swapped by `visibility`, the readout and the Rate, Begins and Ends number fields have fixed widths (`anim.set` live, then `history.barrier`), a container query narrows the header at 980 and 760 px, and the empty state and lanes live inside the fixed-height body. `TimelineStore` reads `anim.status` 40 ms after any window dispatch that changes something (navigation, selection and render commands are skipped), after `scene.changed`, `document.changed` or `history.changed` events (agent, MCP, undo), resync and engine ready, and emits only when the reply differs; because `anim.status` gives only a rig count, `readRigs` fetches `GET /api/engine/snapshot` as a stream, walks the zip's local headers until `scene.json` has arrived and cancels the download (falling back to the central directory, `file.snapshot` and `DecompressionStream('deflate-raw')`), and it runs only when the count changes or the command could have touched rigs. `Player` plays, pauses, steps, loops (`formshot.timeline.loop`) and scrubs: one `anim.seek` is in flight at a time, the next goes out when the previous answer has come back and the picture has arrived or the wait has passed (one frame interval when the streamed loop is not drawing, else the last measured seek-to-picture time times 1.25, at least a frame and at most 4 s), and playback follows the wall clock and always asks for the frame due now, so frames are dropped, never queued; seeks go through `api.dispatch` directly so playback does not refresh the scene summary 30 times a second, then kick the streamed loop and emit `ui.anim.time` on the shell bus. `TrackView` is one scroller with a sticky canvas ruler (redrawn only on resize or range change) and the rows under it, times mapped as `pad + f * (width - 2 pad)` through `--f` so resizing writes nothing, and the playhead is one element moved with a `transform` from `--fsh-tl-now` (its `left` produced layout-shift entries). Space plays only when the timeline is focused and not in a number field; Left and Right step. Namespace `animation`. Run in headless Chrome against the 7401c29 engine: range typed in Ends, a ruler scrub 0 to 30 to 0 with the streamed viewport showing the part at rest and moved, 8 seeks in 6 s each for the frame due, fold and reopen, and under a 4x throttle a 10 s play added no timeline nodes and made zero layout shifts (only the readout's text nodes were replaced); an orbit drag of 20 moves caused one `anim.status` read. Not run: the in-window WebGPU path at a time (see the engine entry), touch, zooming the timeline. On this loaded machine a streamed first picture took 0.5 to 4 s, so streamed playback showed a few pictures per second.

### src/ui/timeline/lanes.ts, curves.ts, keying.ts, rigs.ts · keys, curves and rigs
- refers-to: src/ui/timeline/lanes.ts :: Lanes; curves.ts; keying.ts; rigs.ts; popover.ts; glyphs.ts; edits.ts :: TimelineEdits (live, commit, once, group)
- kind: decision
- logged: v0.9.0 · 2026-12-03

`Lanes` patches one lane per track by id with keys inside it keyed by key id, and a lane rewrites itself only when its signature (target, validity, keys, names, range) changes; key shapes follow the interpolation (step square, linear diamond, smooth circle, ease rounded diamond) with `is-now` and `is-sel`. Click, Shift or Ctrl click and drag (snapping to frames, Alt for free time) send quiet live `anim.move_key` calls and one commit plus `history.barrier` per drag, so a drag is one undo step, and the dragged key holds its place until the engine agrees (1.5 s cap); a context menu (right click, Enter or the ContextMenu key) sets interpolation on all selected keys through `anim.set_key`, goes to a key or deletes (`anim.remove_key`), and Delete, Backspace, Escape and a double-click work from the keyboard and pointer; a track is removed with `anim.remove_track`. The curve toggle per lane (`formshot.timeline.curves`) makes a taller lane with a canvas drawn from `anim.sample` (one sample per frame, at most 240), refetched only when that track's signature or the range changes; rotations use `euler_deg` unwrapped per component. The Keys menu has Key transform (translation, rotation and scale of every selected node, one undo group), Key camera (position, target and focal length of the active camera, one group) and a picker (material parameter, light, shown or hidden, camera setting, part placement, with enums read from `anim.key`'s catalogue schema, an optional typed value and an interpolation); the time is the shown time. Key transform and Key camera key the value shown at that time except for parts and cameras this window moved (`scene.set_transform`, `camera.set` seen on the client) since their last key, which get the stored value explicitly because with a time set the engine shows the keyed value and would key the old one; moves made by an agent are not tracked. The Rigs menu builds a turntable (`anim.turntable`: frames, turns, direction, whole product or a selected node; fps stays the timeline's), a camera orbit (`anim.orbit`) and a camera path (`anim.camera_path`: the first "Add camera position here" keeps a pending point, the second creates the path, later ones insert by time and widen the range with `anim.set_rig`); rig rows are a bar from start to end with an editor popover (name, start, end, turns, direction, start angle, node, closed, roll, ease in and out through `anim.set_rig`, one undo step per change, `anim.remove_rig`). Point times of a path are remembered in the window per rig and assumed evenly spaced for a path made elsewhere, since the rig moves at constant speed. Popovers sit in `#overlay-root` at the menu layer and open above their anchor. Run: a Key transform with three tracks, a picker key (samples 0, 0.5 and 1 s matched), a drag of a key from frame 30 to 45 that Ctrl+Z undid in one step and Ctrl+Y redid, a 36-frame turntable whose frames turned the product 90 degrees at frame 9, an orbit, a path from two positions, the rig editor (name and turns read back from the snapshot), Key camera at frame 60 after a viewport orbit keying the navigated position; an outside agent's `anim.key` and `history.undo` added and removed one key node and kept the lanes. Not done: dragging several keys together, dragging rig bar ends, editing a key's value in the window (agents can through `anim.set_key`). With a keyed camera and a time set, viewport navigation changes the stored camera while the picture keeps showing the keyed one, and the selection outline, gizmo and raster modes draw the stored pose (an engine-side follow-up).

### src/engine/gpu/engine.ts · the in-window engine follows the timeline
- refers-to: src/engine/gpu/engine.ts :: GpuEngine.setTime, applyTime, shownTime, timeFeed; src/ui/timeline/model.ts :: TIME_EVENT
- kind: decision
- logged: v0.9.0 · 2026-12-03

One region after `applyCamera`: `applyCamera` now ends with `applyTime()`, a static `shownTime` and a static subscription to `ui.anim.time` call `setTime` on every live `GpuEngine`, and `setTime` seeks the WebAssembly session (`anim.seek`), hands `session.scene()` to `viewport.set_scene` and marks interaction so the picture restarts at preview quality; `applyTime` repeats the seek after every mirror reload and camera hand-off, because a project reload resets the session's time. A session that lacks `anim.seek` logs a warning and keeps drawing the stored document. This was typechecked, not run: the window's WebAssembly package (`src/engine/pkg`) was not built in the work tree, so the in-window engine never started in the headless runs, and playback speed there is unverified.

### src/ui/movie/ · Render Animation and its ffmpeg block
- refers-to: src/ui/movie/index.ts :: mountMovie; dialog.ts :: AnimationDialog; settings.ts :: movie, planOf, frameOptions, movieFrames, SEQ_FORMATS, MOVIE_FORMATS; anim.ts :: timeline; ffmpeg.ts :: ffmpeg, FFMPEG_ROUTE, FFMPEG_FETCH_ROUTE; ffmpeg-view.ts; src/ui/render/window.ts :: RenderWindow constructor
- kind: decision
- logged: v0.9.0 · 2026-12-03

`mountMovie(win)` is loaded by one line at the end of the `RenderWindow` constructor (`void import('../movie/index').then((m) => m.mountMovie(this))`), so the movie code is its own chunk and its sections come after the ones `index.ts` mounts. It registers `render.animation` ("Render Animation...", palette and the Render menu) and `render.motionBlur`, builds `AnimationDialog` once on first use and shows or hides it, never rebuilds it (a modal dialog on the shell's `.fsh-scrim`, chosen over a mode of Final Render), and queues through `anim.render`, then shows the Final Render queue. The dialog has Frames (every frame or a range, first, last, step, a count line with the animation's length and rate, a warning when nothing moves), Output size and samples (document settings, the same values Final Render edits, so a still and an animation never disagree), a camera, the Final Render passes and denoise sections mounted a second time (`mountPasses`, `mountDenoise`), Image sequence (PNG, JPEG, TIFF, OpenEXR, PSD, transparent background), Movie (on, MP4, WebM, MOV (ProRes) or GIF, the animation's rate or a typed one, quality 1 to 100, keep frames, the encoder line and warnings) and File names and folder (frame name that must hold `{frame}`, a preview, movie name, folder, Open Folder); the footer holds the plan ("12 frames at 240 × 160, then an MP4") and the folder and the movie's path or the reason the button is off. Format options and "replace existing files" come from Final Render's image file settings; the dialog's own choices are kept per machine in `localStorage['formshot.movie.settings']`. A movie needs PNG or JPEG frames (with TIFF, EXR or PSD the switch is off and a note says why), the folder defaults to Final Render's or `<project folder>/renders` (an unsaved project needs one typed, and there is no Choose... button), the movie goes into the frames' folder named `<project>_<camera>` unless a name is given and the dialog always sends `video.name` so the path it shows is the path the engine writes. The `timeline` reader in `anim.ts` holds `anim.status` (fps, frame count, start, end, rigs, tracks) only while a user holds it, refreshed on document change events and the local `ui.dispatched` event (undo from the window reaches pages that way, not as a service event). The ffmpeg block reads `GET /api/video/ffmpeg` (the engine's `video.ffmpeg` view, the published record, the install and the download job), follows `video.ffmpeg` events and polls every 1.5 s only while a download runs, and never starts a download itself: `POST /api/video/ffmpeg/fetch` runs only from the Download ffmpeg button, which shows the size from the published record, a reserved progress row with the stages record, download, unpack, verify and done (the OIDN block's strings), the state dot and sentence, the path and where it was found (`FORMSHOT_FFMPEG`, the family's shared install or the PATH), the encoders ffmpeg lists and a licence sentence (the GPL build the user installed, or the family's LGPL build with its source URL). With the movie on and no ffmpeg, Render Animation is off and the footer says to download it or turn the movie off; the MPEG-4 Part 2 fallback is announced before rendering from `formats.mp4.encoder`. The queued label is `<project>, <camera> HH:MM`. Namespace `movie`. Run against the 7401c29 engine in headless Chrome: a 12-frame turntable rendered from the palette gave 12 frame jobs and one movie job and an MP4 ffprobe read as `h264,High,320,180,yuv420p,30/1,12`; with a stand-in family ffmpeg that hides libx264 the dialog warned and the movie was `mpeg4,Simple Profile,240,160,yuv420p,30/1,12`; with no ffmpeg the offer, the licence note and the disabled button showed and the service's fetch state stayed idle until the button was pressed; the download ran against a local fake release (progress 5 percent, 10 percent and on, then found as the family install), nothing real was downloaded; twelve setting changes moved no section and made no layout shift. Not run: the real family build and a real download, a hardware H.264 encoder, ProRes 4444 with alpha, GIF and WebM from the window, the desktop folder picker, right-to-left or translated tables.

### src/ui/movie/rows.ts, src/ui/render/queue.ts · sequence and movie rows in the render queue
- refers-to: src/ui/movie/rows.ts :: sequenceRows, rememberSequence, createSequence, updateSequence, decorateJob; src/ui/render/queue.ts :: paint (paintRow); src/ui/render/jobs.ts :: Job
- kind: decision
- logged: v0.9.0 · 2026-12-03

`anim.render` queues one job per frame and one more for the movie, and the queue would otherwise list them as dozens of unrelated rows. `sequenceRows(jobs)` turns the polled job list into rows keyed `seq:<first id>`: the frame jobs of one sequence become one row followed by its frames when opened and by the movie job's row. Sequences queued from this window are grouped by the ids `anim.render` answered (`rememberSequence`); sequences from the CLI or an agent are grouped by label (`<label> frame NNNN` in a run with the same folder and rising numbers, with `<label> movie` right after). The sequence row shows the latest frame's thumbnail, the count, one progress bar over all frames, frames rendered, failed and cancelled, time spent and left, and open, cancel the rest, remove all and open folder; frames inside an opened sequence are marked by `decorateJob`; the movie row shows waiting, encoding with the encoder and percent, "MP4: name.mp4, encoded with libx264" or the ffmpeg error, a film placeholder and "Show the movie in its folder" on the folder button. `Job` in `jobs.ts` has no `backend` field, so the encoder is read from the job's note. In `queue.ts` one import line and one region of `paint` changed: `patchList` takes `sequenceRows(...)` with a `paintRow` that draws a sequence row or runs the stock `update` and then `decorateJob`; new rows are now filled when they are created (before, a new row stayed blank until the next poll changed the revision), and movie rows get the stock update with `files: []` so the thumbnail route is never asked for an mp4 or an encoded frame. Rows keep their 68 px height. Namespace `movie`. Run against the 7401c29 engine: one row per run ("frames 1 to 12", 12 of 12 frames rendered), the movie row, an opened sequence with twelve indented frames, and two cancelled runs reading "0 of 12 frames rendered, 12 cancelled" and "Not encoded: a frame was cancelled or the movie was."; under a 4x CPU throttle while the queue rendered and was cancelled, no childList mutation happened in the job list, every row stayed 68 px, no name or state was empty over 38586 samples at 50 ms, and no layout shift was recorded. Not done: the labels ` frame NNNN` and ` movie` come from the engine in English and are not translated; Final Render's `index.ts` still toasts "Render finished" for every job, so a sequence raises one toast per frame (not changed here); a `kind: "movie"` and `backend` field in `Job` would replace the note parsing.

### src/ui/render/motion.ts · the Motion blur section of Final Render
- refers-to: src/ui/render/motion.ts :: motion, mountMotion, MotionBlur, ShutterPosition, MOTION_DEFAULTS; src/ui/movie/index.ts :: render.motionBlur
- kind: decision
- logged: v0.9.0 · 2026-12-03

A section in the Final Render window with an on switch, "Shutter open" as a fraction of a frame (0 to 1), "Shutter angle" in degrees (0 to 360, the same value times 360), "Shutter position" (Centred on the frame, Opens at the frame, Closes at the frame; values `centred`, `opening`, `closing`) and a line with the open time in ms at the animation's rate ("At 30 fps the shutter stays open 8.3 ms of each frame (0.25 of a frame, a 90 degree shutter)."); it says that only moving parts and cameras blur because `transport.features` answers `used: null` for motion blur on this engine, so the section cannot say whether the document moves within a shutter. Each gesture sends the whole block, `render.set_settings {values: {motion_blur: {enabled, shutter, position}}}`, then emits `document.changed`; the engine merges consecutive `render.set_settings` into one undo step, so Ctrl+Z in the window reverts a drag. Values are read from `scene.summary`'s `render.motion_blur` when the engine puts it there; this engine did not, so the store falls back to reading `scene.json` from `GET /api/engine/snapshot` (a small zip reader, stored or deflate through `DecompressionStream`), only while Final Render is open and only when `content_revision` moved, and listens to the local `ui.dispatched` event as well as the change events so window undo reaches it. The timeline reader the movie module shares is counted once per opening. The command `render.motionBlur` ("Motion Blur", palette and Render menu) opens Final Render with the section focused. `render.set_settings`'s catalogue schema does not list `motion_blur` (the engine accepts it anyway). Namespace `render` for the shared labels, `movie` for the rest. Run: on, 90 degrees and Opens at the frame wrote `"motion_blur": {"enabled": true, "position": "opening", "shutter": 0.25}` into the `file.snapshot` scene.json and showed the line above; Ctrl+Z restored off, 0.5 and centred; a 12-frame turntable with blur on at 0.5 rendered frames whose parts smear along the turn. Not run: a summary that carries the block (the fallback read is then unused), right-to-left or translated tables.

## Translations of the shots work

### src/i18n/modules/{shots,configurator,measure,animation,movie}/ · the five new namespaces
- refers-to: src/i18n/modules/shots/ (84 strings), configurator/ (158), measure/ (31), animation/ (91), movie/ (93); setup/i18n.py
- kind: decision
- logged: v0.9.0 · 2026-12-03

Each page created its namespace with a `strings.json` and the 25 language files as English placeholders, written by short scripts outside the repository that collect strings with `setup/i18n.py`'s own patterns plus the labels handed through variables; a string that already existed in another namespace with the same meaning is reused and not repeated (28 in movie, including Cancel, Close, the job states, Width, Height, Samples and the folder errors), and a word that meant something else got its own English ("Begins" and "Ends" for the range, "Keys" and "Rigs" for the menus, "Smooth curve", "Step (hold)", "Ease in and out"). The lookup is global, so one English string means one thing across the window. Translator passes then filled the tables: in this tree every language file of the five namespaces holds values that differ from the English key for nearly all entries (checked by comparing each value with its key; es-MX and fr-CA are filled, not empty overrides, and some entries equal their key by design, such as a unit or a name, or in fr and fr-CA a few measure strings), every table has the same string count as its `strings.json`, and `setup/i18n.py check` is the gate for placeholder mismatches. The part files written before those passes call the tables placeholders; the tables in the tree are the record. The shots page's include flags and engine summary lines are engine English and stay untranslated by design (`data-no-i18n`), as does the configurator's `config.check` text. Not run: reading the translated pages in the window, right-to-left or very long strings.

## Light transport in the window

### src/ui/transport/features.ts, badge.ts · the feature store and the CPU badge
- refers-to: src/ui/transport/features.ts :: features, FeatureStore, useWhileVisible, cpuOnlyText, featureLabel, FEATURES_COMMAND; src/ui/transport/badge.ts :: cpuBadge
- kind: decision
- logged: v0.10.0 · 2026-12-03

One shared store answers "what will the GPU refuse in this document" for every view that shows a transport note. `features` reads `transport.features` and `render.devices` only while a view holds it (`use()`, or `useWhileVisible(node)` through an IntersectionObserver), refreshes on scene, document and history events and 200 ms after any mutating `ui.dispatched` (so window undo reaches it), and exposes `refused(code)`, `refusedList()`, `spectralOn()` and an optimistic `setSpectral()`. The source of "refused" is the document's `gpu_refusals` list (or a row with `used` true and `gpu: refuses`), not the per-feature rows, because the engine this was written against still answered `cpu: false, gpu: unknown, used: null` for every row but spectral; the labels for volume, subsurface, rounded edges, spectral, cutaways, fibres and caustics come from `featureLabel`. `cpuBadge()` is a hand-drawn chip glyph with "CPU" whose space is reserved with `visibility`, so showing it moves nothing; its title says the GPU engine does not draw the feature yet. A refusal is only ever a note and a badge, never a modal, and the render still runs on the CPU. The string "CPU" is shared by badge and note and lives in the `transport` namespace. Run in headless Chrome against the 7401c29 engine: the note read Spectral rendering, then Spectral rendering and Rounded edges after an agent set an edge radius, followed undo and redo of both and went empty when both were undone, and the section kept its 173 px height throughout; after the reference scene was built `gpu_refusals` listed volume, subsurface, rounded_edges, spectral, cutaways and fibres. Not run: a WebGPU device in the window (no adapter in headless Chrome, so the refusals were read from the engine only); the other `transport.features` rows were unprobed in that engine and the window does not depend on them.

### src/ui/transport/material.ts, vector.ts, src/ui/material/model.ts, params.ts · media, edges and fibres on the Material page
- refers-to: src/ui/transport/material.ts :: mountTransportParams; src/ui/transport/vector.ts :: VectorRow; src/ui/material/model.ts :: FIELDS, ParamSection, TRANSPORT_SECTIONS, TRANSPORT_LABELS, TRANSPORT_UNITS; src/ui/material/params.ts :: transport (owns, update)
- kind: decision
- logged: v0.10.0 · 2026-12-03

The material parameters of the new transport features are shown in four collapsible groups on the Material page: Medium inside, Subsurface scattering, Rounded edges and Fibres, plus plain-language notes for the Volume and Translucent types. `TRANSPORT_SECTIONS` in `model.ts` says which fields belong to which group; `mountTransportParams(list, ws, store, edits, page)` takes those fields out of the flat list and draws them in section order, and a group appears only when the type lists at least one of its fields. `params.ts` has four one-line hunks (the import, the `transport` mount after `allRows`, a `.filter((s) => !transport.owns(s.field))` on the shown specs and `transport.update(type, d)` after the list patch) because the flat list had no hook for groups. A group opens by itself when a material is first shown or its type changes if the material uses the feature, the Volume type's Medium group and the Translucent type's Subsurface group also open, and a toggle is remembered per material and group for the session; an accent dot marks a used group. Units: edge radius in mm (0 to 10), fibre length in mm (0 to 50), root and tip width in micrometres (0 to 1000), density per cm squared, all sent in metres. Medium priority and the fibre seed are integer fields and are left out of `FIELDS` and All parameters (the engine refuses 2.5 for a u32), and the fibre comb direction and seed appear with `fibre_density`. Transmission scatter is edited as Scatter colour (normalised) and Scatter amount (its largest channel, 0 to 10), and a black scatter keeps the last colour for the session; subsurface radius scale and comb direction are `VectorRow`, three scrubbable `NumberField`s with the material row's tag, because a per-channel scale is not a colour and the sRGB picker distorted it. Fields `material.get` leaves out at default read as the engine defaults (fibre length 4 mm, widths 100 and 40 micrometres, randomness 0.15, roughness 0.3 and 0.6, grey 0.8, comb down). Rows that switch a feature on (edge radius, fibre density, medium priority) and a group header whose feature the scene refuses carry the CPU badge. DOM stability: scrubs of fibre density, comb, edge radius, roughness, scatter amount, medium priority and sss anisotropy and a comb direction edit, under 4x CPU throttling, added or removed 0 nodes, shifted nothing and made exactly one history step per gesture; changing a material's type replaces rows by design. Namespace `transport`; words that already exist elsewhere with the same meaning (Width, Height, Depth, Radius, Randomness, Graph) take the existing translation. Run: edits reached the document (`material.get` showed a volume with depth 0.15 and scatter [3, 3, 3], a translucent type with radius scale [1, 0.5, 0.4], edge_radius 0.002, fibres with length 0.0025, widths 8e-5 and 3e-5 and seed 7) and a CLI render of the saved file showed a cloudy glass volume, a glowing wax, a rounded highlight and a fuzzy velvet ball. Known engine fault left open: `material.set_params` merges a default-stripped value, so edge radius, fibre density, medium priority and a black scatter cannot be set back to 0 from the window. Not run: fibre densities near 400 per cm squared (a headless tab died once under memory pressure; the checks used 60).

### src/ui/transport/cutaways.ts, doc.ts · the Cutaways section of the Scene page
- refers-to: src/ui/transport/cutaways.ts :: mountCutaways; src/ui/transport/doc.ts :: parseCutaway, shapeArg, capArg, CutawayInfo; src/ui/pages/scene.ts :: mountCutaways call
- kind: decision
- logged: v0.10.0 · 2026-12-03

A Cutaways section at the end of the Scene page lists the document's cutaways (switch, name, shape, CPU badge) and edits the picked one; `scene.ts` gained the import and one region at its end. `scene.summary` lists cutaway nodes without shape, cap, switch, invert or targets, so `doc.ts` reads `scene.json` out of the stored project ZIP (`GET /api/engine/snapshot`, `file.snapshot` as the fallback), only while the section is on screen and keyed on the summary revision and the cutaway ids; edits are applied locally first and a read older than the last edit is dropped, and a `cutaway` object on summary nodes would be used instead. Add offers four shapes (Plane cut, Box cut, Sphere cut, Cylinder cut, named apart from the material page's box projection) and places the cutaway at the centre of the selected parts (`view.bounds`) or of the scene, sizes it from those bounds, targets the selected parts or every part, names it "Cutaway n" and selects it so the existing gizmo moves it. The editor has the shape select with Width, Height and Depth, Radius and Cylinder height in a reserved three-row block (a plane gets a line about its blue axis), Cut face (No cap, Part material, Flat colour with a colour input), Cut is on (`cutaway.set_enabled`), Invert the cut, the targets ("Cuts ..." with Cut the selected parts, Add the selected parts and Cut every part through `cutaway.set_targets` set, add and clear) and Remove cutaway (`scene.remove`, one undo step). Size scrubs and colour drags are `scene.set_cutaway` (mergeable), coalesced per frame, then `history.barrier`, so a gesture is one undo step. In the list the arrows move and pick, Enter picks and Space switches. Namespace `transport`. Run: a plane cutaway through a housing with a colour cap rendered half-cut with a yellow cap in RGB mode; a box cutaway made from the selected part sat at its centre and dragging the gizmo's red arrow moved it in one undo step; ArrowUp, Space and Remove cutaway worked and the summary confirmed; width, invert and cap changes under 4x CPU throttling added or removed 0 nodes and shifted nothing. Known faults left open: a cutaway's invert cannot go back to false (the same engine merge as above) and in spectral mode a colour cap is shaded in the part's own colour (the CPU renderer). Not run: a cutaway that has no summary placement.

### src/ui/render/transport.ts · the Light transport section of Final Render
- refers-to: src/ui/render/transport.ts :: mountTransport; src/ui/render/window.ts :: RenderWindow constructor
- kind: decision
- logged: v0.10.0 · 2026-12-03

`mountTransport(win)` is called once at the end of the `RenderWindow` constructor and appends a Light transport section after the others, on a microtask. It holds the Spectral rendering switch (`render.set_settings {values: {transport: {spectral: {enabled}}}}`, then a local `document.changed`), a line saying that it traces wavelengths instead of red, green and blue and is slower to clear up and CPU only, a CPU note and an error line. The switch state is read from `features.spectralOn()` (the spectral feature row's `used`, since the summary's render block has no transport) and is set optimistically; the switch is disabled while sending or when the engine reports no features, in which case the line says so. The note ("Renders on the CPU, because the GPU engine does not draw these yet: ...") sits in a two-line box that is reserved and shown with `visibility`, so it appears and goes away without moving the section (173 px throughout); it lists every refused feature of the document, not only spectral, and the spectral switch carries the badge. Namespace `transport` (the shared section title and labels reuse `render` strings). Not done: a caustics control (`features.ts` knows the caustics label for the note, but no setting existed to switch); `render.set_settings` with transport answers change `none`, so the summary refresh does not follow it and the streamed viewport's restart on a spectral switch was not checked.

### src/i18n/modules/transport/ · the transport namespace
- refers-to: src/i18n/modules/transport/strings.json (78 strings) and 25 language tables; setup/i18n.py
- kind: decision
- logged: v0.10.0 · 2026-12-03

The new namespace was created with English placeholders in every table, a note for the Volume and Translucent types, the type notes and Remove cutaway came in later, and then a translator pass filled all 25 tables: de, es, fr, it, ja, ko, pt-BR, ru, zh-CN, zh-TW and the rest, in five commits of four or five languages each. In this tree every table holds the same 78 strings as `strings.json` and differs from the English key for nearly all of them (one to five entries per table equal their key by design, such as "CPU"). Strings with the same meaning as one in another namespace take that namespace's translation in every table, so merge order cannot change them; strings with another meaning got their own English (the cutaway shapes). Not run: reading the translated pages in the window, right-to-left or very long strings.

## The render route and the timeline polish

### src/ui/render/source.ts, index.ts · render.source, shots, configurations and animations through Final Render
- refers-to: src/ui/render/source.ts :: RENDER_SOURCE, RenderSource, sourceOf; src/ui/render/index.ts :: options, queueSource, submit, render.source; src/ui/shots/render.ts :: renderShots; src/ui/configurator/footer.ts :: renderAll; src/ui/movie/index.ts :: submit
- kind: decision
- logged: v0.10.0 · 2026-12-03

This changes what the v0.9.0 shots, configurator and Render Animation entries describe: Render All Shots, Render all configurations and Render Animation no longer queue with settings of their own, they go through the Final Render window's options. Final Render registers the command `render.source` (not in the palette) with args `{source, open}`; a `RenderSource` is a kind, a label, the engine command and its args, an optional `name(template, camera)` adapter and an optional `done(reply)` text. With `open` true (the default) the window opens on Output Settings with the source in its footer ("Rendering 2 valid configurations as {project}_{config}_{pass}: 160 x 120, 4 samples, PNG, ..."), Add to Queue and Render Now send the source's command with the window's options and the source's args on top, and the source is dropped once queued or when the window closes. With `open` false it queues at once and answers the engine reply, which Render Animation uses because it keeps its own modal dialog (`movie/index.ts` `submit` calls `callCommand('render.source', ...)` instead of dispatching `anim.render`, and its own fields, sequence format, frames, step, camera, frame name, folder and movie, stay its own). The window's options are exactly what it shows: format and format options, transparent background, overwrite, camera, file name template and folder, with the document's width, height, samples, passes and denoise sent explicitly. On purpose, a shot that captured its own render settings is now rendered at the window's size, samples and passes. Shots adapt the window's template with `{shot}` (`shotName`), the configurator keeps its own page template (it must hold `{config}`) and shows it in the footer, and `renderShots` and `renderAll` poll and open the queue or toast what was queued from their `done`. Render Now moves only jobs still queued (a first run failed on an already running job and was fixed before the commit). New strings in `render`, `shots` ("{n} shots", "every shot", "one shot", the Final Render note) and `configurator` (the same note). Run in headless Chrome against the 692d01b engine with render settings of 160 x 120 and 4 samples: Render All Shots opened the window with "Rendering every shot as ...", Add to Queue made two jobs at 160 x 120 and 4 samples with the files `Product on white_Front_beauty.png` and `..._High_beauty.png`; Render all configurations opened it with the page's template and Render Now queued `Colour Red` and `Colour Blue`, written to disk; closing the window dropped the source. Not run: Render Now with a source on a paused queue, a translated or right-to-left window, the desktop shell.

### src/ui/render/source.ts · Draw measurements
- refers-to: src/ui/render/source.ts :: measured, mountMeasureOption, Measured; src/ui/render/index.ts :: options (measurements)
- kind: decision
- logged: v0.10.0 · 2026-12-03

Measurements (the v0.9.0 measure tool) can now be drawn into renders. A Draw measurements check sits with Transparent background and Replace files (appended to `.fsh-render-checks`); `options()` sends `measurements: true` only when it is ticked and at least one measurement is visible, and it applies to the window's own renders, shots, configurations and animations alike. The `measured` store reads `measure.list` only while Final Render is open, on change events and on `measure.*`, `history.*`, `file.*`, `scene.remove` and `scene.duplicate` dispatches, and keeps the user's choice per machine in `localStorage['formshot.render.measurements']`. With nothing visible the check is greyed and `visibility: hidden` (`source.css`), so it keeps its place and the section does not shift when an agent adds or hides a measurement. Namespace `render` ("Draw measurements", "Draws the visible measurements into the picture, as the viewport shows them."). Run: a 6-frame turntable with a size box and the check on gave six frames with the box drawn on the turning part; with an agent adding a measurement, two check clicks, hiding and showing the measurement and a close and reopen, under 4x CPU throttling, 415 nodes were kept, there were 0 childList records and 0 layout shifts and section tops did not move. Not run: measurement kinds other than the size box.

### src/ui/render/index.ts, jobs.ts, src/ui/movie/rows.ts · one toast for a sequence, the job's backend and the movie's encoder
- refers-to: src/ui/render/index.ts :: jobs.onEnded, sequenceOf; src/ui/render/jobs.ts :: Job.backend, jobOf; src/ui/movie/rows.ts :: decorateJob (movie row)
- kind: decision
- logged: v0.10.0 · 2026-12-03

Two changes to what the v0.9.0 queue-row entry lists as not done. Before, `jobs.onEnded` toasted "Render finished" for every frame of an animation; now jobs labelled `<label> frame NNNN` or `<label> movie` in one folder are one sequence, and one toast is raised when none of them is waiting or running: "Animation finished: <label>, 6 frames" with an Open Folder action, or "Animation finished with {n} failed: <label>: <reason>" as an error. A sequence that was only cancelled raises nothing. `Job` in `jobs.ts` gained `backend` (mapped in `jobOf`), so the movie row in `rows.ts` reads the encoder from `j.backend` and no longer parses the job's note. Strings in `render`. Run: the 6-frame turntable raised one toast ("Animation finished: Product on white, Camera 00:43, 6 frames") and the movie row read "MP4: Product on white_Camera.mp4, encoded with libx264" from `backend: libx264`. Not done: the ` frame NNNN` and ` movie` labels still come from the engine in English.

### src/ui/timeline/store.ts, model.ts, src/ui/movie/anim.ts · rigs read from anim.status
- refers-to: src/ui/timeline/store.ts :: TimelineStore (status read, parseRigs); src/ui/timeline/model.ts :: rig_count; src/ui/movie/anim.ts :: timeline; src/ui/timeline/rigs-source.ts :: removed
- kind: decision
- logged: v0.10.0 · 2026-12-03

This replaces the rig reading the v0.9.0 timeline entry describes (`rigs-source.ts :: readRigs`, which fetched the project snapshot zip and guessed rig kinds with the RIG_WORDS heuristics on a timer). `rigs-source.ts` is deleted; the store parses `rigs` from the same `anim.status` read as the status and emits `rigs` only when the JSON changed, and the rig editor's `raw` reads work because the list is the same JSON as the document's rig. The engine's `rigs` is now a list and `rig_count` its length, so `model.ts` and `movie/anim.ts` read `rig_count` (falling back to a list's length or a number). The reason: with the engine of this release the v0.9.0 code read `rigs` as a number and saw no rigs at all, so a rig-only animation could not be played. Run: turntable and orbit rows appeared from `anim.status`, an agent rename and its undo showed, and no snapshot request was made. Not run: rig kinds beyond turntable and orbit.

### src/engine/render.ts, src/ui/timeline/follow.ts, player.ts · a cheaper streamed preview while playing
- refers-to: src/engine/render.ts :: RenderLoop (setPlayback, followSamples, kick, PLAYBACK_SCALE, PLAYBACK_SAMPLES, PLAYBACK_POLL_MS); src/ui/timeline/follow.ts :: followTime; src/ui/timeline/player.ts :: Player onFrame
- kind: decision
- logged: v0.10.0 · 2026-12-03

Playback of the v0.9.0 timeline asked the streamed engine for the full picture at full samples at every frame and got about 0.9 pictures per second. While playing, the streamed loop now asks for half the width and height (a quarter of the pixels), a 2-sample target and polls every 40 ms (`PLAYBACK_SCALE`, `PLAYBACK_SAMPLES`, `PLAYBACK_POLL_MS`); on pause it restarts at full size with the document's samples. `followTime` switches it on and off through `RenderLoop.setPlayback(on, documentSamples)`. Because `render.start` keeps a sample target it was given for the rest of the engine session, once playback has run the loop always sends the document's samples itself and follows changes of them from every summary through `followSamples` (a samples change restarts the viewport). Playback pictures are also kept from going stale: `kick()` bumps a generation so frames still in flight when a new time is shown are dropped, and the player's `onFrame` ignores pictures that arrive while a seek is in flight; without this a stale frame measured a tiny latency and the player sent seeks faster than any picture could finish. Run on a 90-frame turntable at 795 x 447 (pictures counted as `/api/render/frame` 200s after the first 2 s): on a quiet machine 0.89 pictures per second before and 2.61 after; interleaved against the earlier build under a load average of 7 to 8, 0.00, 0.00 and 0.00 before (4 to 6 seeks a second, none ever finished a picture) and 1.07, 1.14 and 1.21 after, with seeks equal to pictures; paused, the canvas returned to 795 x 447 and the HUD read "1 of 128". Under 4x CPU throttling the timeline kept all 132 marked nodes with 0 element insertions or removals and 0 layout shifts during 10 s of playback, and the viewport container kept 137 with 0 shifts over 6 s. The numbers depend heavily on machine load (two shared cores). Not done: the in-window WebGPU engine (`setPlayback` does nothing to it, and its package was not built), and a `samples: null` reset in `render.start` would be cleaner than the compensation.

### src/ui/timeline/follow.ts · the outline, gizmo and raster posed at the shown time
- refers-to: src/ui/timeline/follow.ts :: followTime (POSE_STREAMED_MS, POSE_RASTER_MS); src/ui/timeline/index.ts :: followTime call
- kind: decision
- logged: v0.10.0 · 2026-12-03

When the shown time changes (`ui.anim.time`) the selection outline, the gizmo and the raster modes now follow the animated pose; before, they stayed at the stored pose. `anim.seek` moves the summary `revision`, so a summary refresh also reloads the raster's `scene.meshes` (posed instances) and the overlay follows. When not playing the refresh happens at once; while playing it is throttled to every 500 ms in the streamed mode (to keep the engine for pictures) and every 120 ms in the raster modes. `mountTimeline` calls `followTime(ws, timeline)` with one line and its import. Run: a Body keyed from (0, 0, 0) to (0.5, 0.25, 0) over 1.3 s and selected rendered solid at frames 10 and 20 with the outline and gizmo on the moved part. Not done: when you are not navigating, the overlay and raster at a set time still use the stored camera (`summary.camera`), so the selection outline over the streamed picture is off while a keyed camera sits away from its stored pose; an engine `camera` posed at the shown time in the summary, or a hook to set the view camera without sending `camera.set`, would close it.

### src/ui/timeline/keyed-camera.ts, keyed-camera.css · navigating a keyed camera and Key camera here
- refers-to: src/ui/timeline/keyed-camera.ts :: KeyedCamera; src/ui/timeline/follow.ts :: followTime; src/ui/timeline/keying.ts :: Keying.keyCamera
- kind: decision
- logged: v0.10.0 · 2026-12-03

At a set time under camera keys or a camera rig (orbit, path; a rig without `camera` drives the active one) the keys decide the picture, so a drag in the viewport used to fight them. Now `render.interaction {active: true}` from the viewport switches the view mode to Material Preview through `view.mode` (only when it was Rendered), so the raster shows the navigated camera and the posed parts while the streamed picture keeps showing the keyed camera. A pill, a `fsh-ws-island` appended once to `.fsh-ws-vp` and shown with `visibility`, says "The keys decide the camera at this time, so the view shows Material Preview until you key it here or change the time." and offers Key camera here (`Keying.keyCamera`: position, target and focal length of the navigated camera at the shown time, one undo group) and Back to the keyed view. Any `ui.anim.time` with another time goes back: Rendered again and the keyed pose shows. Under a rig only Back is offered, with "A camera rig moves this camera at this time.", because rigs are applied after the keys and a key would not hold the view there (an orbit rotated a fresh camera key away). The stored view mode is restored on Back; if the window closes in that state the stored mode stays Material Preview. Namespace `animation`. Run: with position keys at 0 s and 5 s, a drag at 1.23 s switched to Material Preview and showed the pill, Key camera here added keys at 1.23 s and `anim.sample` there returned exactly the navigated position (-1.584, 1.391, -0.341), Rendered came back, and a second drag followed by a ruler click hid the pill and restored Rendered; under an orbit rig the key button was not displayed and Back restored Rendered. Not run: a path rig, Tauri.

### src/ui/material/list.ts · Material Templates in the New menu
- refers-to: src/ui/material/list.ts :: the New popover (data-cmd templates.open)
- kind: decision
- logged: v0.10.0 · 2026-12-03

The v0.9.0 templates dialog had commands but no door on the Material page. The page has no menu of its own, and its New button's popover is the page's menu, so the popover now ends with a Material Templates... entry (`data-cmd="templates.open"`, run by the shell's document-level `data-cmd` delegation) after the type groups, and the click handler closes the menu for it. The string is the configurator namespace's existing "Material Templates...". Run: on the Material page, New, the menu ended with the entry, and clicking it closed the menu and opened the Material Templates dialog. Not run: the dialog from the entry with a keyboard only.

### src/ui/render/motion.ts · motion blur read from scene.summary
- refers-to: src/ui/render/motion.ts :: read, blurOf, MotionBlur
- kind: decision
- logged: v0.10.0 · 2026-12-03

This changes the v0.9.0 motion blur entry, which read the block from `GET /api/engine/snapshot` through a small zip reader because the summary lacked it. The engine now puts `render.motion_blur` in `scene.summary`, so `read()` takes it from there (`blurOf(obj(s.render).motion_blur)`), the zip reader, `fromSnapshot`, the `content` field and its reset are gone, and the section no longer makes a snapshot request. Writes are unchanged (`render.set_settings {values: {motion_blur: ...}}`). Run: off, 0.5 and 180 degrees showed as such; an agent's `render.set_settings` (on, 0.25, opening) showed as on, 0.25 and 90 degrees; an agent undo showed the defaults again; no snapshot request was made. Not run: right-to-left or translated tables.

## The last translations

### src/i18n/modules/{animation,configurator}/ · the keyed camera strings and the configurator queue note
- refers-to: src/i18n/modules/animation/ (5 strings added), configurator/ (1 string added); src/ui/timeline/keyed-camera.ts; src/ui/configurator/footer.ts
- kind: decision
- logged: v0.10.0 · 2026-12-03

Six English strings were added to the two namespaces with the window work and then translated in the next passes: in animation "A camera rig moves this camera at this time.", "Back to the keyed view", "Key camera here", "The keys decide the camera at this time, so the view shows Material Preview until you key it here or change the time." and "The view has left the keyed camera."; in configurator "Final Render shows the options; add the configurations to the queue there." They were added by hand (prepended to `strings.json` and to every table, English as the placeholder), so the files are no longer strictly sorted and the root `strings.json` was not regenerated; `./formshot i18n extract` rewrites the root list. The translator passes filled 24 of the 25 language tables per namespace, with "keyed" rendered as the language's word for a keyframe (German "Keyframe", Spanish and French "clave" and "cle"). Finnish (`fi.json`) was not part of those passes and still holds the English text for all six. Not run: reading the translated pages in the window, right-to-left or very long strings.

### src/i18n/modules/{render,shots}/ · the render route and shot count strings, and the last pass as a whole
- refers-to: src/i18n/modules/render/ (7 strings added), shots/ (4 strings added); src/ui/render/source.ts; src/ui/render/index.ts; src/ui/shots/render.ts
- kind: decision
- logged: v0.10.0 · 2026-12-03

The last two passes (the final one of the release, 17 strings in all across animation, configurator, render and shots) translated seven render strings and four shots strings into the same 24 tables. Render: "Animation finished with {n} failed: {name}: {reason}", "Animation finished: {name}, {n} frames", "Draw measurements", "Draws the visible measurements into the picture, as the viewport shows them.", "Final Render is not available.", "Render With the Final Render Options" and "Rendering {source} as {name}: {details}"; shots: "{n} shots", "every shot", "one shot" and "Final Render shows the options; add the shots to the queue there.". Placeholders (`{n}`, `{name}`, `{reason}`, `{source}`, `{details}`) are kept in every table, and `setup/i18n.py check` is the gate for placeholder mismatches. Finnish was not part of the pass: `fi.json` of render, shots, animation and configurator kept the English text for these 17 strings until the lead translated them by hand (commit "fix(i18n): translate the last seventeen window strings into Finnish"), with the terms those namespaces already use (otos, Lopullinen renderöinti, Avainkuva, kokoonpano). In da, nl and sv "{n} shots" stays English because "shot" is the loanword there. Not run: reading the translated pages in the window, right-to-left or very long strings.

## The shortcuts editor

### src/ui/shortcuts/index.ts · ShortcutsWindow and app.shortcuts
- refers-to: src/ui/shortcuts/index.ts :: mount, ShortcutsWindow
- kind: decision
- logged: v0.11.0 · 2026-12-04

`app.shortcuts` was registered by `shell/settings.ts` (opening Preferences at the Keyboard page); the registry throws on a second registration, so the module takes the command over in place through `getCommand` (the `file.import` pattern) and only registers it when it is missing. The window is the shared `EditorWindow` from `ui/graph/window.ts` (store `formshot.shortcuts.window`, title id `fsh-keys-title`), built on the first open with its list painted before it is unhidden, so it opens complete. Escape inside it closes it unless recording or find mode holds the key first. `graph.css` is imported for the window frame because nothing else guarantees it is loaded. Its top corners are 10 px instead of 18 px (scoped to `.fsh-keys-win` in `shortcuts.css`) because the shared 18 px corner covers the middle of the close button; the graph window has the same overlap.

### src/ui/shortcuts/editor.ts · KeyMapEditor
- refers-to: src/ui/shortcuts/editor.ts :: KeyMapEditor (record, assign, resetOne, setFinding, sync, paintRow)
- kind: explainer
- logged: v0.11.0 · 2026-12-04

One component serves the window (`where: 'window'`) and Preferences (`'page'`). The list is one flat `patchList` of group headings and command rows keyed `g:<group>` and `c:<id>`; filtering hides rows, it never rebuilds them, and each row's key caps are a second keyed `patchList` (`s0`, `s1`, `new`). `patchList` calls `update` only for nodes it already had, so both `create` callbacks paint the node they make (the first build left headings and caps empty until that was fixed). Changes to commands arrive through `onRegistryChange('commands')` and repaint on the next frame while the editor is visible; a hidden editor only marks itself dirty and repaints when shown. The status text sits in a one-line hint of fixed height, so messages never move the list. Recording and find mode listen on `window` in the capture phase and stop every keydown (and the lone Alt, Meta and Control keyups) so neither the shell's command listener nor the menu bar's Alt handling sees them; only one editor records at a time. A pointer down outside the key caps or a window blur cancels recording; one outside the editor ends find mode. The prompt is answered asynchronously, so the plan is recomputed after the answer before it is committed.

### src/ui/shortcuts/keymap.ts · chords, conflicts, presets, files
- refers-to: src/ui/shortcuts/keymap.ts :: chordOf, normalizeChord, planChord, commitPlan, presetTarget, resetCommand, exportMap, importMap
- kind: decision
- logged: v0.11.0 · 2026-12-04

The registry's `bind` silently takes a combination from its previous holder; every change here first decides the other command's new list (Replace drops the combination, Swap gives it the combination this command gave up) and sets that before setting the command's own, so the registry never has to steal. A key map is the defaults with the preset's bindings laid over them, and a combination the preset gives away is removed from the command that held it by default (`presetTarget`); applying one is `resetCommandKeys` and then `setCommandKeys` for each command that differs, so the stored overrides stay the plain difference from the defaults. Per-command reset goes back to the current preset's binding, not the bare default, and asks before taking combinations back from other commands. Imports normalise modifier aliases and order, give the listed commands exactly their listed combinations, and keep everything else minus combinations the file claims. Every change mirrors `formshot.shortcuts` to the service key `keys` (the old block's `saveKeys` did the same). The preset id is in `formshot.shortcuts.preset`, which Reset All Preferences clears with the other `formshot.*` keys.

### src/shell/app-shell.ts · exact chord matching in the key listener
- refers-to: src/shell/app-shell.ts :: Shell.listen, the window keydown listener
- kind: decision
- logged: v0.11.0 · 2026-12-04

`comboOf` reads only the platform's `Mod` (Meta on a Mac, Ctrl elsewhere) and ignored the other one, so Control+W on a Mac ran the command bound to W. The listener now returns when Ctrl or Meta is held but the combo has no `Mod+` (or both are held), which keeps `registry.ts` untouched and needs no platform test: the combo already says which of the two is `Mod`. `dock-adapter.ts`'s `isDockChord` and `passKey` still use `comboOf` alone, so Control+J on a Mac toggles the dock; that file is not part of this work. The shared dock under `src/dock/` was not touched.

### src/shell/settings-pages.ts · shortcutsBlock
- refers-to: src/shell/settings-pages.ts :: shortcutsBlock, KeyMapEditorLike
- kind: removed-code
- logged: v0.11.0 · 2026-12-04

The Keyboard Shortcuts page now holds the shared `KeyMapEditor`, loaded with a dynamic `import('../ui/shortcuts/editor')` so the file's import list (owned by the Preferences work) is unchanged; the module is already in the main bundle, so the import resolves at once and the page is built before Preferences can be opened. The row's `sync` tells the editor when the page opens and `onClose` when it closes. The removed block (a search, Reset All and one combo button per command) recorded one combination per command with `setCommandKeys(id, [combo])`, which silently took the keys from their holder and toasted afterwards:

```ts
const combo = comboOf(e);
const owner = commandForCombo(combo);
setCommandKeys(id, [combo]);
if (owner && owner.id !== id) toast(t('{keys} was moved from {command}', { keys: formatKeys(combo), command: t(commandLabel(owner)) }));
```

`shortcutOverrides`, `saveKeys`, `SHORTCUTS_KEY` and the registry imports `comboOf`, `commandForCombo`, `formatKeys`, `resetCommandKeys`, `setCommandKeys` in that file are now unused by it and are left to the file's owner. The `.fsh-settings-key*` rules in `styles/settings.css` are unused for the same reason.

### Menus, palette and tooltips · live key caps
- refers-to: src/shell/menu.ts :: PopupMenu.refresh; src/shell/native-menu.ts :: NativeMenus.signature; src/shell/command-palette.ts :: collect; src/shell/topbar.ts :: Topbar.update
- kind: explainer
- logged: v0.11.0 · 2026-12-04

No change was needed: `setCommandKeys` notifies `commands`, the open menu repaints its rows from `keyLabel`, the palette collects on open and on `commands`, the top bar's tooltips repaint on `commands`, and the macOS menu's signature includes each command's first combination, so `startNativeMenus` rebuilds it with the new accelerator. All of them format through `formatKeys`, the one formatter. A menu shows only a command's first combination.

### Verification
- refers-to: src/ui/shortcuts/, src/shell/settings-pages.ts, src/shell/app-shell.ts
- kind: explainer
- logged: v0.11.0 · 2026-12-04

`npx tsc --noEmit`, `npx vite build` and `./formshot i18n check` pass. A scratch Playwright script against the service on port 8315 (the built window, CPU throttled 4x) passed 27 checks: the window opens from the Edit and Help menus, search, find by keys (W runs Move; Shift+K is free), Cancel, Swap and Replace on a taken chord, a free chord without a prompt, the foreign modifier refused, the View menu and the palette showing the new keys, the new key toggling the library and the same key with Meta not doing so, export, Reset All, import round trip, an import report of three skipped entries, both presets, Reset All back to FormShot, per-command reset, and the Preferences page showing the editor; the service then held `keys: {}`. A second run with `navigator.platform` set to MacIntel passed 6 checks (Command symbol caps, Command+L recorded as Mod+L, shown in the menu and running the command, Control+L refused and inert). Layout shift without recent input after the workspace loaded: 0.00004 (key caps changing width after an import). With input: the list moving as the search filters it (up to 0.26 per keystroke), the found row moving up in find mode (0.036) and key caps changing width while recording (below 0.0002). Not run: the Tauri desktop app (the macOS system menu, its accelerators and the webview's save and open panels), real keyboards with other layouts, and screen readers.

## Menus under the bar (v0.11.0)

### src/ui/menu-fit.ts, menu-fit.css, island-menu.ts, device-menu.ts, shell/home.ts, ui/{lighting,shots,material,timeline}/popover.ts · floor, cap and the more-below hint
- refers-to: src/ui/menu-fit.ts, src/ui/menu-fit.css; src/ui/island-menu.ts; src/ui/device-menu.ts; src/shell/home.ts (openMenu); src/ui/lighting/popover.ts, shots/popover.ts, material/popover.ts, timeline/popover.ts; src/styles/home.css, material.css; src/ui/lighting/lighting.css, shots/shots.css, timeline/timeline.css
- kind: decision
- logged: v0.11.0 · 2026-12-04

FORM-MENU-OVERLAP-FIX applied to every menu that opens at a point or as a dropdown and does not go through `PopupMenu`. Already covered, unchanged: the Library grid's context menu (`ui/library/grid.ts` calls `menu.context`, which `ContextMenus` in `shell/menu.ts` opens). Not menus, unchanged: `ui/library/details.ts` (a details dialog), the dock's "More agents" panel (a panel inside the dock, vendored), `ui/graph/*` (the graph builder's). `ui/shots/variants.ts` and `ui/timeline/lanes.ts` open through `ShotsPopover` and the timeline `Popover`, so they are covered by those classes.

Each changed menu now has: a floor (top never above the in-window bar's bottom plus 4 px, from `barFloor()`, 4 px when the bar is hidden); an inline `max-height` of `menuCap(floor or top)` (shared with `shell/menu.ts`) set before the card is measured; the card is a non-scrolling glass box with an inner `.fsh-fit-list` that scrolls and carries the fade mask; a `.fsh-fit-more` pill; `has-more` while rows remain below, 490 ms in and 160 ms out, set without a fade on opening (`no-fade` plus one forced style read), no transition under reduced motion. A ResizeObserver on the list and its scroll event keep the hint true when rows arrive after opening (the device list). Placement keeps each menu's own corner: island and device menus hang under their button (top = max(floor, button bottom + 6)), the popovers keep their flip above or below their anchor or pointer, Home's menu keeps the clamp to the window. Popovers re-place on `resize` while open.

The four popover classes keep `root` as the element callers fill (now the inner list, mirrored `hidden`), and the outer `card` carries the glass, the class name and the position variables; `material` overrides `root.remove` so its callers' `picker.root.remove()` removes the card. Removed from CSS: `max-height: min(60vh, 480px); overflow-y: auto` (lighting), `min(70vh, 520px)` (shots), `min(70vh, 560px)` (material and the timeline's `min(70vh, 560px)`), and Home's `max-height: calc(100vh - 8px); overflow-y: auto; overscroll-behavior: contain; scrollbar-width: none` (the list carries them). Home, End added to the island, device and Home key handlers (arrows only before).

Ran, at 1280x800, 1871x1080 and 1000x480 with the CPU 4x slower, headless Chrome on port 8318, base engine: device menu with 25 mocked devices, before: top 93, 1337 px tall, bottom 1430 on an 800 window, unscrollable. After: 1280x800 top 93, 600 tall (75 percent), bottom 693; 1871x1080 top 93, 810, bottom 903; 1000x480 top 93, 360, bottom 453; the pill shows at opacity 1, scrollTop to the end reaches the last row and hides the hint, End focuses the last row, Home brings the hint back. Guides menu fits and shows no hint. Home context menu opens at or under the bar at all three sizes. The light-type popover opens under the bar at 1280x800 and 1000x300. Not run: the timeline key menu, the shots and material pickers (the base engine has no `anim.key`, a library is not set), the 80/245/380 ms hint timings, reduced motion. Two Edit calls on the first pass replaced whole popover classes at once; they were reverted with `git checkout` and redone region by region.

## Presentation mode

### src/ui/present/index.ts, presenter.ts, present.css · the chrome, the letterboxed picture and the keys
- refers-to: src/ui/present/index.ts :: mount; presenter.ts :: Presenter.enter, exit, wake, sleep, onKey; present.css; src/modules.ts (the reserved `present` entry, unchanged)
- kind: decision
- logged: v0.11.0 · 2026-12-04

`view.presentation` (F5, View menu section 3, palette) hides the chrome with one attribute on `#fsh-app`, `data-fsh-present`, whose values are `on`, `idle` (strip and cursor faded), `closing` (leaving, engine restore in flight, strip hidden at once) and `leaving` (chrome back, frame still sized by CSS for three frames). No app-shell code changed: `ShellControls` can only close the library and inspector, which would move the grid and write the user's layout, so the hiding is CSS in `present.css` keyed on that attribute. The viewport becomes `position: fixed; inset: 0` on black and every other app region gets `visibility: hidden; opacity: 0; pointer-events: none` (visibility alone let labels that set their own visibility show through: the shading name and the engine state); the grid keeps its tracks, so nothing else moves. Inside the viewport the timeline panel, the islands and chips, the raster canvas (selection outline, raster hold picture) and the overlay canvas (guides, gizmo) are hidden, and the viewport panel's bottom reserve for the timeline is dropped. The frame is letterboxed by CSS from container units on the stage (`round(down, min(100cqw, 100cqh * aspect), 1px)`, the same floor arithmetic as the viewport's own `layout()`), with the aspect from `scene.summary.render` in `--fsh-present-aspect` on the root; the viewport's ResizeObserver then sets its own variables a frame later to the same values, so entering and leaving never show the picture at its old size in the new layout. The shading is switched with `view.mode {mode: rendered}` and the earlier mode (read with `view.mode` and no arguments) is set back on leaving. Esc, Right, Left, Page Up, Page Down and F11 are registry commands enabled only while presenting (the shell's key handler runs them; when disabled nothing is prevented); while presenting a capture-phase keydown guard swallows every other registry shortcut so Ctrl+S, Delete or Mod+Z cannot act on the hidden window. Full screen is `getCurrentWindow().setFullscreen` in Tauri and `document.documentElement.requestFullscreen()` in a browser (the root element, not `#fsh-app`, because the strip lives in `#overlay-root` outside the app element), and is turned off on leaving unless it was on before. The fade is a 2 s timer re-armed by pointermove, pointerdown, wheel and the strip's own commands; it is re-armed instead of firing while the pointer is over the strip.

### src/ui/present/strip.ts · the control strip
- refers-to: src/ui/present/strip.ts :: Strip.paint, paintOption, chip; glyphs.ts
- kind: decision
- logged: v0.11.0 · 2026-12-04

The strip is made once at mount in `#overlay-root` and shown only through the attribute; it is `position: fixed`, centred over the picture's bottom edge from the same aspect variable, at `--z-popover`, a fixed height, and it overlays the picture. Groups: previous, the shot chips and next; per configurator option its name and choice chips; play, full screen and close. Chips are buttons with `data-cmd` (`present.shot {id}`, `present.choose {option, choice}`) run by the shell's click delegation, patched with `patchList` keyed by id and painted when made (patchList only updates nodes that exist, so chips made on entry were empty until the next paint; found in the throttled run). Group visibility and the play button are decided on entry, so the strip keeps its width while presenting; play and full screen swap only their glyph inside a fixed box. A choice that moves other options carries the Configurator page's tooltip ("Choosing {name} moves other options to keep the rules: {rules}", reused through `blockingRules` and `ruleSentence`). Play is the timeline's own `timeline.play` command (enabled and checked from it), so the timeline's player and its preview switch are reused; it is shown when the command is enabled on entry.

### src/ui/present/presenter.ts, session.ts · shots and configurations without changing the document
- refers-to: src/ui/present/presenter.ts :: enter, exit, restore, shot, choose, enqueue; session.ts :: readBefore, readNow, readTime, readContent
- kind: decision
- logged: v0.11.0 · 2026-12-04

`shot.apply` and `config.select` are undoable document commands and the engine has no view-only way to show a shot or a configuration, so the presentation groups its changes and throws them away: on entry `history.begin_group {label: Presentation}` (after reading `scene.summary` for the selection and group depth, `anim.status` for the shown time, `shot.list` and `config.get`), then `selection.clear`; each step is `shot.apply {id}` or `config.select {option, choice}` through the shell's `run`, queued one after another (a newer shot request skips an older one still waiting) and followed by `shot.list` and `config.get` so the marks follow the engine. On leaving it pauses playback, reads depth, selection and time in parallel, sends `history.abandon_group` until the depth is the one read on entry, and puts back the selection (`selection.set` replace or `selection.clear`) and the time (`anim.seek`) when they differ. `Editor::abandon_group` restores each step's undo record and commits nothing, so the undo and redo lists and labels and the saved serial (the dirty flag) are untouched; camera, materials, visibility and the configurator's selected choices come back with the document. Reads go through `api.dispatch` (no toasts, no dispatch notices); writes through `run` so the summary refresh and render kick follow. Run in headless Chrome (Playwright, Chrome 158, SwiftShader) against the service on 8317 with the base engine and the CPU throttled 4x, on a document with three shots, a two-option configurator (Colour Red or Blue as material actions, Lid With lid or No lid as show and hide) and a turntable, saved, then two camera edits and one undo, Body selected and Solid shading: F5 went from the normal layout to the final one between two recorded frames (layout shift 0.2, sources the viewport and frame, the single intended jump; no other shift while presenting); Right, Page Down, Right and Left applied Hero front, Detail top, Side left and Detail top (camera positions read back) with group depth 1; Blue and No lid applied; after 2 s the strip faded to opacity 0 and the stage cursor was none, a pointer move brought both back; play moved the shown time; F11 entered and left full screen three times; Esc restored camera position and target, selection ["1"], history depth 17, redo 1 with labels camera.set and camera.set, group depth 0, dirty true, configuration colour=red lid=on, time null and Solid, with one layout shift of 0.2 for the viewport on the way back and no intermediate frame. The engine shared two cores with other builds and the CPU tracer, so a `scene.summary` round trip took 0.5 to 2.9 s and leaving took 10 to 19 s, most of it the closing state waiting for the engine. Not run: the desktop shell (Tauri full screen), a real GPU or the WebGPU engine, dragging to orbit while presenting, an agent editing during a presentation, right-to-left.

### src/i18n/modules/present/ · the present namespace
- refers-to: src/i18n/modules/present/strings.json
- kind: decision
- logged: v0.11.0 · 2026-12-04

Thirteen new English strings (command labels, strip titles, the start failure and the full screen error), `strings.json` only, sorted as `setup/i18n.py extract` sorts; the language tables are left to the translators. Reused from other namespaces: Play, Pause, Shots and the configurator's rule tooltip. The desktop window needs `core:window:allow-set-fullscreen` in `src-tauri/capabilities/engine-page.json` for the Tauri route (not in this module's files; without it the page's full screen is used). Ran: `python3 setup/i18n.py check`, exit 0; it reports the 44 root strings per language and does not look at a namespace without language tables.

## Workspaces

### src/ui/workspaces/index.ts, layouts.ts, store.ts · the Workspace menu and per-user layouts
- refers-to: src/ui/workspaces/index.ts :: mount; layouts.ts :: BUILTINS, capture, applyLayout; store.ts :: workspaces, syncWithService
- kind: decision
- logged: v0.11.0 · 2026-12-04

The reserved module registers the menu `workspace` (order 45, between Scene 40 and Render 50) with five built-ins (Default, Dress, Lighting, Shots, Viewport Only; the brief's "Light" is named "Lighting" because the English key "Light" already means a lamp in the tables), the person's own workspaces, Save Current as Workspace..., Update, Rename and Delete submenus over the own workspaces, Full View and Reset Section Order. Every workspace is a command (`workspaces.builtin.<id>`, `workspaces.user.<id>`, group Workspace, `checked` when chosen), so the menu marks the chosen one, the palette lists them and the shortcuts editor can key them; own-workspace commands are registered and disposed as the list changes and the menu is re-registered only when ids or names change. A layout is seven optional fields (library, inspector, both widths, page, timeline, dock); a field left out is left alone, so the built-ins never open the dock (opening it starts a terminal) and only Viewport Only closes it. `applyLayout` uses only what exists: `ShellControls.setWidth` and `setOpen`, `inspector.page` (run only when the shown page differs, since running it on the shown page closes the inspector) and the `checked` state of `timeline.toggle` and `view.dock`, all in one task, so no app-shell layout hook was needed. `timeline.toggle` focuses the timeline when it opens it; the focus is put back where it was, or dropped when that element is gone (a closed menu row), so Space keeps working after Shots. Storage is `localStorage['formshot.workspaces']` with a time stamp, mirrored through `POST /api/settings {ui: {key: json}}` (the existing per-user `ui` map, keys matching `formshot.*`, values up to 64 KB) 300 ms after a change; `mount` awaits `GET /api/settings` for at most 400 ms before reveal and the newer copy wins, so the menu and section order are right at first paint. Full View stores what was open (`full`), closes the four panels and sets `data-fsh-full` on the root, whose rules in `workspaces.css` also take the rail and the folded timeline bar away (`--fsh-rail-w: 0` and `--fsh-tl-reserved: 0px !important` over the timeline's inline value); opening any panel by other means ends it (a shell `onLayout` listener and a registry `state` listener), and a reload in Full View stays in it because the attribute is set before reveal.

### src/ui/workspaces/keys.ts, src/shell/app-shell.ts · Space, M and Tab
- refers-to: src/ui/workspaces/keys.ts :: watchKeys, keyAllowed, gateCommand; src/shell/app-shell.ts :: registerOwnCommands
- kind: decision
- logged: v0.11.0 · 2026-12-04

`view.toggleInspector` gained the default key Space and `view.toggleLibrary` M (one edit in `registerOwnCommands`); Full View is `workspaces.fullView` on Tab. The shell's single listener stays the only runner; the module adds a window capture-phase keydown listener that remembers the event for one task, and the three commands (and every workspace command) get an `enabled` that refuses while that event is current and: the key repeats, a text field has focus, a scrim dialog is open, focus is inside `#overlay-root` (menus, the graph window, Final Render), the dock or Home. For Space, Tab and Enter, focus must also be on the page body or in the viewport, not on a control or row and not in the timeline. A refused command makes `runCommand` return false, so the shell does not call `preventDefault` and the browser's own action runs (a focused button is pressed by Space, Tab moves focus). Menu and palette runs have no current key event and are never refused. The two shell commands are taken over in place through `getCommand(id).enabled`. Existing bindings checked: the gizmo (Q, W, E, R) and guides (O) do not collide; the timeline plays on Space only when it has focus and stops the event itself; the graph editor's Tab (add node) and Space (pan) act on its surface and stop the event, and its window is inside `#overlay-root`; text fields are excluded by the shell already. One real conflict: `measure.tool` (src/ui/measure/index.ts) has the default key M and registers after the shell, and the registry gives a key to the last registration, so M runs Measure until that default becomes Shift+M (requested from the lead, with the tool button's "(M)" title). With `formshot.shortcuts` set to `{"measure.tool": ["Shift+M"]}` M toggled the library and Shift+M chose Measure.

### src/ui/workspaces/sections.ts · inspector section order
- refers-to: src/ui/workspaces/sections.ts :: SectionOrder
- kind: decision
- logged: v0.11.0 · 2026-12-04

No change to `inspector.ts` was needed: a MutationObserver on the inspector page slot (child list) and on each page (subtree) finds groups of top-level `.fsh-ws-section` elements (a page itself, or a wrapper such as the Image page's `.fsh-img`; sections nested in a section, like Labels in the Material page, move with their parent), stamps each section with `data-order-key` (`s:<data-section>` when the page gives one, else `n<arrival index>`, since titles are translated) and places it from `localStorage['formshot.sectionOrder']` (`pages[<page>]` or `pages[<page>/<wrapper class>]`, mirrored to the service like workspaces) in the same microtask as the page's mount, so a stored order is drawn first time. Sections the store does not name keep their natural slots. Dragging starts from a header (`.fsh-ws-section-title`, or the Image page's `.fsh-img-sec-head` without its reset button) after 4 px, with pointer events and pointer capture, never HTML drag and drop; positions are read once at the start, the dragged section follows the pointer with `transform` and the others step aside by its height with `transform`, the inspector scrolls near its edges, Escape cancels, and the drop clears the transforms and makes one `insertBefore` in the same task, then swallows the click that follows. A section swaps when the dragged top edge passes the midpoint of one above it, or the bottom edge one below. Groups with two or more sections get `fsh-wsp-sortable`, which carries the grab cursor. Reset Section Order empties the store and puts every mounted group back in arrival order.

### (workspaces) · verification
- refers-to: src/ui/workspaces/ :: (all)
- kind: verification
- logged: v0.11.0 · 2026-12-04

`npx tsc --noEmit` and `npx vite build` passed. Headless Chrome (Playwright, `/usr/bin/google-chrome`) against this tree's service on 127.0.0.1:8316 with the 0.10.0 seams engine, "Product on white" open, CPU throttled 4x through CDP: Default, Dress, Lighting, Shots, Viewport Only, Dress and Default applied from the menu, and Tab in and out of Full View, each reached its final library, inspector, viewport, timeline, rail and dock rectangles and page in the first frame after the click, with 22 sampled frames after it all identical (no intermediate layout). The layout-shift entries in those runs are the intended move of the stage in that frame, plus one more entry a frame later from `.fsh-ws-vp-frame`: the viewport fits its picture frame in a `requestAnimationFrame` after its ResizeObserver (src/ui/viewport.ts `layout = frameLater(...)`), which happens the same way for the existing panel toggles; and on the first visit to Material and Shots the pages' own content arrived later (0.022 and 0.005). Full View restored exactly the earlier rectangles; Space in Full View opened the inspector and ended it. Own workspaces: saved "Mine", applied it after Lighting, reloaded (checked in the menu), cleared the local copy and reloaded (taken back from the service), renamed to "Mine 2" and reloaded, deleted and reloaded (gone; Update, Rename and Delete disabled). Keys: typing " m" and Tab in the library search typed and moved focus, toggling nothing; with the name dialog open Space, M and Tab did nothing; Space on a focused rail button pressed it; Tab on it moved focus. Sections: on Lighting, dragging "Light and shadow links" onto "Lights" put it first with no child-list change during the drag, one remove and one add at the drop and zero layout-shift entries; a click without movement and an Escape-cancelled drag changed nothing and left no transform; reload kept the order; Reset Section Order and a reload restored it; on Image, Exposure dragged below Bloom without toggling its fold, kept after reload as `image/fsh-img`. Full View survived a reload (one 0.0001 shift during load, under 4x) and Tab then restored the panels. Not run: a workspace that opens the dock, the desktop web view (Tauri), touch dragging, right-to-left, translated tables.

## Preferences from one table

### src/shell/settings-pages.ts · the table: help, defaults, hooks and the rows that lived elsewhere
- refers-to: src/shell/settings-pages.ts :: SettingDef (check, portable), PAGES (viewport, navigation, import), SETTINGS, find, coerce, accept, resettable, atDefault, stage, writeSetting, resetSetting, persistMany, exportValues, applyValues, tableRows, engineChoice, navPreset, setNavPreset, cadValue, cadOptions, importOption
- kind: decision
- logged: v0.11.0 · 2026-12-04

This changes the v0.2.0 entries above: the table now carries every preference the window keeps, each row with a help text (`description`, shown under the label and read by search), a default, a store and, for values kept outside the table, `read` and `apply` hooks on the key the feature already used (`docs/PREFERENCES.md` lists them). New pages Viewport (52), Navigation (54) and Import (58), with hand-drawn `viewport` and `navigation` icons in `LOCAL_ICONS`. Viewport quality, adaptive sampling and viewport denoising moved from Rendering to Viewport with their service keys unchanged. New rows: `viewportEngine` (`formshot.viewportEngine`, then the older `formshot.gpuview`; the probe already asked `settings.get {key: 'formshot.viewportEngine'}`, so `settings.get` and `settings.set` now also take a row's storage key and `probe.ts` needed no change), `viewportMaxSide` and `viewportGuard` (the probe's `formshot.gpuview.maxSide` and `formshot.viewportEngine.guardMs`, the latter shown in seconds), `navigationPreset` (`formshot.viewport` field `nav`, applied by running `view.navigation.<preset>` when the workspace has registered it, else written to the field; read from the checked command first), five import defaults (fields of `formshot.import.options`, which the import sheet reads when it opens) and `cadQuality` (`formshot.cad.quality` through `defaultQuality`/`setDefaultQuality`, a custom quality as `chord,angle`, which `parseQuality` already accepts). Theme and accent became live rows (`check` tests the hex colour; the theme is checked against `THEMES`). The key strings for the viewport engine are copied rather than imported from `src/engine/gpu/probe.ts`, which would pull the WebGPU loader into the shell's chunk; keep them equal. `navigation.ts` and `view-state.ts` were not edited. `coerce` gained `check` and options for free-form and block rows; `accept` is the strict form for imports (wrong type, out of range or not a choice is refused instead of falling back). `writeSetting` is split into `stage` (store, apply, announce) and the save, so an import stages every value and then saves once per store (`persistMany`): the `render` object is sent whole, and several concurrent posts could have arrived out of order. `renderDevice` is `portable: false`. `settingRow` wraps each renderer and, for a row with a store and a default, appends a reset button in a third grid column every field reserves (so controls stay aligned and nothing moves when it shows); a block may give its own `reset` (the device list replays its change handler so `render.set_device` runs). After a reset the focus goes to the row's control, because the button hides and would drop focus to the body, where Escape no longer reaches the window. `buildPage` returns a `PageView` with `filter(tokens)` (a row matches when every word is in its page, group, label, help or id, English or translated; rows get `data-filtered`, groups `hidden`), `reset()` (language last, since it reloads) and `changed()`. `selectRow` patches its options with `patchList` when they come from a function (the custom CAD quality). Not in the table on purpose: the shortcuts (their own page and export), the Outside agents choice (a permission, never imported) and window state such as places, sizes and counts. The shortcuts block and its helpers were left untouched.

### src/shell/settings.ts · search, Reset Page, export, import and settings.list
- refers-to: src/shell/settings.ts :: SettingsWindow (find, count, none, needle, search, clearSearch, specHay, paintMarks, resetPage, refresh, onKey, make, sync, drawWire, queueSpy), exportDialog, importDialog, parsePrefs, saveText, openText, mount
- kind: decision
- logged: v0.11.0 · 2026-12-04

The search field sits in the header between the title and close, so the window gains no row; the match count is drawn inside the field at a fixed width. Typing filters every table page through `PageView.filter` and every registered page by its title, group, keywords and text; empty pages and their tabs get `hidden`, a reserved note says "No preference matches.", the window keeps its size, and the tab rail's height is held in `--fsh-settings-nav-hold` while a search is active (without it the fold button moved up as tabs hid). The current tab moves to the first visible page, the wire is cleared while the current tab is hidden, and scroll-spy and arrow keys skip hidden sections. Matches are marked with the CSS highlight registry (`CSS.highlights`, name `fsh-settings-find`), which writes no DOM; where a webview lacks it, filtering still works unmarked. Mod+F focuses and selects the field; Escape clears a non-empty search and otherwise closes as before; closing clears it. Each page head is now a bar with the fold button and Reset Page (visibility-hidden while the page is at its defaults, `hidden` on registered pages), which asks first. A setting change now queues the window's own sync (`onSettingChange` also calls `refresh`), so reset buttons follow at once. Export Preferences writes `{format: 'formshot.preferences', version: 1, app, appVersion, exported, values}`: a download in a browser; on the desktop the save panel (`plugin:dialog|save`, already allowed) and `prefs.write_file`. Import reads with a file input or the open panel and `prefs.read_file`, refuses another format or a newer version, applies what `applyValues` accepts and lists the skipped keys with their reasons in a reserved report box; a language change waits until the dialog closes. Both dialogs say that keyboard shortcuts are exported and imported from their own page. Commands: `settings.list` (palette false, the table with values), `settings.export` and `settings.import` (palette and the General page's Preferences File group). The two dialogs' file helpers repeat `ui/lighting/files.ts`'s download and file input in a few lines rather than importing a module of another owner. Strings: 78 added to the settings namespace, English only; the language tables are left to the translators.

### (Preferences) · verification
- refers-to: src/shell/settings.ts; src/shell/settings-pages.ts; src/styles/settings.css
- kind: verification
- logged: v0.11.0 · 2026-12-04

`npx tsc --noEmit` and `npx vite build` pass. Run in headless Chrome against the service on 127.0.0.1:8314 (engine at the seams) with the CPU throttled 4x and a slow network, through a script kept outside the repo that reached the command registry with an init script: the three new pages exist and every field row shows its help; Mod+F focused the search; "render" left Rendering, Viewport and Agent Programs with 4 rows and 7 marks; "denoise" left one row on Viewport with its other group hidden; "consent" found the Outside agents page by its keywords; "mouse orbit" left Navigation; a word with no match showed the note and no page; the window stayed 760 by 720 throughout; Escape cleared the field, showed every page again and removed the marks, and with an empty field closed the window. `settings.list` gave 32 rows, each with help, default, value, page and type; `settings.get` answered by storage key. Changing viewport quality, merge, the navigation preset, the viewport engine and the CAD quality showed reset buttons on those rows only and Reset Page on their pages; the existing keys held the new values and `view.navigation.middle-orbit` read as checked; a row reset restored the default and hid its button (a toggle row too, without toggling). Export downloaded 30 values without the render device; Reset Page on Viewport, Navigation, Import and Interface restored the defaults; importing the file with an unknown key, an out-of-range sample count and a render device added applied 29 and listed those 3 with their reasons; every value then matched the values before export, and the service's `settings.json` held the imported render values. With the engine set to frames from the service, a reloaded window's chip said WebGPU in the window is turned off; set back to automatic it tried WebGPU again (and fell back because the wasm package is not built). Layout shift: 0.0000 without recent input during search, row reset, Reset Page, export and import; the window's opening 0.0014, from the workspace's empty state behind the scrim; the filtered rows, groups and tabs moving into place after typing sum to 3.48, all marked as following input. Not run: the desktop app (native panels, `prefs.write_file` from the window), a webview without the highlight registry, right-to-left languages, an import that changes the language.

## Label placement in the viewport

### src/ui/labels/tool.ts, footprint.ts, focus.ts · the footprint, slide, scale and rotate
- refers-to: src/ui/labels/tool.ts :: LabelTool, mountLabelTool; footprint.ts :: partsWearing, footprintOf, gripAt, planePoint, slideTo, snapOrigin; focus.ts :: setLabelFocus, labelFocus, labelDrag, labelLive, wantLabel, takeWant; src/ui/labels/index.ts :: paint, refresh
- kind: rationale
- logged: v0.11.0 · 2026-12-04

The section publishes its selected label (the same object its list holds, so local edits are shared without copying) with the material, whether `label_set` can run and a `shown()` test (`checkVisibility` of the section root, an IntersectionObserver invalidating the overlay when it changes). The tool paints through `addOverlayLayer` with `cameraMatrices(camera.raster(), w/h, null)`, the matrices the gizmo and the measurements use, so it moves with the camera at once. Parts come from the summary's nodes (`kind` part, `shown`, `material`, row-major `world`), cached per summary object; `scene.meshes` is not needed. Corners, centre and top-edge middle are projected; the rotate handle sits 26 px beyond the top edge along the projected up; a footprint whose world normal (inverse transpose) faces away is dashed and not grabbable; knobs are 8 px squares and a 5 px circle filled `#f4f4f5`, accent when hovered. Grips are tested handles first (all footprints), then bodies. Slide: the pick point is the pointer minus the offset to the centre at the press, so the label does not jump; one `view.pick` per animation frame and never two in flight (`d.picking`, `d.wantPick`); the new up is the old up rotated by the minimal rotation from the old normal to the new (Rodrigues with k = a x b, `v c + k x v + k (k.v)/(1+c)`), then made orthogonal; a half-turn falls back to plain projection. Scale works in the label's rotated plane: the pointer's plane coordinates against those at the press scale width and height separately, Shift projects onto the press diagonal (one factor). Rotate measures the angle in the unrotated frame (right0, up0), which is the frame the rotation is defined in. Ctrl: whole millimetres in object space on the two axes other than the one closest to the normal, the bounds centre (world `view.bounds` centre taken into object space) within 10 px converted by metres-per-pixel at the hit over the part's mean axis scale; sizes in whole mm; 15 degree rotation steps. Edits merge into `d.pending`; one queued send task per drag reads the pending fields when it runs, so the chain never holds stale values. The drag's tail (settle picks, last send, `history.undo` on Escape if any set was applied, barrier, `render.interaction` off, the section's refresh) is one chain task, so a new drag can start while the old one finishes and its barrier cannot fall between the new drag's sets; `labelDrag` counts drags so the section's refresh stays off until the last one ends. Escape uses `history.undo` rather than setting the start values back, because the opening barrier makes the merged entry exactly the drag and undo leaves no empty step in the history (a redo entry remains until the next edit). The cursor is set inline on the viewport stage (`style.cursor`), because the stage's own cursor rules have higher specificity than a module stylesheet could rely on. No DOM node is created by the tool: the section's fields are patched by its existing `paint()` on `live`.

### src/ui/viewport-input.ts, src/ui/import/drop.ts · the two hooks
- refers-to: src/ui/viewport-input.ts :: ViewportGrab, addViewportGrab, attachInput (pointerdown, pointermove, end), withTool; src/ui/import/drop.ts :: NativeDropClaim, claimNativeDrop, mountDropZone (native drop)
- kind: rationale
- logged: v0.11.0 · 2026-12-04

viewport-input.ts: an import of `mountLabelTool`, a `grab` member of the `Drag` union, `ViewportGrab` with `addViewportGrab` (a module-level set) above `ViewportTool`, one block in `pointerdown` that offers a left press to the grabs after a pick request and before the gizmo (not while a region is armed) and captures the pointer, one line each in `pointermove` and `end` forwarding to the grab (a cancelled pointer cancels it), and one line in `withTool` mounting the tool beside the measure tool with a no-op `setTool`. The grab is before the gizmo because a dropped image selects its part and that part's gizmo sits over the new label; the gizmo still works outside the footprint. import/drop.ts: `claimNativeDrop(claim)` and one line in the native drop handler that lets a claimant take the paths before they are imported (not while Home is open). Browser drops need no hook: the labels module listens to `drop` on window in the capture phase and calls `preventDefault` only when every file is an image and the point is inside the viewport frame, and the import zone's bubble listener already returns on `defaultPrevented` (its overlay still hides first).

### src/ui/labels/drop.ts, image.ts · an image dropped on a part
- refers-to: src/ui/labels/drop.ts :: attachImageDrop, addAt, widthFor; image.ts :: uploadImage, isImagePath
- kind: rationale
- logged: v0.11.0 · 2026-12-04

`view.pick` at the drop point, the part's material from the summary, `placeFromHit` (the Place on Surface rule) on the node's row-major world, a width of half the `view.bounds` radius clamped to 5..100 mm, then per file: upload (browser, `uploadImage` split out of `pickUpload`) or the path as given (desktop), `material.label_add` through `ws.run` (errors toast) with the image's proportions when the browser could decode it, and `history.barrier`; then `selection.set` on the part (the Material page follows the selection) and `wantLabel` so the section selects the new label once `material.labels` lists it, with the aspect fix of Add from Image for desktop drops. Three strings added to `labels` (43 now): "Drop the image onto a part to print it there as a label.", "Label added where the image was dropped.", "That part has no material to carry a label. Give it a material first.". No projection choice was added: `fsh-scene` labels have one planar projection.

### (label placement) · verification
- refers-to: src/ui/labels/tool.ts; drop.ts; src/ui/viewport-input.ts
- kind: verification
- logged: v0.11.0 · 2026-12-04

`npx tsc --noEmit` and `npx vite build` pass. Headless Chrome (Playwright, 1440 by 900, CPU throttled 4x through CDP) against the service on 8313 with the base engine, a 0.4 m cube wearing a material with a 160 by 80 mm label on its front face, overlay pixels read back from the overlay canvas: the footprint and its five handles were drawn where the streamed picture prints the label, a mouse orbit moved it (centre 627,478 to 737,460) and the reverse orbit brought it back to the same pixel; a slide with 10 picks and 10 merged `label_set` calls moved the origin from (0, 0, 0.2) to (0.102, -0.039, 0.2) and raised the summary's history depth by exactly one (undo label `material.label_set`), and one Undo restored (0, 0, 0.2); Escape mid-drag restored the origin with the depth unchanged; two Ctrl slides ended on (0, -0.072) and (0.080, -0.066), whole millimetres and the centre line; a corner drag scaled 160 by 80 to 224.1 by 108.9 mm with the section reading "Width 224.1 mm, Height 108.9 mm" before release; Shift kept the ratio (0.4858 before and after); Ctrl gave 271 by 146 mm; the rotate handle gave -53.6 degrees (the field read -54 during the drag) and Ctrl rotate -30.000; each of these was one undo step. A synthetic browser drop of a 120 px PNG on the front face added one label at the pick point (0.0733, 0.0600, 0.2000 against the pick's 0.07333, 0.06000, 0.20000), normal (0, 0, 1), 100 by 100 mm, embedded as `fshot:textures/...png`, one undo step, the part selected and the row selected in the section. Layout shift over the whole run: 0.1415, all of it at load and when the Material page first filled its Parameters section on selection; the same steps on a build of the base commit measured 0.1415 with the same 0.1406 entry, and nothing was recorded during any label drag, scale, rotate, Escape or drop. Not run: the desktop drop path (`claimNativeDrop`, no Tauri here), touch input, orthographic and other camera types, a part with a non-uniform scale or a rotated part, many parts sharing one material.

## The node editor window at 0.11.0

### src/ui/graph/search.ts, menu.ts, editor.ts · search that reaches operations, and the filtered add on a dropped wire
- refers-to: src/ui/graph/search.ts :: addEntries, searchEntries, wireEntries, socketFor, ioFor; menu.ts :: PickItem.deep, ranked; editor.ts :: addEntry, openAddMenu, openWireMenu; interact.ts :: Interaction.up
- kind: decision
- logged: v0.11.0 · 2026-12-04

The add entries are built once per catalogue: one per node kind, plus one per value of the enum settings that pick an operation or a shape (`op`, `gradient`, `wave`, `profile`, `feature`, `metric`) and a colour constant. Operation entries are `deep`: the add menu and the browser hide them until something is typed, so the grouped list stays the list of kinds, and a search answers "Multiply" with the hint "Math" (the kind) and adds the math node already set to multiply (the entry's `preset` is merged into the new node's default settings). Search results are ranked (exact label, label prefix, label substring, then the kind or hint) and shown flat with the hint, because ranking breaks the group runs the grouped list relies on for its header keys. A wire dropped on empty canvas (a socket drag with no picked link that ends off any node) opens the same menu titled "Add a node that connects here", filtered by `wireEntries` to kinds with a socket that accepts the wire (same-type socket first, then any `converts` match); picking one adds the node beside the drop point (left of it for an input end) and links it in the same graph, so it is one `material.set_graph`. Dragging a linked input off and dropping it on empty canvas still disconnects, as before.

### src/ui/graph/links.ts, interact.ts, editor.ts · inserting a node onto a wire
- refers-to: src/ui/graph/links.ts :: LinkLayer.nearest; editor.ts :: insertCandidate, insertPlan, insertInto, insertMoved, markInsert, dropPayload; interact.ts :: NodeDrag.insert
- kind: decision
- logged: v0.11.0 · 2026-12-04

`LinkLayer` keeps each wire's two end points and `nearest(point, tolerance)` samples the same cubic as `curve` at 32 steps (after a bounding-box reject) to find the wire under the pointer, 10 screen pixels wide at any zoom. A node is inserted when it has no links at all (a node moved alone, or one dragged from the browser) and `ioFor` finds an input that takes the wire's output type and an output the wire's input takes; the candidate wire is drawn 4 px in the accent while dragging (`is-insert`, a stroke change only). The insert, the move or the add and the relink go into one graph, so the gesture is one undo step. Wires into the material output count like any other.

### src/ui/graph/browser.ts, preview.ts, editor.ts, graph.css · the node browser, setups and the live preview
- refers-to: src/ui/graph/browser.ts :: NodeBrowser, BrowserHost, Payload, Setup; preview.ts :: LivePreview; editor.ts :: browserHost, addSetup, loadSetups, saveSetup, removeSetup; graph.css :: .fsh-graph-split, .fsh-graph-side, .fsh-graph-live
- kind: decision
- logged: v0.11.0 · 2026-12-04

The window body holds a two-column grid (`.fsh-graph-split`): the browser at a fixed 248 px, or a 36 px rail when collapsed (T, or its button; kept in `sessionStorage['formshot.graph.browser']`), and the canvas. Both widths are fixed, so loading the preview, the setups or a search never moves anything; collapsing moves the canvas's left edge, and the view is shifted by the same amount in the same frame, so the nodes stay where they were on screen (measured: node 1 at 537 px before, collapsed and after). The browser has a search field (Mod+F or /; Enter adds the first row at the canvas centre, arrows move through rows), the kinds by category, and Setups from `graph.setups` with Save Selection as Setup (a small form over the list, `graph.setup_save`) and a remove button on the user's own. Rows are patched with `patchList`; the Setups header is keyed by whether it carries the save button, because `update` does not add the button to a header made during a search. Items are added by double-click, Enter, or a pointer drag onto the canvas (a ghost label follows; it captures the pointer only once the drag starts, so a double-click is not retargeted to the list); a dropped kind onto a wire is inserted. A setup is added as one graph change: ids renumbered from `nextId`, positions relative to the drop point, settings and inputs merged over each kind's defaults, texture settings that name a texture this document lacks cleared, and its outputs applied only to material inputs nothing drives yet. Saved setups are per user in the engine's user data folder (native/HASHOUT_LOG.md), not in the document, so saving makes no history step.

The live preview (`LivePreview`) sits at the top of the browser: a square box, `min(230px, 48cqh)` tall so short windows keep some list, holding an `img` that is only ever swapped with `swapMedia` after the new picture decodes; while a new picture is on its way the old one stays, dimmed only when it belongs to another material, and an "Updating" chip fades in through `delayedIndicator` (300 ms) without taking space. It asks `graph.preview` (256 px, 32 samples, studio or the scene environment from its Light select, kept per session) 450 ms after each committed edit, after an outside change the editor re-reads, and at once on opening; it polls every 250 ms with `wait_ms: 0`, so no request holds the engine bridge, and a token drops answers from older requests. The engine renders on its own worker thread, so the window's main path only sends a small request and decodes a PNG. `graph.` commands are in the editor's quiet list, so preview polls never mark the editor stale. The output node keeps its small `material.preview_maps` swatch.

### src/ui/graph/layout.ts, editor.ts · auto-layout and Tidy
- refers-to: src/ui/graph/layout.ts :: unarranged, layout; editor.ts :: arrange, tidy, restore
- kind: decision
- logged: v0.11.0 · 2026-12-04

Node positions are document data: `position` of each node in the material graph JSON, saved in the `.fshot` and changed only through `material.set_graph`; the output node's place and the view are view-only, per material for the session. A graph nobody arranged is one with two or more nodes all at the same position (what an agent or an import that writes no positions leaves, since missing positions read as 0, 0). Such a graph is laid out when the editor opens it or re-reads it, in the window only: opening never adds a history step or dirties the document, and the positions are written with the next edit (whose single undo step then returns the graph exactly as it was, positions included, and the editor lays it out again). Tidy (Shift+T or the header button) lays out the current graph and commits it as one undo step; when nothing moves, nothing is sent. The layout is layered by distance to the output: a node's column is one more than the deepest node it feeds, columns stand 72 px apart at the widest node's width to the left of the output node, column 0 is ordered by the material input it drives (catalogue order) with unlinked nodes last, later columns by the mean height of the nodes they feed, each column centred on the output node's middle with 28 px gaps using measured node heights.

### src/ui/graph/menu.ts, graph.css · the pick menu under the menu bar (FORM-MENU-OVERLAP-FIX 3b)
- refers-to: src/ui/graph/menu.ts :: PickMenu.show, PickMenu.showMore, barFloor, MORE_PILL; graph.css :: .fsh-graph-menu-list, .fsh-graph-menu-more
- kind: decision
- logged: v0.11.0 · 2026-12-04

The graph's pick menu (add, wire add, connect or disconnect) keeps opening at the pointer, flipped left or above when there is no room, and now takes the shell menu's three rules: its top is never above `.fsh-menubar`'s bottom edge plus 4 px (the window top when no bar is drawn), its `max-height` is set inline to `min(340, menuCap(floor))` with `menuCap` imported from `shell/menu.ts` before the menu is measured (hidden by `visibility` while measured), and the more-below hint (the list masked into the card's glass with the registered `--fsh-graph-menu-more`, and the 56 by 12 pill) shows when rows remain below, from the first painted frame (`no-fade` while opening), fading out in 160 ms at the end and back in 490 ms, with no fade under reduced motion; `showMore` runs on open, on the list's scroll and after each filter. The 340 px cap of the old look stays as an upper bound under the 75 percent cap. The menu closes on window resize. Removed from `show`:

```ts
    const w = 260, h = 340;
    setStyleVar(this.root, '--fsh-graph-mx', `${Math.round(Math.min(Math.max(4, x), window.innerWidth - w - 4))}px`);
    setStyleVar(this.root, '--fsh-graph-my', `${Math.round(Math.min(Math.max(4, y), window.innerHeight - h - 4))}px`);
    setHidden(this.root, false);
```

Measured (right click high and low on the canvas): 1280x800 top 165 and 307 (bar bottom 43), 340 tall (cap 600); 1871x1080 top 207 and 545; 1000x480 top 105 and, flipped above a pointer at 387, top 47 (bar 43 + 4); in every case the top stayed the same in six frames while opening, the hint showed at opacity 1 on the first read, and ArrowUp to the last row hid it with the row inside the list.

### src/ui/graph/graph.css · the close button and the top resize corners
- refers-to: src/ui/graph/graph.css :: .fsh-graph-edge.is-ne, .is-nw, .is-e, .is-w
- kind: decision
- logged: v0.11.0 · 2026-12-04

The 18 by 18 px top corners of the shared editor window (graph, UV and shortcuts editors) covered the middle of the close button, so a click there began a resize. The top corners are now 6 px tall like the top edge, and the side edges start under the 36 px header; every edge and corner still resizes, and `EditorWindow` is unchanged. Removed: `.fsh-graph-edge.is-e, .fsh-graph-edge.is-w { top: 8px; ... }` (now `top: 36px`). Measured: `elementFromPoint` at the close button's centre is the close button at 1280x800, 1871x1080 and 1000x480.

### src/ui/graph/ · verification of P16's exit, a graph edit is one undoable command
- refers-to: src/ui/graph/editor.ts, commit.ts, interact.ts, browser.ts; native/crates/fsh-commands/src/ext/graph.rs
- kind: decision
- logged: v0.11.0 · 2026-12-04

Run in headless Chrome (Playwright, `/usr/bin/google-chrome`) against the service on 127.0.0.1:8311 with this tree's built window and a debug engine from this tree, the CPU throttled 4x through CDP after the editor opened, on a Generic material whose graph was noise into a colour ramp into base colour. For each gesture the engine's history depth (`scene.summary` `history.depth`; the catalogue has no other history listing) was read before and after, then Mod+Z and Shift+Mod+Z were pressed in the window and `material.get`'s graph compared, as canonical JSON, with the graph before and after. Every gesture grew the history by exactly 1, one undo restored the previous graph exactly and one redo the edited one: add from the Tab search ("multiply" answered Multiply · Math, the node came with op multiply), connect (noise value to math a), move a node (header drag), a value drag (noise scale scrubbed 70 px, merged live sends and one step), insert onto a wire (Mix dragged from the browser onto ramp colour to base colour), a wire dropped on empty canvas (noise colour, the filtered menu had 16 rows, "checker"), delete, add a free node (Tab, "invert"), insert that existing node onto the noise to ramp wire, add a setup (double-click Noise into colour ramp) and Tidy: 11 of 11. Also run once unthrottled with the same result except the setup double-click, which found the pointer-capture fault fixed in browser.ts. Separately: the browser search ("multiply" then Enter, +1), copy and paste (+1), Mod+D (+1), Shift+Right nudge (+1), help listing Tidy, Mod+F focusing the search, saving and removing a user setup (no history step). Layout shift at 4x: none while opening the editor and loading the first preview (678 ms at 1400x900, 1249 ms at 1000x480), none on a value drag and the preview swap; the only entries were with recent input (the browser's collapse and expand by click, 0.066 each, the canvas box moving while its nodes stay put, and the pick menu shrinking while typing, under 0.002), so the cumulative shift without recent input was 0. Not run: an engine error badge (the window refuses every invalid link before sending, and no gesture here produced a refusal), a graph changed by an agent while the editor is open, the HDRI preview, translations of the 25 new strings (English in `src/i18n/modules/graph/strings.json` only), right-to-left.

## The UV editor

### src/ui/uv/index.ts, editor.ts · the window, its commands and what it sends
- refers-to: src/ui/uv/index.ts :: mount, OPEN_UV_EDITOR; src/ui/uv/editor.ts :: UvEditor (refresh, write, unwrap, symmetrize, addSet, copySet, removeSet, drag, pump, exportLayout, paintAll, paintButtons, paintStatus); src/ui/graph/window.ts :: EditorWindow (imported, not edited); src/ui/graph/graph.css (imported for the window frame)
- kind: decision
- logged: v0.11.0 · 2026-12-04
`view.uvEditor` (View menu, section 3, label "UV Editor...") loads `editor.ts` on first use and toggles one `UvEditor`, a floating `EditorWindow(host, 'formshot.uv.window', 'fsh-uv-title')` in the overlay root. The module has no workspace handle, so it calls `ctx.api.dispatch` itself and emits `document.changed` with `source: 'uv'` after every write so the workspace refreshes its summary and kicks the viewport; it ignores its own events and re-reads on the others (scene, document and history changes, hello, resync, and `ui.dispatched` for selection and history commands), debounced 120 ms and never while a write or drag is in flight. It works on the first selected part (summary node of kind part with its `mesh`); no part shows "Select a part to edit its UVs.". Sent: `scene.summary {}`, `uv.layout {node, set, binary: true, picture}` (picture only when the background is the base colour image and not yet loaded for this part and set), `uv.unwrap {node, set, seams, joins, angle: 66}`, `uv.relax {node, set, charts}` (the selection, all when empty), `uv.pack {node, set}`, `uv.symmetrize {node, set, axis}`, `uv.transform {node, set, charts, translate | rotate + pivot | scale + pivot, merge: true}` then `history.barrier {}`, `uv.add_set {node}`, `uv.copy_set {node, from}`, `uv.remove_set {node, set}`, `uv.export_layout {node, set, format, size, stretch, path?}`. A drag is one undo step the way the graph editor's are: deltas are sent one request at a time (the next is the pointer's position minus what the engine already has), merged by the engine under `mesh.replace`'s merge key, and a barrier closes the step at pointer up; the canvas keeps the dragged charts drawn where the pointer left them until the reloaded layout arrives, so nothing snaps back. Seam edits are kept per mesh key for the session (`Map<mesh, Map<"a:b", cut|join>>`, welded vertex pairs from `geo`, which do not change when unwrap appends vertices) and go to every `uv.unwrap`. An unwrap, symmetry or set change renumbers charts, so the chart selection is dropped after those; pack and relax keep it. Export writes to the path in the popover (suggested beside the saved project as `<part>-uv<n>.<ext>`) or, with the field empty, downloads the bytes the engine answers. A shared mesh is named in the status line ("Shared by {n} parts: edits change all of them", the part names in its tooltip).

### src/ui/uv/view.ts, model.ts · the canvas, drawing without DOM changes, and picking
- refers-to: src/ui/uv/view.ts :: UvCanvas (setLayout, build, heatPaths, paint, paintEdits, paintSelection, paintRulers, handles, down, move, up, dropPreview, frame); src/ui/uv/model.ts :: parseLayout, index, chartAt, nearestCorner, cornerEdge, edgeKey
- kind: decision
- logged: v0.11.0 · 2026-12-04
One canvas sized by a ResizeObserver; everything (checker or base colour image, eighths grid, charts, edges, seam edits, selection box and handles, rulers) is drawn in one requestAnimationFrame pass, so a redraw never touches the DOM. Per chart a `Path2D` of triangles and three of edges (inner, seam, border by the corner kinds `uv.layout` sends) are built in UV units once per layout and stroked under a transform with line widths divided by the scale, so pan and zoom never rebuild paths; the heatmap builds 12 stretch bins per chart on first use (blue at 1, yellow at 1.5, red from 2 and up, as fsh-uv's pictures). A drag preview is the selection's affine applied with `ctx.transform`. Rulers are millimetres from `mm_per_uv` (the part's world scale included) with a step from 0.01 to 10000 mm chosen to keep 64 px between labels; a mesh without UVs shows UV units. Picking: chart under the pointer by bounds then point-in-triangle, topmost first; seam mode takes the nearest corner edge within 7 px; handles are four corner squares (uniform scale about the selection's centre) and a circle above the top edge (turn, Shift snaps 15 degrees). Middle or right drag, Alt or Space with the left button pan; the wheel zooms about the pointer; double click or F frames; Ctrl+A selects every chart. Toolbar (40 px) and status (24 px, the window's own row) heights are reserved, and status figures have fixed widths with tabular numbers.

### src/i18n/modules/uv/strings.json · the uv namespace
- refers-to: src/i18n/modules/uv/strings.json
- kind: decision
- logged: v0.11.0 · 2026-12-04
43 English strings, sorted, no language tables yet (translators add them). Reused from other namespaces rather than copied: "None", "Size", "Format", "File", "Background", "Part", "Checker", "UV set" and "Cancel".

### src/ui/uv/ · what ran
- refers-to: src/ui/uv/*
- kind: verification
- logged: v0.11.0 · 2026-12-04
`npx tsc --noEmit` clean, `npx vite build` built. In headless Chrome (Playwright, `/usr/bin/google-chrome`) with CPU throttling 4x on the service at 127.0.0.1:8312 and the engine from this tree: Dark studio template, Khronos Duck imported and selected, View > UV Editor... opened on it, a chart clicked, dragged 60 px over 12 moves (history depth 2 to 3, the chart's UVs moved by 0.128, 0.051), Seams on and an edge clicked ("10 charts · 1 seam edits"), Unwrap (+1 step, 84 charts, stretch 1.05 mean, 1.38 worst, overlap 0.0%), Pack (+1 step), Stretch on. Layout shift after the window opened: 0 (the first run measured 0.00002 from status figures changing width, fixed with fixed widths; the shifts recorded before opening, 0.0082 in all, are the workspace loading). Console: one 422 from `library.list` (the service had no FORMSHOT_LIBRARY), nothing from the editor. Not run: the base colour image background on a textured part, the export popover in the browser (the engine side ran), rotate and scale handles by pointer (the engine's turn and scale ran through dispatch), light themes, the desktop shell.

## Lead fixes and the editors' translations

### src/shell/dock-adapter.ts, src/ui/measure/index.ts · exact dock chords and the Measure key
- refers-to: src/shell/dock-adapter.ts :: comboId; src/ui/measure/index.ts :: MODE_KEYS, the measure.tool command
- kind: decision
- logged: v0.11.0 · 2026-12-04

Two faults the builders' reports named in files they did not own. The dock adapter's `comboId` (behind `isDockChord` and `passKey`) matched a chord holding the modifier that is not Mod on this platform, so Control+J toggled the dock on a Mac after the shell's own listener had become exact; it now applies the listener's rule (a chord with Control or Command counts only when it holds Mod and not both). Workspaces gave the library toggle the key M while the Measure tool, registered later, also claimed M and won it; Measure now defaults to Shift+M and its button title says so. Checked with `tsc --noEmit`; the Measure binding was checked by the workspaces builder through a shortcut override in headless Chrome, the dock chord was not run in a browser.

### src/shell/settings-pages.ts, src/styles/settings.css · the old shortcut block's leftovers
- refers-to: src/shell/settings-pages.ts :: imports, shortcutsBlock; src/styles/settings.css
- kind: removed-code
- logged: v0.11.0 · 2026-12-04

The shortcuts editor replaced the body of `shortcutsBlock`, which left these unused after both branches merged. Removed from settings-pages.ts: the registry imports `comboOf`, `commandForCombo`, `commandLabel`, `commands`, `defaultKeys`, `formatKeys`, `resetCommandKeys` and `setCommandKeys` (the import line now reads `import { commandChecked, commandEnabled, getCommand, runCommand, type CommandSpec } from './registry';`), and:

```ts
const SHORTCUTS_KEY = 'formshot.shortcuts';
function shortcutOverrides(): Record<string, string[]> {
  try {
    const raw = JSON.parse(localStorage.getItem(SHORTCUTS_KEY) ?? 'null') as unknown;
    return raw && typeof raw === 'object' ? raw as Record<string, string[]> : {};
  } catch {
    return {};
  }
}

function saveKeys(): void {
  void api.post('/api/settings', { keys: shortcutOverrides() }).catch((err: unknown) => toast(t('Could not save the preference: {error}', { error: errText(err) }), 'error'));
}
```

Removed from settings.css (the container rule `.fsh-settings-keys` stays, the Keyboard page still uses it):

```css
.fsh-settings-keys-bar { display: flex; align-items: center; gap: var(--space-2); }
.fsh-settings-keys-find { position: relative; display: flex; flex: 1 1 auto; align-items: center; min-width: 0; color: var(--text-muted); }
.fsh-settings-keys-find > .fsh-icon { position: absolute; left: var(--space-2); pointer-events: none; }
.fsh-settings-keys-find .fsh-input { width: 100%; padding-left: 28px; }
.fsh-settings-keys-list { display: flex; flex-direction: column; min-height: calc(var(--ctl) * 4); }
.fsh-settings-key { display: grid; grid-template-columns: minmax(0, 1fr) minmax(0, 7rem) 168px var(--ctl-sm); align-items: center; gap: var(--space-2); min-height: var(--ctl); border-bottom: 1px solid var(--line-1); }
.fsh-settings-key[hidden] { display: none; }
.fsh-settings-key-name { min-width: 0; overflow: hidden; color: var(--text-primary); text-overflow: ellipsis; white-space: nowrap; }
.fsh-settings-key-group { min-width: 0; overflow: hidden; color: var(--text-faint); font-size: var(--fs-11); text-overflow: ellipsis; white-space: nowrap; }
.fsh-settings-key-combo { height: var(--ctl-sm); border: 1px solid var(--line-2); border-radius: var(--radius); background: var(--surface-field); color: var(--text-secondary); font-family: var(--mono); font-size: var(--fs-11); cursor: pointer; }
.fsh-settings-key-combo:hover { border-color: var(--accent-line); color: var(--text-primary); }
.fsh-settings-key-combo.is-recording { border-color: var(--accent-color); background: var(--accent-soft); color: var(--accent-color); }
.fsh-settings-key-combo:focus-visible { outline: 2px solid var(--accent-color); outline-offset: 1px; }
.fsh-settings-key-undo { width: var(--ctl-sm); height: var(--ctl-sm); }
.fsh-settings-key-undo.is-idle { visibility: hidden; }
```

### src/i18n/modules/{graph,labels,settings,uv,keys,workspaces,present}/ · the editors in 25 languages
- refers-to: src/i18n/modules/graph/, labels/, settings/ (strings added), uv/, keys/, workspaces/, present/ (new tables)
- kind: decision
- logged: v0.11.0 · 2026-12-04

Five translator passes, five languages each, added the editors' 239 new strings (graph 25, labels 3, settings 78, uv 43, keys 57, workspaces 20, present 13) to all 25 tables: one hand-made edit appending to each existing table, the new namespaces' tables created whole in the order of their `strings.json`. Placeholders are kept in every table and every file has exactly the keys of its `strings.json` (checked by a script outside the repository). es-MX and fr-CA hold full tables in the new namespaces; in graph, labels and settings, whose regional tables were empty and fall back to es and fr, they hold the new strings only. Terms the translators were least sure of, for a native reviewer: the workspace name Dress, UV charts (islands in most languages), node setups and the key map. Kept in English on purpose: product and format names, key caps, units, and in Indonesian the UV and setup vocabulary the existing table already keeps. Not run: reading the translated windows, right-to-left or very long strings. The translators' builder logs note one table set (the Asian languages' new namespaces) generated by a script kept outside the repository, which is allowed for new data files.

## Exchange in the window

### src/ui/exchange/index.ts · four commands, the File menu and the hooks
- refers-to: src/ui/exchange/index.ts :: mount, pickMaterialPaths, pickMaterialFiles; src/shell/menus.ts :: PENDING `file.exportScene` (unchanged); src/modules.ts (the reserved `exchange` entry, unchanged)
- kind: decision
- logged: v0.12.0 · 2026-12-04
`file.exportScene` was a pending File menu row; it is taken over in place through `getCommand` (as `file.import` is) or registered when absent. `file.exportWeb` and `file.exportSpin` go in File section 3, `file.importMaterial` in section 2 beside Import Model. Each is enabled while the catalogue is unknown or holds its engine command (`export.model`, `export.web`, `export.spin`, `material.probe_import`), so a menu never greys out before the engine has answered, and each refuses with a toast when no project is open (`workspace.state`). Dialogs are built on first use and kept hidden in the overlay root afterwards, so reopening shows the same nodes. Import Material picks files with the Tauri open panel on the desktop (MaterialX, ZIP and the map extensions) and a hidden file input in the browser; a path list in the command's arguments skips the picker. The import's `catalogue` (src/ui/import/engine.ts) is shared rather than loading the catalogue a second time.

### src/ui/exchange/sheet.ts, files.ts · one dialog frame, places and downloads
- refers-to: src/ui/exchange/sheet.ts :: ExchangeDialog (open, close, setPhase, progress, notes, sync); src/ui/exchange/files.ts :: choosePlace, download, discard, showFolder, documentTitle, safeName
- kind: decision
- logged: v0.12.0 · 2026-12-04
Every exchange dialog is one `ExchangeDialog`: a fixed 620 by 660 frame (44 px head, scrolling body, a status block and a footer), so the box never changes size. The progress row (stage, bar, percent) keeps its 22 px and only turns visible through `delayedIndicator` (300 ms delay, 250 ms minimum), the notes box is a fixed 76 px scroller whose warnings are a keyed `patchList`, and the footer's result button (Show in Folder on the desktop, Download in the browser) carries its label from construction and is only hidden with `visibility`, so Close, the result button and Export keep their places; a dialog without one (Import Material) has an empty, `display: none` button from the start. The Cancel button reads Cancel, Stop (while running; disabled with its reason where the engine cannot stop, as for `export.model`) or Close. Inputs are disabled while running and given back afterwards; Escape and the scrim close the dialog without stopping the work, which finishes with a toast. Places: on the desktop the Tauri save panel (`plugin:dialog|save`, filtered to the format's extensions, starting in the last folder used, kept in `formshot.exchange.folder`) gives the file, or for the web and spin exports the folder the engine creates; in the browser `POST /api/exchange/exports` gives a fresh service folder and the window downloads from it through a one-use ticket (`streamTicket`) on an anchor, so a large ZIP streams to disk instead of through a blob. A failed or cancelled browser export deletes its service folder. Show in Folder reuses `POST /api/output/open`. The desktop needs no `prefs.write_file`-style bus command: the engine writes the paths the save panel returns.

### src/ui/exchange/model.ts · Export Scene
- refers-to: src/ui/exchange/model.ts :: ModelExport (loadFormats, paint, go, finished, fetchResult), parseFormats
- kind: decision
- logged: v0.12.0 · 2026-12-04
The format list comes from `export.formats` (read once, on first open); each format's `options` decide which checks are enabled (selection only, hidden parts, variants, FormShot materials for GLB as `native`, text for STL and PLY as `ascii`, bake with its size), and a check a format does not read is disabled with "{format} does not read this option" rather than hidden. The engine's `carries` and `side_files` text sits under the format, with a fixed two-line note for USDZ (AR conventions: stood on the ground at the origin, preview surfaces, no lights; `export.model` has no AR switch, USDZ is always written that way) and STL. Only the options the format reads are sent to `export.model`. The reply's counts, size and side files make the summary, and its `warnings` are listed in the dialog, which then stays open; without warnings it closes. A toast always follows, with Show in Folder or Download. In the browser a file with side files (OBJ, USDA, USDC) downloads as a ZIP of the whole export folder, other formats as the file itself. Choices persist in `formshot.exchange.model`.

### src/ui/exchange/web.ts, spin.ts · folder exports with progress and stop
- refers-to: src/ui/exchange/web.ts :: WebExport (go, poll, track, done, stop); src/ui/exchange/spin.ts :: SpinExport (go, poll, track, done, cancelled, stop)
- kind: decision
- logged: v0.12.0 · 2026-12-04
Web configurator: mode (3D viewer, Pictures, Both), configurations limit, page title, and for pictures the longest side, samples (the document's unless asked otherwise) and JPEG or PNG; picture fields are disabled in 3D mode. `export.web` writes the page synchronously (shown as "Writing the page", indeterminate); when it queued picture jobs the dialog polls `export.web_status {folder}` every 600 ms, shows "Rendering pictures: done of total" with the mean progress, and Stop sends `export.web_cancel {folder}`; pictures that did not render are named in the warnings. Spin viewer: columns, rows, the elevation range (rows above 1), start angle, size and samples (the document's unless asked), JPEG or PNG with quality, background (as rendered, transparent for PNG, or a colour), inertia; over 1296 frames blocks Export with its reason. `export.spin` answers at once with an id; `export.spin_status {id}` is polled every 700 ms (rendering then assembling), Stop sends `export.spin_cancel {id}`, and a cancelled export says no folder was left. `overwrite: true` is sent because the desktop save panel has already asked about replacing, and a browser export always writes into a new folder. Done: the browser downloads the folder as `<name>.zip`, the desktop offers Show in Folder.

### src/ui/exchange/material.ts, drop.ts · Import Material, drops and the drop card
- refers-to: src/ui/exchange/material.ts :: MaterialImport (start, show, prepare, fill, go), parseProbe, Upload; src/ui/exchange/drop.ts :: mountDrops, caption, pathSources, fileSources, sharedStem; src/ui/import/drop.ts :: captionDrop, claimFileDrop, DropInfo, mountDropZone (caption, sense, over, show, the DOM drop and native enter); src/ui/library/panel.ts :: mountLibraryPanel (head tools); src/ui/material/list.ts :: paintPicker (templates section)
- kind: decision
- logged: v0.12.0 · 2026-12-04
The sheet takes a queue of sources (a path, or browser files with an optional main file) and for each: uploads browser files to `POST /api/exchange/materials` (nested names kept, so a dropped folder keeps its layout and a MaterialX document finds its images), runs `material.probe_import {path}`, and lists what will be imported in a fixed 236 px list patched by key: for MaterialX one row per material with a check box (unchecked rows are left out through `materials`), the roles of its maps and its surface model; for map sets one row per set with its roles, real-world size and skipped files. Missing maps, skipped surfaces, unmatched images, duplicate normal maps and MaterialX documents inside a ZIP (which `material.import_mtlx` cannot read in place) are all listed as notes. A folder probe that finds no sets but MaterialX documents is probed again on the first document. Map sets take an optional name and the placement (three planes at real-world size, or the part's UVs). Import sends `material.import_mtlx` or `material.import_maps`, each one undo step in the engine, emits `document.changed` and `scene.changed`, drops the upload (the images are kept in the project by the engine), toasts, and moves to the next source; it stays open when there were notes. Hooks, each one region: the Library panel's head gains an Import Material button (`data-cmd="file.importMaterial"`, before the save button); the Material page's New picker gains an Import Material... button beside Material Templates...; `src/ui/import/drop.ts` gains `claimFileDrop` (browser drops are offered to claims before the import takes them, as `claimNativeDrop` does for the desktop) and `captionDrop` with `DropInfo` (names on the desktop, MIME types in the browser, and whether the pointer is over the viewport). The exchange module claims drops without models or projects that hold MaterialX documents, ZIP archives, folders without models (checked through `/api/imports/scan` on the desktop; a folder with models goes to `file.import`) or images outside the viewport (images over it stay with the labels claim, which runs first). Loose browser images are grouped under a folder named after their shared name prefix, so the undo label reads "Import maps from metal_plate" rather than an upload id. The card's title now says what the drop does: models and unknown files "Drop to import into the scene", images over the viewport "Drop on a part to place it as a label", images elsewhere "Drop to import the maps as a texture set", MaterialX "Drop to import the MaterialX materials", ZIP "Drop to import the texture sets in it", folders "Drop to import what the folders hold". The title is set before the card is unhidden and on every pointer move; it is stretched to the card's width so a shorter caption does not move its box (the rule now sits in `import.css`, see Lead fixes for exchange).

### src/ui/import/formats.ts, src/shell/home.ts · the 0.12.0 model formats
- refers-to: src/ui/import/formats.ts :: MODEL_EXTS, FORMAT_LABELS; src/shell/home.ts :: MODEL_EXTS
- kind: decision
- logged: v0.12.0 · 2026-12-04
usd, usda, usdc, usdz, 3dm and ifc are model extensions in the import module (picker accept list, desktop open panel filter, drops, launch opens) and on Home (picker, drops, format chips); the drop card's chips gain USD, USDZ, 3DM and IFC. Home still leaves out STEP and IGES as before.

### src/i18n/modules/exchange/strings.json · the exchange namespace
- refers-to: src/i18n/modules/exchange/strings.json
- kind: decision
- logged: v0.12.0 · 2026-12-04
175 English strings, sorted, no language tables yet. Reused from other namespaces rather than copied: "Cancel", "Close", "Download", "Export...", "Export Scene...", "Import", "Stop", "Format", "Materials", "File", "File name", "Frames", "Options", "Background", "Colour", "Transparent", "Width", "Height", "Samples", "JPEG quality", "Start angle", "Placement", "Material name", "Material variants", "Selected parts only", "No warnings.", "Uploading", "Reading...", "Could not open the folder: {reason}", "The upload failed ({status})", "The upload was cancelled", "The FormShot service is not reachable", "{n} files", "{n} nodes", "{n} materials", "{n} skipped" and "{i} of {n}".

### src/ui/exchange/ · what ran
- refers-to: src/ui/exchange/*; src/ui/import/drop.ts; src/ui/import/formats.ts; src/shell/home.ts; src/ui/library/panel.ts; src/ui/material/list.ts
- kind: verification
- logged: v0.12.0 · 2026-12-04
`npx tsc --noEmit` clean, `npx vite build` built. Headless Chrome (Playwright, `/usr/bin/google-chrome`), CPU throttled 4x, against the service on 127.0.0.1:8331 with the engine built from this tree; layout shift measured with a `layout-shift` observer around each step. Export Scene on a new project with the Khronos BoomBox and a cube: GLB (FormShot materials on, 10.6 MB), OBJ (ZIP of OBJ, MTL and pictures), STL as text, PLY, USDA and USDC (each a ZIP with its textures folder) and USDZ (10.5 MB) were each written by the engine into a service folder and downloaded from the dialog, 9 to 13 s each; with the cube hidden, STL listed "1 hidden node was left out" and stayed open; shift 0.00018 over that run, all from the top bar's end zone (not this module). Web configurator, Both at 160 px and 4 samples: page written, one picture rendered and polled, `Empty studio web.zip` (21.4 MB) downloaded; Pictures at 900 px and 256 samples stopped after 4 s: Stop, then "1 of 1 pictures were not rendered" listed; shift 0.00033 and 0.00002. Spin viewer 4 by 1 at 96 by 72, 2 samples: rendered and assembled with progress, `Empty studio spin.zip` downloaded (10 files, sheet 384 by 72); 36 by 1 at 320 by 240 stopped after 5 s: 37 jobs cancelled in the queue, no folder left; shift 0.00003 and 0.00001, sources the footer buttons before their labels were fixed per dialog (since then fixed). Import Material: open_pbr_carpaint.mtlx through File > Import Material... (one row, one undo step: history depth 3 to 4, label "Import materials from open_pbr_carpaint.mtlx", undo removes it); gltf_pbr_boombox.mtlx through the Library panel's button (missing maps listed, cancelled); Metal032_1K-JPG.zip dropped outside the viewport (caption "Drop to import the texture sets in it", one set with five roles, three notes, one undo step); the nine metal_plate maps dropped as loose files (one set, named "Plate", UV placement, one undo step); the captions for an image over the viewport, an image elsewhere and a GLB were read off the card; shift 0 for each of these steps after the list header got a reserved line and the caption a full-width box (before: 0.0012 per sheet from the header and 0.0001 to 0.0002 per caption change). The Material page's New picker shows Import Material.... Import Model with preview.usdz (2 triangles), formshot_test_v8.3dm (148 triangles, 23 nodes) and SimpleWall.ifc (80 triangles, 8 nodes): the picker's accept list held each extension, the import sheet probed and imported them; the shifts in those steps (0.004, 0.015, 0.007) came from the open Material page's sections and parameter rows, not from the import sheet. Console: a 422 from `library.list` (no FORMSHOT_LIBRARY on this service), a 400 from `POST /api/textures` when the Material page opened over imported map materials, and 404s from the render queue's thumbnails of spin frames that the spin assembly had already deleted; none from this module. Not run: the desktop shell (Tauri save and open panels, Show in Folder), native drops, a folder dropped as a directory entry (the synthetic drops carried loose files), light themes, Firefox and Safari.

## Lead fixes for exchange

### src/ui/import/index.ts, upload.ts · the empty-drop toast and USD layers
- refers-to: src/ui/import/index.ts :: open; src/ui/import/upload.ts :: REFERS, groupFiles; src/i18n/modules/import/strings.json
- kind: decision
- logged: v0.12.0 · 2026-12-04
The toast for a pick or drop that holds no model still listed the 0.11.0 formats; it now names USD, USDZ, 3DM and IFC too, so the key in the import namespace changed and the 25 language tables were updated with it. `REFERS` lists the formats whose files point at other files, and only those are uploaded with the files dropped beside them: usd, usda and usdc join gltf and obj, since a USD layer can reference sublayers and textures by relative path (USDZ carries its own, 3DM and IFC embed what they use).

### src/ui/import/import.css, src/ui/exchange/exchange.css · the drop title rule
- refers-to: src/ui/import/import.css :: .fsh-imp-drop-title; src/ui/exchange/exchange.css
- kind: removed-code
- logged: v0.12.0 · 2026-12-04
The exchange builder stretched the import drop card's title from `exchange.css`, which styled another module's element and left the rule to whichever sheet loaded. Removed from exchange.css: `.fsh-imp-drop-card .fsh-imp-drop-title { justify-self: stretch; }`; `.fsh-imp-drop-title` in import.css now starts with `justify-self: stretch;`. The title appears only in the drop card, so the selector's reach is the same.

## Hand-off sync in the window

### src/ui/handoff/browse.ts, service.ts, describe.ts, index.ts, handoff.css · Keep in sync
- refers-to: src/ui/handoff/browse.ts :: row, linkRow, browse (shown, toggle, the keep box); service.ts :: SyncState, SyncLink, setSync, open; describe.ts :: PAUSED, syncText; index.ts :: handoff.synced and handoff.sync listeners, the browse host's onSync; handoff.css :: .fsh-handoff-item, -sync, -switch, -track, -sync-state, -keep
- kind: decision
- logged: v0.13.0 · 2026-12-05
Open a Hand-off is where the switch lives, because it is the list of hand-off sources: each row is now the pick button plus a fixed 21ch cell holding a switch (its own `fsh-handoff-switch`, drawn like the Preferences switch, input over the track at `var(--z-raised)`) and one line of state. Rows for files kept in sync that are not in the watched folders (FormCAD's GLB and 3MF opened by path) come from the reply's `links` and are keyed `file:<path>`; a row's `data-file` is its model path, which is how `handoff.sync {link}` events find it, and `shown` patches only the checkbox, the state text, its title (the error) and `data-sync` (the state's colour: ok, warn or danger tokens). The box "Keep in sync" under Open it sends `sync: true` with the open; if the link cannot be made the dialog stays open with the reason. A FormSurface row without a mesh has the switch disabled with a tooltip. The module toasts Updated <title> from <app> on `handoff.synced`, and on a link turning to error or missing. To keep the dialog still while the list loads, `.fsh-handoff-list` has a fixed 240px height (was min 120px, max 280px), the empty note keeps its line while hidden, and the sources block keeps two lines. 19 strings added to the `handoff` namespace (79 now); the 25 language tables are left to the translators. Run: `npx tsc --noEmit` and `npx vite build` clean; headless Chrome with the CPU throttled 4 times and a layout-shift observer against the service on 127.0.0.1:8350 (scratch `hwatch/verify.js`): opening with the box, opening a FormCAD GLB by path, the list with both switches on and the maps row disabled, a GoF change (Watching, Change seen, Updating..., Updated just now, row box unchanged), six quick FormCAD exports (one update), a half-written GLB (Being written, then updated), a removed source (Source removed and a toast), a held history group (Paused during an edit) and a running render (Paused while rendering), the switch off and on; layout shift from the dialog 0 in every step (before the fixed list height the dialog moved by 0.009 to 0.019 when its list loaded). The scene tree's own rows moving when a re-import adds a part (0.001) are that panel's, not this module's. Not run: light themes, a real FormCAD or FormSculpt, the desktop app.

## The console and the Agents and Scripting page

### src/ui/console/index.ts · commands, the View menu and the bus
- refers-to: src/ui/console/index.ts :: mount, CONSOLE_COMMANDS; src/modules.ts (the reserved `console` entry, unchanged)
- kind: decision
- logged: v0.13.0 · 2026-12-05
The reserved stub became the module. The console is a viewport panel (`slot: 'viewport'`, `overlay: true`, order 90), so it floats over the bottom of the viewport above the timeline (its root sits at `bottom: var(--fsh-tl-reserved)`, the variable the timeline sets on the viewport slot) and opening, closing or resizing it moves nothing else; a docked panel would have needed the timeline's and the viewport's reservations, which are not this module's. A dock tab was not taken because the dock is the shared FormVis copy, edited by no FormShot module. Commands: `console.toggle` (View menu section 1 beside Timeline, `Mod+backquote`, `allowInField`; when the console is open but focus is elsewhere the key focuses its line instead of closing it), `console.clear`, and `console.run {line}` (kept out of the palette) so another module can open the console on a line. Contract F: `agent.traffic` arrives by type; `plugin.*` and `link.*` through the `*` handler of the existing event stream, so no new route. The console listens from mount, so traffic that comes while it is closed is there when it opens.

### src/ui/console/panel.ts · Console
- refers-to: src/ui/console/panel.ts :: Console (constructor, mount, setOpen, toggle, clear, push, run, exec, announce, help, complete, recall, flush, row, grip)
- kind: decision
- logged: v0.13.0 · 2026-12-05
The whole DOM is built once in the constructor and only rows are added: `push` queues entries and `flush` appends them once per animation frame as one fragment, drops the oldest rows past 500 and keeps the log at the bottom only when it already was there, so reading older rows during a burst is not interrupted. A row is written once and never patched. The busy ring of the line keeps its place and turns visible through `pendingClass` (300 ms delay, 250 ms minimum). Typed lines run one after another through `api.dispatch` (`/api/engine/dispatch`, the window's own route, so no consent and no traffic event); a reply with `ok: false` or an HTTP error is a red row with the time taken. After a success `announce` emits the change event the service would have published for an outside edit (`document.changed` for `file.` and `document.`, `selection.changed`, `history.changed`, otherwise `scene.changed`, the mapping of `change_event` in `backend/app/engine.py`), skipped for catalogue entries with `mutates: false` except `selection.*`, so the summary, the Material page and the render restart as after any edit; aliases are resolved through the catalogue's `aliases` list first. Help reads the catalogue once (descriptions, argument schemas with `?` for optional ones and enum choices; `help prefix.` lists names). Tab completes the first word to the unique name or the common prefix and lists the candidates otherwise. History: 200 lines in `formshot.console.history`, Up and Down with the unsent draft kept; open state, height and hidden sources in `formshot.console.open`, `.height` and `.hidden`. Esc clears the line, or closes when it is empty; Ctrl+L clears. The log carries `data-no-i18n`, so engine replies are never run through the translator; its interface strings are translated when written.

### src/ui/console/parse.ts · typed lines
- refers-to: src/ui/console/parse.ts :: parse, tokens, value, splitLines
- kind: decision
- logged: v0.13.0 · 2026-12-05
`material.apply key=3 part=12` gives `{"key": 3, "part": 12}`: each value is `JSON.parse`d and kept as text when that fails, so `name=Front` is a string and `name="12"` the string 12; single quotes always make text. Spaces split only outside quotes and brackets, so `ids=[1, 2]` and `values={"roughness": 0.2}` stay one value, and `values.roughness=0.2` fills a nested object. A name followed by `{` takes the rest as the JSON arguments; a line starting with `{` is a raw JSON line `{"name", "args"}`, the shape `formshot-engine dispatch` reads. `help` and `clear` are the only words the console keeps for itself; every other line goes to the engine, which answers unknown names itself.

### src/ui/console/traffic.ts, console.css · rows and source colours
- refers-to: src/ui/console/traffic.ts :: fromTraffic, fromPlugin, fromLink, SOURCES, SOURCE_LABEL; src/ui/console/console.css :: .fsh-con custom properties
- kind: decision
- logged: v0.13.0 · 2026-12-05
A traffic row reads time, source chip, client, command name with its label, and time taken, and "failed" when `ok` is false. Each source has its own colour token on `.fsh-con`: `--fsh-con-window` (the accent), `--fsh-con-script`, `--fsh-con-plugin`, `--fsh-con-link`, `--fsh-con-mcp`, set per row through `[data-source]`; the filter chips show the same dot and hide a source with `data-hide` on the root and CSS, without touching rows. plugin.state shows the state's words and reason (crashed and refused in red), plugin.log the level before warnings and errors, plugin.toast its text, plugin.panel the panel and its values in one line. Contract D names no `link.*` bus events, so `fromLink` reads what may come (`source`, `label`, `txn`, `upserts` and `deletes` as lists or counts, `ms`, `ok`, `error`) and shows any other payload as compact JSON. A traffic event with an unknown source is shown as a script.

### src/shell/settings-pages.ts · the Agents and Scripting page
- refers-to: src/shell/settings-pages.ts :: PageId, PAGES (scripting), SETTINGS (agentsHeadless, agentsMcpProfile, scriptingEnabled, consoleNote)
- kind: decision
- logged: v0.13.0 · 2026-12-05
Contract B's three service settings are rows of the one table on a new page `scripting` ("Agents and Scripting", order 76, the `link` icon) after Agent Programs: `agents.headless` (segment Allow or Refuse, default allow), `agents.mcp_profile` (select Standard, Full or Restricted, default standard) and `scripting.enabled` (toggle, default on, read at the next start), each `store: 'service'` with the dotted key, so `/api/settings` gets `{"agents.headless": "refuse"}` and so on, and search, reset, export and import cover them like every row. The keys are flat and dotted because `agents` is already the consent choice string in the service settings. The service of this base drops keys it does not know, so until the headless builder's region of `backend/app/settings.py` lands, a change is kept in `formshot.prefs` and not on the service. Three new regions: the page id, the page entry and the four rows; settings.ts needed no change.

### src/i18n/modules/console/strings.json · the console namespace
- refers-to: src/i18n/modules/console/strings.json
- kind: decision
- logged: v0.13.0 · 2026-12-05
70 English strings, sorted, no language tables yet, including the Preferences page's. Reused rather than copied: "Allow", "Full", "Outside Agents", "Starting", "Stopped" and "Window".

### src/ui/console/ · what ran
- refers-to: src/ui/console/*; src/shell/settings-pages.ts
- kind: verification
- logged: v0.13.0 · 2026-12-05
`npx tsc --noEmit` clean, `npx vite build` built. The service from this tree ran on 127.0.0.1:8345 with the base13 engine, started by a scratch launcher that also publishes JSON events from a spool folder on `app.agent.events` (the bus the scripting, plugin and link builders publish on). Headless Chrome (Playwright, `/usr/bin/google-chrome`), CPU throttled 4x, a `layout-shift` observer around each step, on a project from the Empty studio template. Ctrl+backquote opened the console at 796 by 260 px over the viewport with the line focused; shift 0. Typed: `help`; `scene.summary` (391 ms, reply shown); `camera.set focal_length_mm=85`; `selection.set {"ids": []}`; `{"name": "history.undo", "args": {}}`; `nosuch.command a=1` (the engine's "unknown command" in red); `scene.summary oops` and an unclosed quote (refused before sending); `help camera.set`; `help light.` (4 commands); Tab on `scene.summ` gave `scene.summary `; Up and Down walked the history and back to the empty draft; the history survived a reload; shift 0. Published on the bus: agent.traffic from script, plugin, link and mcp (one failed), plugin.state running and crashed with a reason, plugin.log error and warning, plugin.toast, plugin.panel, link.sync with counts and link.status; each row had its source and computed colour (script 96 165 250, plugin 192 132 252, link 45 212 191, mcp 244 114 182); shift 0. Hiding Typed and Scripts left 10 of 31 rows shown; shift 0. 700 traffic events in one burst: all shown in 3.1 s, 500 rows kept, scrolled to the bottom; shift 0. The grip drag made the console 380 px and stored it. Esc closed it. With the console stored open, its root was in the page unhidden at 260 px before `app-ready`, and no load shift came from it. View menu showed "Console Ctrl+`"; the palette found Console and Clear the Console. Preferences: the Agents and Scripting page opened from the rail (shift 0); Refuse, Restricted and switching the channel off posted `{"agents.headless":"refuse"}`, `{"agents.mcp_profile":"restricted"}` and `{"scripting.enabled":false}`, and `GET /api/settings` still answered `{"agents": "ask"}` because this base's service drops unknown keys. Console errors: only the 422 of `library.list` (no FORMSHOT_LIBRARY on this service). Not run: real traffic from the scripting channel, plugins, live links or MCP (built at the same time elsewhere), the three settings stored and read by the service, the desktop shell, light themes, other browsers.

## The FormShot icon in the window

### index.html, public/formshot-icon.png, public/splash.html, src/shell/brand.ts, settings-pages.ts · one brand image
- refers-to: index.html (the icon link, its preload, the top bar's mark); public/formshot-icon.png; public/splash.html; src/shell/brand.ts :: BRAND_IMAGE, brandMark; src/shell/settings-pages.ts :: the About block; src/shell/icons.ts
- kind: decision
- logged: v0.13.0 · 2026-12-05
The owner's icon replaces the hand-drawn hexagon mark everywhere the window shows FormShot's own mark: the favicon, the top bar (18 px), Home's brand line (26 px), About in Preferences (40 px) and the starting splash (72 px). They all use `public/formshot-icon.png`, the icon's lens without its tile (`formshot_dark_transparent_noshadow.png` at 256 px), since a tile in a tile reads poorly at 18 px; the desktop app's icon is the tile (see `src-tauri/HASHOUT_LOG.md`). `brandMark(size, label)` now gives an `img` with its width and height set and `decoding="sync"`, and the page shell preloads the picture, so the mark's box is reserved before it loads. A coloured picture no longer takes the accent colour; the `color` rules of `.fsh-mark` and `.fsh-settings-about-mark` are left as they are, harmless. Removed: `public/formshot-logo.svg` and the `logo` entry of `icons.ts`, which nothing used afterwards. Ran: `tsc --noEmit` and `vite build` pass; in headless Chrome with the CPU throttled 4 times, the top bar and Home marks were loaded at 18 and 26 px on first paint, the favicon link pointed at the new file, and layout shift was 0. Not run: the desktop app, light themes (the lens has its own dark ring and reads on light grounds in the owner's light variants).

### public/formshot-icon.png · the owner's second icon, two bottles
- refers-to: public/formshot-icon.png; ../assets/app-icon/source/formshot_dark_transparent_noshadow.png
- kind: decision
- logged: v0.15.0 · 2026-12-05
The owner's new icon replaces the aperture: a chrome flask with an iridescent edge beside a black square bottle with a chrome cap. The file keeps its name and size, so nothing in the window changes but the picture. It is made from `formshot_dark_transparent_noshadow.png`, cropped to a square 4 percent larger than the bottles' alpha bounds and centred on them, then taken to 256 px with Lanczos; the original canvas leaves half its width empty round the bottles, which would draw them 9 px wide in the 18 px top bar. Checked by drawing the file at 18, 26, 40 and 72 px on the dark and light grounds.

## Plugins in the window

### src/ui/plugins/index.ts · the Plugins menu, plugins.window and the controller
- refers-to: src/ui/plugins/index.ts :: mount (enable, installed, openPanel, hooks, syncPanels); src/modules.ts (the reserved `plugins` entry, unchanged)
- kind: decision
- logged: v0.13.0 · 2026-12-05
The reserved stub's `mount` now builds the module. A top-level `plugins` menu (order 65, between Window and Agent) holds `plugins.window` ("Plugins...", also in the palette; `{select: id}` opens it on one plugin). Everything else is built on first use and kept hidden afterwards: the window, each panel. Every action ends with a list refresh, so the window, the menus and the panels follow the service rather than a guess. Installing never turns a plugin on; the toast says so.

### src/ui/plugins/service.ts · contract E's routes, read tolerantly
- refers-to: src/ui/plugins/service.ts :: asPlugin, enablePlugin, requestOf, readLog, readPanel, installZip
- kind: decision
- logged: v0.13.0 · 2026-12-05
Written against contract E while the plugin-host builder wrote the routes, so the shapes the contract leaves open are read loosely: the consent request id of an enable reply from `request`, `consent`, `request_id`, `consent_id` (string or `{id}`); the log as a list or `{lines|log|entries}` of strings or `{level, text}`; panel values as `{values}` or the bare object; an installed id from `id` or `plugin.id`. The ZIP goes as multipart with one file part named `file` (the service's other upload routes parse multipart by hand; the host should take that name or the first file part). Unknown field kinds are dropped, unknown menus become Plugins.

### src/ui/plugins/store.ts · one store for the list, logs and panel values
- refers-to: src/ui/plugins/store.ts :: PluginStore (refresh, onState, loadLog, onLog, loadPanel, onPanel)
- kind: decision
- logged: v0.13.0 · 2026-12-05
Bus events `plugin.state`, `plugin.log`, `plugin.toast` and `plugin.panel` arrive on the window's event stream. A state event patches the entry at once and then re-reads the list (the event carries no `enabled`); refreshes coalesce, so a burst of events costs one request in flight and one after. Logs are kept only for plugins whose log was opened, capped at 500 lines (the service's own cap), each line keyed by a sequence number so the log view appends with `patchList` and never rebuilds. A restart forgets the cached log so the next look reads it fresh. `hello` and `resync` re-read the list.

### src/ui/plugins/window.ts · PluginsWindow
- refers-to: src/ui/plugins/window.ts :: PluginsWindow (paint, paintRow, paintDetail, paintItems, paintLog), stateLabel, stateTone
- kind: decision
- logged: v0.13.0 · 2026-12-05
An `EditorWindow` (the node editor's frame, as the shortcuts window uses it) with a fixed two-column body: a list of 48 px rows (mark, name and description, a 120 px state chip, the on switch) and a detail column of fixed rows (52 px head with the state line and its reason on one ellipsised line, a scrolling middle with author, description, actions, commands and panels, and a log box of at least 120 px). Every list is a keyed `patchList`; switching plugins changes text in place and swaps the log's keyed lines. The Allow... button is always laid out and only made visible (`visibility`) when the plugin needs or was refused permission, so the action row never moves. Chips: Off, On (a material pack), Starting, Running, Stopped, Crashed, Needs permission, Not allowed; the chip's title carries the reason. "Reading the plugins folder..." appears only after 300 ms (`pendingClass`).

### src/ui/plugins/permission.ts · PermissionCard instead of a modal
- refers-to: src/ui/plugins/permission.ts :: PermissionCard (ask, show, send, settle)
- kind: alternative
- logged: v0.13.0 · 2026-12-05
The first version asked in a modal `Dialog`. Against the stand-in it sat under the dock's own consent modal, which answers every `consent.asked` the service publishes, and the dock's scrim took the clicks. The prompt is now a non-modal card laid over the bottom of the detail column (over the log, so nothing moves), shown while the chosen plugin has a pending request: who, what it is allowed to do, what it adds to the menus, Don't Allow (focused) and Allow, answering `POST /api/agent/consent/{id}` with `deny` or `once` (never `always`, which would allow every outside agent). `consent.answered` and `consent.withdrawn` settle it, so an answer given in the dock closes the card and the plugin goes on as if answered here. The pending request survives choosing another plugin and closing the window.

### src/ui/plugins/commands.ts · plugin commands in the registry and the menus
- refers-to: src/ui/plugins/commands.ts :: PluginCommands (sync, register), normaliseKeys, commandId, panelCommandId
- kind: decision
- logged: v0.13.0 · 2026-12-05
Each enabled plugin registers `plugin.<id>.<command>` (label the manifest title, group the plugin name, enabled while it runs or has no code) and `plugin.<id>.panel.<panel>` for its panels, re-registered only when the plugin's name, commands or panels change. Menus: a submenu named after the plugin in Plugins (its Plugins and Material commands, then its panels), Render and Scene commands in section 8 of those menus. FormShot has no Material menu, so Material commands go to the plugin's submenu and to the part context menu (`context.part`, section 9). Keys such as `Mod+Shift+K` are rewritten to the registry's order (`Shift+Mod+K`, Ctrl and Cmd read as Mod) and bound only when no command holds the combination, so a plugin never takes a key from FormShot. Turning a plugin off disposes its commands and menu parts.

### src/ui/plugins/panels.ts · PanelWindow and the field kinds
- refers-to: src/ui/plugins/panels.ts :: PanelWindow (show, sync, paintValues, send, flush), makeField and the nine field builders, toHex, fromHex
- kind: decision
- logged: v0.13.0 · 2026-12-05
A 300 px floating panel in the overlay root (`--z-popover`), dragged by its head, placed at the right under the top bar and cascaded by 24 px per panel, its place kept for the session. All field rows are built once from the declaration with their defaults, so values arriving later only patch them: number is the shared `NumberField` (scrub, keys, typed entry), text sends 250 ms after typing stops and on change, toggle is a switch, choice a select, colour a swatch and a hex field that send the value back in the form the plugin used (a hex string, or a list of three numbers, 0 to 1 or 0 to 255), file and folder are a path field with the desktop's open panel (the Choose button is not drawn in a browser), label shows the plugin's value or the declared label, button sends `true`. Sends go out at most once per frame with one request in flight per field (the latest value waits, older ones are dropped). Incoming `plugin.panel` values never overwrite a focused field or a running scrub. While the plugin is off, starting, crashed or waiting, fields are disabled and the status line says why. A panel whose declaration changed is disposed and built again on next open.

### src/i18n/modules/plugins/strings.json · the plugins namespace
- refers-to: src/i18n/modules/plugins/strings.json
- kind: decision
- logged: v0.13.0 · 2026-12-05
99 English strings, sorted, no language tables. Generated from the module with `setup/i18n.py`'s own patterns by a scratch script, then the strings that only reach `t()` through `Dialog` and `confirmDialog` (dialog titles, Cancel, Create, Add, Remove, Don't Allow) added by hand. Plugin names, titles, labels, options and log lines are the plugin's own text and are marked `data-no-i18n`.

### src/ui/plugins/ · what ran
- refers-to: src/ui/plugins/*
- kind: verification
- logged: v0.13.0 · 2026-12-05
`npx tsc --noEmit` clean, `npx vite build` built. The real routes were being written in another worktree, so every path ran against a stand-in: a copy of this tree's service with `app/plugins/__init__.py` replaced by contract E's routes and bus events over fake processes (plugins read from `<home>/.formshot/plugins` and an examples folder, consent requests put on the real consent routes, timed state changes, logs, toasts, panel echoes), on 127.0.0.1:8347 with the base13 engine. Headless Chrome (Playwright, `/usr/bin/google-chrome`) at 1440 by 900, CPU throttled 4x, a `layout-shift` observer around each step, in a project from the Empty studio template. 28 steps, all passed, layout shift 0.00000 in each: the list of four (two examples, a material pack, a plugin with every menu and field kind); a material pack on with no prompt; a plugin with code on through the card (Allow; chip "Needs permission" meanwhile; one `once` answer); Don't Allow (chip "Not allowed", toast, then Allow... and Allow); the card kept across choosing another plugin; the log (2 lines, 40 more pushed live, 42 shown, scrolled to the end); commands from Plugins > plugin submenu, Render, Scene, the Material entry, the palette ("Next Colourway", path "Plugins > Colourways", key Alt+]) and Ctrl+Shift+K; the panel with all nine kinds (13 live sends during one scrub, last 0.98; Count by arrow key; text, toggle, choice; colour as hex text and as an rgb list from the swatch, sent back as `[1,0,0]`; file and folder paths; the button's toast); a `plugin.panel` event patching name, mode, toggle, colour, count and the label; dragging the panel; Restart; a crash (chip Crashed, reason in the state line, panel fields disabled with the reason) and Restart; closing and reopening the panel from the menu; install from a ZIP, from the template (a bad id keeps Create disabled) and from an example; Remove (confirm) and an example refusing removal with the service's message; turning a plugin off removes its submenu and disables its panel; reopening the window keeps the same row nodes. A second run with the stand-in also publishing `consent.asked`: the dock's modal and the card both showed, the answer given in the dock closed the card and the plugin ran, shift 0. Console errors in these runs: the expected 400 of the example removal and the existing 422 of `library.list` from the engine; none from this module. Not run: the real plugin host and plugin processes (the stand-in replaces them), the desktop shell (the Choose buttons through the Tauri open panel), the macOS native menu with plugin submenus, translations, light themes, Firefox and Safari.

## The render farm in the window

### src/ui/farm/index.ts · render.farm, the Render menu and the hooks
- refers-to: src/ui/farm/index.ts :: mount (pathProblem, tokenStep, hooks, openWindow), pickTokenFile; src/modules.ts (the reserved `farm` entry, unchanged)
- kind: decision
- logged: v0.14.0 · 2026-12-05
The reserved stub's `mount` now builds the module. `render.farm` ("Render Farm...", group Render, in the palette) sits in section 2 of the Render menu beside Final Render; it toggles the window, and `{open: true}` (the section's button) only opens it. The window is built on first use and kept hidden afterwards. Token import and export take a full path typed into the window; on the desktop a Choose button fills it from the Tauri open or save panel (`plugin:dialog|open`, `|save`), and in a browser that button is hidden. Removing a worker that renders now asks first (its jobs go back to the queue); one with no jobs goes at once. A batch that ends while anything watches the farm gives a toast: finished with the picture count and Open Folder, finished with failures (error), or cancelled. Open Folder reuses `POST /api/output/open` through `jobs.openFolder`.

### src/ui/farm/service.ts · the farm commands and their shapes
- refers-to: src/ui/farm/service.ts :: COMMANDS, asWorker, asBatch, readWorkers, addWorker, removeWorker, readToken, tokenAction, submitBatch, readBatches, readBatch, cancelBatch
- kind: decision
- logged: v0.14.0 · 2026-12-05
Written against contract E and fsh-farm's `dispatch.rs` before the engine commands existed. Workers are `WorkerInfo::to_json` (`address, name, version, state, cores, slots, devices, jobs, error`) and batches `BatchStatus::to_json` (`id, label, state, folder, total, done, failed, cancelled, jobs[id, name, state, worker, progress, attempts, file, error, seconds]`); unknown states read as the first of their list, and missing counts are counted from the jobs. Where contract E names no reply shape the reader accepts each likely form: `farm.workers` a list or `{workers}`; `farm.add_worker` a worker or `{worker}`; `farm.token` `{exists, fingerprint, problem}` alone or under `status` (any other field, such as `path`, is ignored; there is no field the window would show as a token); `farm.submit` a number, `{batch}`, `{id}` or `{batch: {id}}`; `farm.status {}` a list, `{batches}` or one batch; `farm.status {batch}` one batch. `farm.submit` sends only the contract's keys: `jobs`, `frames` (`A-B`) and `step` for a frame range, `folder`, `width`, `height`, `samples`, `format`; no `name`, so the dispatcher's own name template applies (the Final Render file-name template uses other variables). The engine's error message is shown after a leading `farm.<command>: ` is cut off.

### src/ui/farm/store.ts · FarmStore and polling
- refers-to: src/ui/farm/store.ts :: FarmStore (use, schedule, tick, checkAvailable, readWorkers, readBatches, readToken, setToken, putWorker, dropWorker, onEnded)
- kind: decision
- logged: v0.14.0 · 2026-12-05
One store for the workers, the batches and the token status, read only while someone uses it (`use()` counts users: the window while open, the Final Render section while that window is open, and `follow()` while a batch runs, so the end toast still comes with both closed). It polls `farm.workers` and `farm.status {}` together every second while a batch runs or a worker is connecting, else every 3 s; the token status is read once and after each token action. Listeners get a topic (`workers`, `batches`, `token`, `available`) and fire only when that topic's JSON changed, so an idle farm paints nothing. Whether the engine has a farm comes from the shared catalogue (`farm.workers` and `farm.submit`); without one the lists count as loaded and every place says so.

### src/ui/farm/window.ts · FarmWindow
- refers-to: src/ui/farm/window.ts :: FarmWindow (label, wire, add, remove, cancel, tokenRun, paintToken, paintWorkers, paintWorker, paintBatches, paintBatch, paintJob)
- kind: decision
- logged: v0.14.0 · 2026-12-05
An `EditorWindow` (as the plugins and shortcuts windows) with two fixed columns: token and workers on the left, batches on the right. Every box keeps its size: the token line has three lines reserved and its note two, the add note two, the form's status two, the lists fill the rest and scroll. Workers are 48 px rows patched by address (mark, name and address and version, a detail line with cores, slots, devices and `rendering #id` or the error, a 96 px chip, remove); batches are keyed by id with a head (name, chip, open folder, cancel), a bar with the counts, and 26 px job rows keyed by job id (name, worker, bar, percent, seconds, the error or `try n`, chip). Progress moves only the `--fsh-farm-p` variable of a bar (a `scaleX`, no layout). Chips are 96 px wide whatever the word, since a right-aligned chip that changed width registered as a layout shift in the first run. Batches are listed oldest first and a new one is scrolled into view, because putting the newest on top pushed the others down (0.023 in the first run). The token row's buttons stay laid out: Create is disabled once a token exists (with the reason in its title), Import and Export need a path, Export needs a token. Chips: worker Connecting, Ready, Rendering, Unreachable, Refused; job Queued, Sending, Rendering, Done, Failed, Cancelled; batch Running, Done, Failed, Cancelled. "Reading the workers..." appears only after 300 ms (`pendingClass`), and the empty text under it stays hidden while it shows. Typing a second address while the first is being added keeps the typed text.

### src/ui/farm/form.ts, plan.ts, actions.ts · one plan, two forms
- refers-to: src/ui/farm/form.ts :: PlanForm (paint, send, problem, addButton); src/ui/farm/plan.ts :: plan, planProblem, rangeProblem, submitArgs, planSummary, farmFolder; src/ui/farm/actions.ts :: sendPlan, blocked, follow, reasonOf
- kind: decision
- logged: v0.14.0 · 2026-12-05
The window and the Final Render section each hold a `PlanForm` over one shared plan (jobs, frame range, every nth frame; kept in `formshot.farm.plan`), so a choice made in one shows in the other. The frame and step rows are always laid out and only disabled outside Frame range. Size, samples, format and folder come from the Final Render window (`render/store`, `render/output`), the folder as Final Render resolves it (its field, else the project's `renders` folder). Refusals, in order, each a sentence in the status line with Send disabled: no farm in the engine; no farm token yet; no workers; Final Render settings still reading; no open document; a format the farm does not write (TIFF, PSD: "The farm writes PNG, JPEG or OpenEXR..."); no folder; a relative folder; a malformed or reversed range. A sent batch says "Batch n sent to the farm: m jobs." for 6 s, and the engine's refusal reads "The farm did not take the batch: reason".

### src/ui/farm/section.ts, src/ui/render/window.ts · Render on farm in Final Render
- refers-to: src/ui/farm/section.ts :: mountFarmSection; src/ui/render/window.ts :: RenderWindow constructor (one line after `mountTransport(this)`)
- kind: decision
- logged: v0.14.0 · 2026-12-05
The one region of `render/window.ts` is a single line in the constructor, `void import('../farm/section').then((m) => m.mountFarmSection(this))`, beside the movie and transport mounts. The section ("Render on farm") holds a line on the workers ("2 of 3 workers ready, 48 cores..."), the plan form with Render Farm... beside Send to Farm, and the newest batch's bar and counts, a row reserved with `visibility` until there is a batch. It uses the farm store only while the Final Render window is open.

### src/i18n/modules/farm/strings.json · the farm namespace
- refers-to: src/i18n/modules/farm/strings.json
- kind: decision
- logged: v0.14.0 · 2026-12-05
104 English strings, sorted, no language tables. Generated from the module with `setup/i18n.py`'s own patterns by a scratch script, then the four that only reach `t()` through `section`, `Segmented` and `confirmDialog` added by hand (Render on farm, Jobs, Remove worker, Remove). Addresses, worker names, job and batch names, folders and engine messages are data and marked `data-no-i18n`.

### src/ui/farm/ · what ran
- refers-to: src/ui/farm/*; src/ui/render/window.ts
- kind: verification
- logged: v0.14.0 · 2026-12-05
`npx tsc --noEmit` clean, `npx vite build` built. The engine's farm commands were being built in another worktree and are not in this base, so every path ran against a stand-in, not the engine: a Playwright route on `/api/engine/dispatch` answering only `farm.workers`, `farm.add_worker`, `farm.remove_worker`, `farm.token`, `farm.submit`, `farm.status` and `farm.cancel` with the shapes of `dispatch.rs` (timed connecting, ready, busy, unreachable and refused workers with 2 slots, jobs sending then rendering over 4 to 7 s, requeue when a worker goes, cancel, one configuration job that fails, unknown arguments refused, 250 to 450 ms per reply), and the catalogue answer given the seven names; every other command went to this tree's service on 127.0.0.1:8371 with the base13 engine. Headless Chrome (`/usr/bin/google-chrome`) at 1440 by 900, in a project from the Empty studio template, a `layout-shift` observer for the whole run and mutation observers on the lists. The same script ran unthrottled and with the CPU throttled 4x and the network at 300 ms and 400 KiB/s (load 12.7 s); 11 checks passed in each, none failed: the empty states; the refusal without a token; Create (fingerprint 9b2c41d7, Create then disabled); import of a missing file refused with the engine's sentence; a relative path refused; export and import (fingerprint 5e1f09ab); no token bytes in the DOM, sessionStorage or localStorage; a bad address refused; a worker going Connecting to Ready on the same row node; unreachable and refused workers with their sentences; removing one worker keeps the other row nodes; in Final Render, a relative folder, then TIFF refused (Send disabled), All shots sent (batch 1, 4 jobs, args `{jobs: shots, folder, width 1920, height 1080, samples 128, format png}`) and the newest-batch row; Render Farm... from the section opens the window; a reversed range refused, `1-12` every 2nd frame sent (6 jobs, `frames: "1-12", step: 2`); per-job progress changing 6 times (0, 21, 43, 68, 87 percent) on the same 6 row nodes with 0 nodes added or removed; removing a worker that renders asked first and its jobs went back to the queue; cancel (chip Cancelled, "4 of 6 done, 2 cancelled", Cancel disabled); a configurations batch with one failed job (its sentence in the row, batch Failed); the finish toasts; Open Folder on a folder that is not there gave the service's "is not a folder" toast. Layout shift from the module: 0 in both runs; the whole page logged 0.00106 at load (the Home and workspace sections, before the window opened). A run with the catalogue not given the farm names: the window, the lists, the form and the section all said "This engine has no render farm...", Add and Send disabled. With reduced motion asked for, the bars' transition was 0 s (0.25 s without). Console errors: none from this module (one 422 from an engine dispatch at load, before the farm was opened; this service has no material library). Not run: the real farm commands, dispatcher and workers (the stand-in replaces them), the desktop shell (the Choose button through the Tauri panels), translations, light themes, Firefox and Safari.

### ui/farm/index.ts, ui/farm/actions.ts · the farm form follows the open document (lead fix after the P19 QA)
- refers-to: src/ui/farm/index.ts :: mount, openWindow; src/ui/farm/actions.ts :: sendPlan
- kind: fix
- logged: v0.14.0 · 2026-12-05
The farm form read the Final Render store, which refreshes only while Final Render is open, and reloaded it only when it had never loaded. After another project was opened the form showed, and Send would have submitted, the earlier project's size, samples and folder, and a saved project read as unsaved until Final Render had been opened once. Opening Render Farm now reloads the store, document, scene and workspace changes schedule a reload while the farm window is open, and `sendPlan` reloads before it checks and submits. The form's fields are repainted in place by the store's change listener, as before. Found by the P19 QA.

### src/ui/handoff/settings.ts, src/i18n/modules/handoff · FormBlocks in Preferences > Hand-offs
- refers-to: frontend/src/ui/handoff/settings.ts :: APPS; frontend/src/i18n/modules/handoff/*.json
- kind: decision
- logged: v0.16.0 · 2026-12-08
One more row, last, so the rows above keep their places. The app name is a brand and reads the same in every language, so each full table (23) and `strings.json` gained `"FormBlocks"`; es-MX and fr-CA, which only override some strings, fall back as for the other names. `./formshot i18n check` reports every table complete.

### src/shell/settings-pages.ts, src/i18n/modules/settings · Use another projects folder
- refers-to: frontend/src/shell/settings-pages.ts :: SETTINGS (projectsFolder); frontend/src/i18n/modules/settings/*.json
- kind: decision
- logged: v0.16.1 · 2026-12-08
A text row under the Folders block, which already shows the projects folder in use, stored through `prefs.set` like the agent programs. The service checks the folder and its refusal reaches the person through the existing "Could not save the preference" toast. Not `literal`, since the label is words, not a program's name. The three strings are in `strings.json` and in all 23 full tables, with `Documents/FormShot` kept as the folder's real name on disk in every language; a script checked that every table holds exactly the module's 207 strings, since `./formshot i18n check` covers only the 44 global ones.

### src/shell/settings-pages.ts, src/ui/device-menu.ts · adaptive sampling off by default
- refers-to: frontend/src/shell/settings-pages.ts :: SETTINGS (adaptiveSampling); frontend/src/ui/device-menu.ts :: the adaptive item
- kind: fix
- logged: v0.16.2 · 2026-12-09
The default follows the engine's (now off), so the toggle and the device menu show what the viewport does: every pixel takes the samples the document asks for. A value already stored in the service's settings is kept and replayed at the next session start.

### src/ui/lightgroups · the Light Groups window
- refers-to: frontend/src/ui/lightgroups/index.ts :: LightGroupsWindow, mount; frontend/src/ui/lightgroups/lightgroups.css; frontend/src/i18n/modules/lightgroups/*.json; frontend/src/modules.ts
- kind: decision
- logged: v0.17.0 · 2026-12-09
Render > Light Groups opens an `EditorWindow` like the farm's: groups with an on box, an exposure slider (-4 to +4 stops, double-click resets) and a colour well; the lights with a group name field (empty keeps the light's own group, written as `light.group` metadata through `scene.set_metadata`); the preview; Render groups and Save picture. The pictures go into the project's `renders/lightgroups`, so an unsaved project is told to save first; Render groups uses the Final Render window's size, samples and denoise. Every change asks `lightgroup.compose` again after 150 ms and replaces only the preview's `src`, so nothing else repaints; group and light rows are rebuilt only when the list of names changes. The mix refreshes when a queue job labelled "Light group:" ends. The 19 strings are a module of their own with all 23 full tables. Tried in headless Chrome on the toy car: six groups and four lights listed, six jobs queued, the preview shown, the key light switched off, `relit.png` saved.

### src/ui/hdri · the HDRI Editor window
- refers-to: frontend/src/ui/hdri/index.ts :: HdriWindow, SLIDERS, mount; frontend/src/ui/hdri/hdri.css; frontend/src/i18n/modules/hdri/*.json; frontend/src/modules.ts
- kind: decision
- logged: v0.18.0 · 2026-12-09
Scene > HDRI Editor: seven sliders (double-click resets one), a Bake the pins box, the preview and Reset and Save as new HDRI. Every change asks `environment.edit` for a 768-wide preview after 180 ms and swaps only the image's `src`. Save writes `<project folder>/hdri/environment-<date>-<time>.hdr` with `apply`, says where it went and returns the sliders to zero without clearing that message; the preview that follows only clears an earlier error. An unsaved project is told to save first. The 16 strings have their own module with all 23 full tables. Tried in headless Chrome on the helmet demo: the preview, temperature and blur moved, saved and applied.

### src/shell/settings-pages.ts · Chat answers with
- refers-to: frontend/src/shell/settings-pages.ts :: SETTINGS (chatEngine, localModelUrl, localModel); frontend/src/i18n/modules/settings/*.json
- kind: decision
- logged: v0.20.0 · 2026-12-09
Three `prefs` rows in a Chat group on the Agents page: the engine (Claude Code or a local model), the server address and the model name, each saved through `prefs.set`, which refuses an address that is not http or https. The Chat pane itself is unchanged because the service publishes the same events for both engines. Eight strings went into the settings module and all 23 full tables (215 strings each now); the placeholders are an address and a model id, the same in every language.

### src/ui/exchange/spin.ts · the Movies section
- refers-to: frontend/src/ui/exchange/spin.ts :: Kept (video, gif, fps), SpinExport (video, gif, fps, movieLine, paint, done); frontend/src/i18n/modules/exchange/*.json
- kind: decision
- logged: v0.21.0 · 2026-12-09
Export Spin Viewer gains a Movies section between Frames and Folder: Also save one turn as an MP4 movie, Also save one turn as a looping GIF (both on by default and kept with the other choices), a frame rate (12 by default) and a line saying how long one turn lasts. Built once in the constructor; `paint` only sets values, disables and text. A transparent PNG spin unticks and disables both boxes and says why. When done, the summary adds which movies were written, and a skipped movie's reason shows as a warning. Eight strings went into the exchange module and its 25 tables. Tried in headless Chrome on the headphones demo: the section, 24 fps reading 1.5 seconds, and the transparent state.

### src/dock/ · the shared dock 2.3.1
- refers-to: src/dock/** :: (module); src/dock/MANIFEST.json; setup/agents.py :: DOCK, DOCK_VERSION; src/i18n/modules/dock/*.json
- kind: change
- logged: v0.22.0 · 2026-12-11
The dock folder is the family's module 2.3.1, copied whole with its MANIFEST.json (every hash checked). 2.3.0 adds Grok as a fifth program kind, Install buttons when the adapter gives `install`, and Claude Code as the tab the dock opens on when no tab is open and Chat was not the last one shown; 2.3.1 gives the Install buttons the adapter's `button` class too, so `fsh-btn is-sm is-primary` draws them. `DOCK_VERSION` is 2.3.1 and the recorded tab list gains `grok` (also in `agents/manifest.json`). The module's new and changed sentences (Grok, Install {program}, the installing and installed lines, the new not-installed lines and the two guide bodies naming Grok and More agents) replace the old keys in the dock namespace and its 23 translated tables; es-MX and fr-CA hold no dock overrides. The adapter does not offer Grok or `install` yet; both follow in their own commits.

### src/shell/dock-adapter.ts, settings-pages.ts, home.ts · Grok, the fifth program
- refers-to: src/shell/dock-adapter.ts :: AgentKind, FULL, GROK_SINCE, agent.grok, mount; src/shell/settings-pages.ts :: PROGRAMS, grokBin, mcpBlock; src/shell/home.ts (Agents row); src/i18n/modules/{dock,home,settings}/*.json
- kind: change
- logged: v0.22.0 · 2026-12-11
`AgentKind` is `'antigravity' | 'grok'` and `grok` is in `tabs().builtin`, opened through `agents.open` like the other programs and reported by `agents.status`. A service whose contract is below 2.3.0 has no Grok, so the adapter drops it from the tabs there (below 2.2.0 it still falls back to chat, shell and claude). Agent > Grok (`agent.grok`) sits with Codex, Cursor and Antigravity; Preferences > AI agents lists Grok under Found on this computer and has a Grok program path (`grokBin`, kept by the service). The sentences that listed four programs (the Outside agents note, the Home Agents row and the MCP address note) list five, in every table; "Opens Grok ..." is new in the dock namespace.

### src/shell/dock-adapter.ts · Install buttons and Install commands
- refers-to: src/shell/dock-adapter.ts :: install, INSTALLS, agent.install.*; src/i18n/modules/dock/*.json
- kind: change
- logged: v0.22.0 · 2026-12-11
The adapter gives the dock's optional `install(kind, {cols, rows})`, which calls `agents.install` and returns the tab record, so More agents shows Install <Program> for a missing program and Claude Code's not-installed note gets an Install button; one click opens the install tab with the command at its top, and the dock opens the program when the tab ends with it found. The palette and the Agent menu (section 25) get Install Claude Code, Install Codex, Install Cursor, Install Antigravity and Install Grok (`agent.install.<kind>`), which run `dock.install(kind)`. Their labels are translated by the dock's `Install {program}` pattern; the description is one new pattern key in the dock namespace and its 23 tables.

### src/shell/desktop-entry.ts, settings-pages.ts, main.ts · the applications menu notice and switch
- refers-to: src/shell/desktop-entry.ts (new) :: startDesktopEntry, setDesktopEntry, desktopEntry, onDesktopEntry; src/shell/settings-pages.ts :: desktopEntry row, desktopEntryBlock; src/main.ts; src/i18n/modules/settings/*.json
- kind: change
- logged: v0.22.0 · 2026-12-11
In the desktop app the window asks `desktop_entry_status` once after it is shown. When the outcome is `added` (the AppImage wrote its menu entry at this start), it shows one toast, the shell's own (`toast` with an action, 12 s): "FormShot was added to your applications menu. You can remove it now or turn this off at any time in Preferences." with Remove, which calls `desktop_entry_set(false)`. FormShot names the window Preferences, so the sentence says Preferences. Preferences > General > Startup gets "Add to the applications menu (AppImage)", a switch row (`toggleRow`) that is hidden unless `appimage` is true and writes `desktop_entry_set`; it follows the status through `onDesktopEntry`, so Remove in the toast turns it off in place. In a browser tab nothing is asked. Three strings went into the settings namespace and its 23 tables.

### src/shell/themes.ts, index.html, styles · 26 themes, FORM-DARK and the FormShot accent
- refers-to: src/shell/themes.ts :: THEMES, SAVED_ONLY, DEFAULT_THEME, DEFAULT_ACCENT, accentInk, themeLabel, currentTheme, applyTheme, setAccent; index.html (boot script); src/styles/tokens.css :: --accent; settings.css, ui/handoff/handoff.css, ui/plugins/plugins.css; src/shell/settings-pages.ts :: ACCENTS, theme def; src/i18n/locales/*.json
- kind: change
- logged: v0.22.0 · 2026-12-11
The picker offers exactly 26 themes: FormShot's own 13 (90s, Duck, the four Pro themes, Classic, Solarized Dark, the two Adwaita themes, Breeze Dark, Soft Light and Soft Dark) and 13 of the family set, mapped onto FormShot's nine tokens (bg-primary, bg-secondary, bg-tertiary, border-color, border-light, text-primary, text-secondary, text-muted, canvas-bg): FORM-DARK (new, first), Studio Dark, NodeMode Dark, Light, GitHub Dark, Midnight Blue, Forest, Sand, AMOLED Black, and the new Paper, Mist, Sage and Blossom (light). 13 are light. To make room the family's dark themes were dropped from the end of the family list (Ember, Violet Haze, Slate, Mono Ink, Deep Ocean, Rose Noir, Terminal Green, High Contrast, and the new Graphite, Dusk, Fjord, Aurora and Cocoa were not added); the eight that FormShot had stay in `SAVED_ONLY` and the boot table, so anyone who has one saved keeps it, and Preferences names it, but the picker and the Theme menu no longer list them. FORM-DARK and AMOLED Black set `data-oled`; AMOLED Black now takes the family's true-black values (surface-2 `#0d0d0d`, borders `#1f1f1f` and `#333333`), and FORM-DARK carries the values AMOLED Black had. New users (nothing saved under `nodemode_ui_settings`) get FORM-DARK, applied by the boot script before the first paint, and the accent `#6687ff` (`tokens.css` and `DEFAULT_ACCENT`, first among the accent swatches; the old orange stays offered); a saved theme or accent, `studio` included, is used exactly as saved and nothing is migrated. Text and marks drawn on the accent (the active Preferences tab, the knobs of the three switch styles, the timeline's primary button) use `--accent-contrast`, which `accentInk()` sets to black or white by contrast in `setAccent` and in the boot script; `--accent-ink` already means the accent as text colour here, so the readable-ink variable is `--accent-contrast`, which `tokens.css` already had (`#000000`, right for the default). The five new names are in `locales/` for all 23 languages.

### src/shell/ui-scale.ts, main.ts · the interface scale engine
- refers-to: src/shell/ui-scale.ts (new, the family's file) :: bootScale, syncScale, setScale, zoomIn, zoomOut, zoomReset, scaleChord; src/main.ts
- kind: change
- logged: v0.22.0 · 2026-12-11
FormShot had no interface size of its own, so nothing is carried over. `main.ts` calls `bootScale()` first, before the language and the shell load and while the window is still `shell-pending` (hidden): in a browser tab it sets the saved `formai.uiScale` as CSS `zoom` on the root, and in the desktop app it does nothing because the shell has already zoomed the web view on page load. `syncScale()` then copies the shell's saved value into local storage, so Preferences shows what the window uses.

### src/shell/settings-pages.ts, menus.ts, settings.ts · Interface size, View > Zoom In, Zoom Out, Actual Size
- refers-to: src/shell/settings-pages.ts :: uiScale, uiScaleCustom; src/shell/menus.ts :: view.zoomIn, view.zoomOut, view.zoomReset, the View menu; src/shell/settings.ts (UI_SCALE_EVENT); src/i18n/modules/{menu,settings}/*.json; docs/PREFERENCES.md
- kind: change
- logged: v0.22.0 · 2026-12-11
Preferences > Interface > Interface Size has the six presets (75, 90, 100, 110, 125 and 150%) as a segment row and Custom size, a number row from 50 to 200% in steps of 5; both are `live` rows over `formai.uiScale` (`readScale`, `setScale`), a size that is not a preset leaves no preset pressed, and the custom row is not exported. The window resyncs Preferences on `formai:ui-scale`, so a key or menu change shows at once. View gets a fourth section with Zoom In (Ctrl or Cmd with = or +), Zoom Out (with -) and Actual Size (with 0): registry commands, so the palette, the macOS menu bar and the Shortcuts editor have them, and the one key listener in `app-shell.ts` runs them; `scaleChord` from the family file is not wired, because a second key listener would break the one-listener rule. The material node editor keeps the same keys for its canvas zoom while its surface has focus: its own `keydown` handler takes them first and marks them handled, so the window listener skips them there. Eleven strings went into the menu and settings namespaces and their 23 tables.

## The suite sprint (0.24.0)

### src/ui/providers/ · Preferences, Agents, Providers (C2)
- refers-to: src/ui/providers/index.ts :: providersBlock; src/shell/settings-pages.ts :: providers row, chatEngine options
- kind: change
- logged: v0.24.0 · 2026-12-15
One block row: a Provider select (every preset and your own; choosing one makes it the one Chat uses), Name (your own only), Address (editable for your own, Ollama and LM Studio), Model with a datalist filled by List models, Key (a password field; Save key and Remove key, the saved key shown by its last four characters only), Add your own provider and Remove this provider, and the line saying where keys are kept. Every field is patched in place; a save answers the whole view and the row repaints from it. The two local model rows are gone (their values became your own provider); Chat answers with keeps its two values, the second now named The chosen provider.

### src/shell/caption.ts, index.html · the own titlebar (C4)
- refers-to: src/shell/caption.ts :: startCaption, readTitlebarSetting, setDesktopTitlebar; index.html (boot script); src/styles/topbar.css, home.css, tokens.css (--caption-w, --z-caption)
- kind: change
- logged: v0.24.0 · 2026-12-15
The boot script decides before the first paint: macOS in the desktop app gets `has-overlay-titlebar has-native-menus` always (the Menus in Window command and setting are gone, and a failed native menu build no longer brings the menu bar back into the window); Linux and Windows get `has-own-titlebar`, or `has-desktop-titlebar` when the shell said `window.__FORMSHOT_TITLEBAR = "desktop"`. With the own titlebar, `#fsh-caption` (fixed at the top right, `--z-caption` above Home) holds minimise, maximise or restore and close drawn inline, the top bar reserves `--caption-w` for it, the project name is centred, the bar's empty parts and Home's strip are drag regions (Tauri maximises on double-click), and eight edge grips call `startResizeDragging` except when maximised. Preferences > Workspace > Use the desktop's titlebar (Linux only) writes the shell's setting for the next start.

### src/ui/android/, styles/android.css · Android (C3, C4, C5)
- refers-to: src/ui/android/index.ts :: startAndroid, listenAndroidOpens, androidTabs; src/shell/dock-adapter.ts (ANDROID, ANDROID_COMMANDS); src/shell/topbar.ts (DESKTOP_ONLY); src/ui/import/desktop.ts :: listenOpens
- kind: change
- logged: v0.24.0 · 2026-12-15
`__FORM_PLATFORM__` is read in the boot script (`data-platform`, `data-form`) and again on `form-platform`. Tablets and phones get touch-sized controls and a taller bar; phones get one column (the inspector takes the width when open, the library opens over the viewport, both start closed). The top bar, menus included, scrolls sideways when narrow. On Android the dock offers Chat, a Termux tab (the agents Termux has, started through the bridge, or the setup steps and the permission button) and an Ollama tab (its address under Providers, whether it answers, and Use Ollama in Chat); the program commands, the terminal and the Claude Code button are not registered there. Files handed over by Android reach the same open path as the desktop's opened files. An anchor click with `download` goes to the device through the bridge (service URLs streamed by the app, blob contents passed in base64).

### Translations
Five new string lists, each with all 23 tables: `portal` (1), `providers` (21), `agents` (6), `titlebar` (7), `android` (24, including the setup steps and notes `Termux.kt` sends). `./formshot i18n check`: 40 lists, complete.

## Vite 8.3.8, no version change (after 0.24.0)

### package.json, package-lock.json · GHSA-p4f5-76q4-ffq7
- refers-to: package.json :: devDependencies.vite; package-lock.json; ../NOTICE.md
- kind: fix
- logged: after v0.24.0 · 2026-12-17
GHSA-p4f5-76q4-ffq7 (critical): Vite 8.3.0 to 8.3.6 lets a dev server exposed to the network run code sent to it, and `npm audit` failed CI on 8.3.5. Vite moves to 8.3.8, still an exact pin (`npm install --save-exact vite@8.3.8`); 8.3.8 is the newest 8.3 release, so the window stays on the minor it was built and checked with. The dev server was never exposed (`server.host` is false) and Vite does not ship in the app. The lockfile is npm's output; only Vite's own entry moves (rolldown was already 1.2.19). NOTICE.md names Vite 8.3.8. Checked: `npm ci`, `npm audit --audit-level=low` (0 vulnerabilities), `npm run typecheck`, `npm run build`.

## Skin and eye materials (0.25.0)

### src/ui/material/model.ts · six more slottable inputs
- refers-to: src/ui/material/model.ts :: SLOTTABLE, COLOUR_INPUTS
- kind: decision
- logged: v0.25.0 · 2026-12-20
The engine now takes texture slots on the subsurface weight, colour and radius scale and the fuzz weight, colour and roughness, so the window's list follows the engine's `MaterialInput::SLOTTABLE` in the same order. The radius scale is in `COLOUR_INPUTS` because its slot editor must hide the number range and invert rows like a colour's (it is three numbers); its colour space stays data unless the person picks one, as the engine decides. Nothing else changes in the slot editor: rows, labels and the add menu are built from the list.

### src/ui/library/data.ts, src/ui/material/{params,list,library}.ts · Skin and Eye categories
- refers-to: src/ui/library/data.ts :: CATEGORIES, TYPE_LABEL; src/ui/material/params.ts :: CATEGORY_ORDER; src/ui/material/list.ts :: CATEGORY_ORDER; src/ui/material/library.ts :: CATEGORIES
- kind: decision
- logged: v0.25.0 · 2026-12-20
The library and the type picker gain the two categories at the end, after Emissive, in the engine's order (`preset::CATEGORIES`), so no existing category moves and saved panel state (category, scroll) still points where it did. The five new type names and two category names are in the material module's tables in every language.

## Strands (0.27.0)

### src/ui/import/formats.ts, src/shell/home.ts · .abc in the import pickers
- refers-to: src/ui/import/formats.ts :: MODEL_EXTS; src/shell/home.ts :: MODEL_EXTS
- kind: decision
- logged: v0.27.0 · 2026-12-20
Alembic files of curves import as strand parts, so the import dialog and Home's drop list accept `.abc`. The raster viewport draws no strands yet (a strand mesh has no triangles); the path tracer renders them.

## Character panels and fixes (0.32.0)

### src/ui/character/{look,common}.ts, src/ui/pages/material.ts · Character look on the Material page
- refers-to: src/ui/character/look.ts :: mountLook, mountSkin, mountEye, mountMakeup; src/ui/character/common.ts :: pickInViewport, worldToLocal, hexToLinear
- kind: decision
- logged: v0.32.0 · 2026-12-21
S-formshot-003, 004, 005: skin from pigment, eye from the look and makeup had no window. They are one Material page section with three tabs (Skin, Eye, Makeup; Eye opens for eye materials), each driving its existing command through `ws.client.dispatch` so a refusal shows in the section and the material store refreshes. Skin keeps the five pigment values and dry-runs on every commit for a swatch and the scatter radius, then Apply writes. Eye offers the cornea material, the eye part (which writes the projection's uvs) and its axis, iris colour and brightness on form3d's palette, pupil, cornea size, vessels and seed, and prints the command's warnings. Makeup keeps a layer list (kind, colour, opacity, order) and the face chart's points, picked in the viewport by a one-shot viewport grab that sends `view.pick` and turns the world point into the part's mesh coordinates with the inverse of its world matrix; Esc cancels. Colours are linear sRGB, as the commands take them. Rows reuse the lighting rows and patch in place.

### src/ui/character/{index,toon,clips}.ts · Toon and Character Clip windows
- refers-to: src/ui/character/index.ts :: mountCharacter, CHARACTER_COMMANDS; src/ui/character/toon.ts :: ToonWindow, addToonHead; src/ui/character/clips.ts :: ClipWindow
- kind: decision
- logged: v0.32.0 · 2026-12-21
S-formshot-006, 008: Scene gains Add Toon Head, Toon... (head colour, height and lighting; outline width, crease angle, ink, the three edge kinds, selected parts only, draw and clear) and Character Clip... (a path or a chosen file sent as base64, `anim.clip_info`'s facts and joint tree, binding by name under a group or per joint, start, cycles, in place, the clip space). They are editor windows like the HDRI editor, registered by the workspace because they read the scene summary.

### src/ui/lighting/{lights,model,studio-add,glyphs}.ts · studio lights and flags
- refers-to: src/ui/lighting/lights.ts :: mountLights, flagText; src/ui/lighting/model.ts :: flagsOf, StudioKind; src/ui/lighting/studio-add.ts :: StudioAdd
- kind: decision
- logged: v0.32.0 · 2026-12-21
S-formshot-007: Add light lists the four studio kinds after the shapes; each opens a small form (azimuth, elevation, distance sized to the subject or given, grid for a softbox, the light a flag cuts and how far along, the selection as subject) that runs `studio.add_light`. The light list reads the summary's `tags`: studio lights show their kind (and grid) and flags join the list as rows of their own with what they cut; a flag row selects, hides and deletes the flag part.

### src/shell/home.ts, src/shell/settings-pages.ts, src/ui/console/panel.ts · three fixes
- refers-to: src/shell/home.ts :: renderTemplates; src/shell/settings-pages.ts :: foldersBlock; src/ui/console/panel.ts :: announce
- kind: fix
- logged: v0.32.0 · 2026-12-21
S-formshot-001: demo cards are built at boot, before the signing key arrives, so their thumb URL went out unsigned and got 403; the card now sets its picture after `windowKeyReady()`. S-formshot-002: the folder rows asked the health route once with a 4 s limit and said "not reachable" on any failure; they now wait up to 10 s and retry three times, 1.5 s apart, showing "Asking the service..." meanwhile (the failure did not recur on this run, so its timing cause is inferred). S-formshot-013: the console announced a command only when the catalogue says it mutates, and `anim.seek` changes the time shown, not the document; a reply whose change is not none is now announced too, so the timeline reloads and the transport bar and playhead follow the seek.

### src/ui/character/people.ts · the Characters window
- refers-to: src/ui/character/people.ts :: PeopleWindow; src/ui/character/index.ts; src/shell/menus.ts :: about; src/i18n/modules/people/
- kind: decision
- logged: v0.33.0 · 2026-12-22
One window (Scene > Characters...) both adds and changes: with a character selected in the scene its recipe, read from the summary's `character.recipe` tag, fills the controls and every committed change is one `character.update`; with none selected the controls hold the next character. Changes made while one is running are folded into the next call, so a slow build never queues ten. Controls a base cannot use are hidden (sliders, face poses, correctives, everything but clips for Ellie), rows are patched in place, and the packs a base lacks turn Add into a Download with its size. The correctives switch asks with form3d's sentence, in English in every language since it must stay word for word, and lives here instead of Preferences so that no preferences file can carry it. Poses, styles, presets and base meshes show the packs' own English names. The new tables in `src/i18n/modules/people/` were written out by a small script from one list of translations.

### src/ui/graph/window.ts, src/styles/topbar.css · nothing past the edge at 1280 by 800
- refers-to: src/ui/graph/window.ts :: fit; src/styles/topbar.css; src/ui/character/people.ts :: add
- kind: fix
- logged: v0.33.0 · 2026-12-22
An editor window kept its height when the app window shrank, so its foot was past the bottom edge; opening and resizing now fit it. The top bar needed 1374 px and cut the Render button at 1280: below 1400 px the labelled Claude Code and Chat with Claude buttons go, whose icon buttons stand beside them. The Characters window opens at the left, so the viewport stays in sight, and selects the character it adds, so the next change goes to it.

## The family's window (0.34.0)

### src/shell/themes.ts, src/shell/settings-pages.ts, index.html · the 26 and More looks
- refers-to: src/shell/themes.ts :: THEMES, FIRST_OWN_THEME; src/shell/settings-pages.ts :: themesBlock; index.html :: THEMES
- kind: change
- logged: v0.34.0 · 2026-12-21
`THEMES` starts with the family's 26 in the family's order; the 13 from `nineties` on are FormShot's own, under "More looks" in the picker. Graphite, Dusk, Fjord, Aurora and Cocoa are new, here and in the first-paint table. Removed: `SAVED_ONLY`, the list of eight themes that worked when saved but were not offered (Ember, Violet Haze, Slate, Mono Ink, Deep Ocean, Rose Noir, Terminal Green, High Contrast); they are ordinary entries of `THEMES` with the same values. No saved id changes meaning.

### src/shell/icons.ts, src/shell/topbar.ts, src/shell/settings.ts · one gear, last in the bar
- refers-to: src/shell/icons.ts :: ICONS.settings; src/shell/topbar.ts :: BUTTONS, create; src/shell/settings.ts :: markOpeners
- kind: change
- logged: v0.34.0 · 2026-12-21
`settings` is FormDeck's solid gear, in the top bar, on Home and at the head of the window. The top bar's button came before the dock buttons with the sliders icon and the title Settings; it is now last, titled Preferences as the window is. Every opener carries `data-prefs-open` and its `aria-expanded` follows the window. Removed the outline gear: `<circle cx="12" cy="12" r="2.8"/>` with a toothed path.

### src/shell/settings.ts, src/styles/settings.css · the window moves by its head
- refers-to: src/shell/settings.ts :: bindMove, moveFrame, open
- kind: change
- logged: v0.34.0 · 2026-12-21
FormTools' code. The rail, the wire and the port are children of the window, so they move with it. The offset is kept in `formshot.dialogSpots` and clamped again at every opening. The window has `tabindex="-1"`: a press on its head or a blank part used to send the focus to the page, and Escape then did nothing.

### src/shell/dock-tour.ts, src/shell/dock-adapter.ts · the dock's tour shows once
- refers-to: src/shell/dock-tour.ts :: DOCK_STORE, setDockTourSeen; src/shell/dock-adapter.ts :: firstRun, agent.guideAgain; src/shell/settings-pages.ts :: dockTour
- kind: change
- logged: v0.34.0 · 2026-12-21
The tour counts as seen when it starts, not when it ends, so closing the dock half way does not bring it back. The shared module (`src/dock/`) is untouched: it asks `firstRun` last. Home, Preferences or a dialog holds the tour back and leaves the flag unset. The closing button says Skip. Preferences, Agent Programs has "Show agent dock tour again", which starts it now when the dock is showing, else at its next opening. "Show Me Around the Agent Dock" stays as it was. The flag outlives a change of port through `../src-tauri/src/window_store.rs`.

### src/shell/home.ts, src/styles/home.css · the side panel's seam
- refers-to: src/shell/home.ts :: sidePanel, NAV_WIDTH
- kind: change
- logged: v0.34.0 · 2026-12-21
The panel starts at the family's 232 px (it was 250) and a double click on the seam goes back to it. The seam takes focus and the arrow keys (8 px, with Shift 32), Home, End and Enter; hiding and showing hand the focus to the other tab. The maker's name stands under the app's, and the agents row may wrap.

### src/ui/dropdown.ts, src/ui/dropdown.css, src/main.ts · every list is the app's own
- refers-to: src/ui/dropdown.ts :: startDropdowns, enhance; src/ui/menu-fit.ts
- kind: decision
- logged: v0.34.0 · 2026-12-21
The 53 `<select>` templates stay as they are and keep their values, events and places in the code; `startDropdowns` hides each one as it enters the page and puts a button with the same classes after it. A choice sets the select's value and sends `input` and `change` from it. The button follows the select's class, `disabled`, `hidden`, title and label, and an unseen copy of the longest entry keeps its width when the value changes. The list is a `popover="manual"` element beside the button: the browser draws it above everything, dialogs included, so it needs no z-index, while the page still counts it as inside the panel or menu that holds the select, which close on a press outside themselves. It is in the page only while open, has the menus' height cap, fade and pill, and closes on Escape, Tab, a press outside, a scroll, a resize or a blur. A browser without popovers keeps its own lists. The import sheet, where Enter imports except on a select, leaves these buttons out too.

### src/i18n/modules/family/ · the new words
- refers-to: src/i18n/modules/family/strings.json
- kind: change
- logged: v0.34.0 · 2026-12-21
Eleven strings (the tour row, More looks, Skip and the five new theme names) in 23 languages; es-MX and fr-CA differ in none.

### (checks)
- refers-to: src/ui/dropdown.ts; src/shell/settings.ts; src/shell/home.ts; src/shell/dock-adapter.ts
- kind: verification
- logged: v0.34.0 · 2026-12-21
`npm run build` passes. In headless Chrome against the service without its native engine: 39 swatches with the divider after the 26th, the seam's keys and double click, the window moved and reopened in place, 25 of 25 lists replaced, a list opened over Preferences and closed by Escape with Preferences still open, the tour once with Skip, not again, not over Home, and again from Preferences. The lists of a loaded scene were not used, because no scene can be loaded without the engine.

## Right-click in the window (0.34.1)

### src/shell/browser-menu.ts, src/main.ts, public/splash.html · the browser's menu only where text is typed
- refers-to: src/shell/browser-menu.ts (new, the family's file) :: hideBrowserMenu, keepsBrowserMenu; src/main.ts; public/splash.html
- kind: fix
- logged: v0.34.1 · 2026-12-23
The window is a web page, so a right-click on anything without a menu of its own opened the browser's menu (Back, Refresh, Save as, Print). One listener on `document`, in the bubble phase, now hides it; FormShot's own menus sit on elements below it and run first, so they are not touched. The menu stays only where text is typed: `closest("input")` alone would also keep it on sliders, checkboxes and colour swatches, so those types are named and left out. The terminal keeps it because xterm moves its text box under the pointer, so the menu there is Cut, Copy, Paste. Android is skipped: a long press selects text there and no browser menu exists. The splash page loads no module, so the line stands in its own script. `browser-menu.ts` is byte for byte the same in every Form app and is not edited here.

### (checks)
- refers-to: src/shell/browser-menu.ts; src/main.ts; public/splash.html
- kind: verification
- logged: v0.34.1 · 2026-12-23
`npm run build` passes. In headless Chrome on the built page, with a stand-in for the service's answers, Home, nine sections of Preferences, an open list, the workspace, the command palette, the File menu, the agent dock with a terminal and the splash page were right-clicked point by point: the browser's menu opened only on text fields and in the terminal, and a project's own menu on Home still opened. With the listener switched off in the same page, 59 of 96 points of the workspace opened the browser's menu. Not run: the installed app, and FormShot's own menus that need a loaded scene (library tiles, timeline keys, variants, the node editor).

## Unsaved work and autosave (0.34.2)

### shell/unsaved.ts, shell/autosave.ts · ask before replacing, save while working
- refers-to: src/shell/unsaved.ts; src/shell/autosave.ts; src/dock/; src/shell/menu.ts
- kind: change
- logged: v0.34.2 · 2026-12-25
Every window path that replaces or ends the document asks first. Autosave was a switch nothing read; it is on by default, so projects with a file are now written without Save, never one without a file or inside a history group. The Home thumbnail is not refreshed by it. Dock Quit and logout on a Mac still end without asking. The import window's own confirm was removed; its string in i18n/modules/import is unused. Dock 2.3.2.

### dock/, shell/browser-menu.ts, popups · zoom, selection and the shared dock
- refers-to: src/dock/; src/shell/browser-menu.ts, menu.ts, home.ts; src/ui/menu-fit.ts, graph/menu.ts, library/details.ts, library/drag.ts, configurator/sheet.ts
- kind: change
- logged: v0.34.2 · 2026-12-25
The dock is now 2.4.2, which replaces the 2.3.2 named above. A right click on selected text gets the system menu. Popups, the library card, its drag label and the option sheet divide window coordinates by the page zoom once; floating windows were not audited for it.

## Patina materials and shapes (0.35.0)

### src/patina · the family's window
- refers-to: src/patina/patina-window.ts :: PatinaWindow, PatinaHost, PatinaAction; src/patina/patina.css; src/patina/strings.json
- kind: decision
- logged: v0.35.0 · 2026-12-28
The same bytes in four apps. It knows no app: the host gives the overlay, a request function, `t` and the actions its buttons run; an action's `before` says why it cannot run, before anything is drawn. Everything is built once; rows, pictures and texts are patched in place, pictures are decoded before they are shown, and places that come and go keep their room. While it is open, a key pressed outside it goes to it, because a button that is switched off loses the focus to the page.

### src/ui/patina/index.ts · materials and shapes through the engine's own import
- refers-to: src/ui/patina/index.ts :: mount, toSelection, toProject, toScene; src/modules.ts
- kind: change
- logged: v0.35.0 · 2026-12-28
Two commands in the Scene menu. A material is `material.import_maps` and `material.assign` in one history group, abandoned when either fails, so it is one undo step or nothing. The module sends `document.changed` and `scene.changed` itself, since the window's own dispatches publish no event.

### src/i18n/modules/patina · the new words
- refers-to: src/i18n/modules/patina/strings.json
- kind: change
- logged: v0.35.0 · 2026-12-28
The window's texts and FormShot's own, in 25 tables. The translations are ours; no native speaker has read them.

### (checks)
- refers-to: src/patina; src/ui/patina/index.ts
- kind: verification
- logged: v0.35.0 · 2026-12-28
`npm run build` passes. In Chrome at normal speed: the refusal with nothing selected, a material on a selected part, a shape, undo. Not run: CPU and network throttling, the installed app.

## FormMaterials and own presets (0.36.0)

### src/patina/maker.ts · controls read out of the recipe
- refers-to: src/patina/maker.ts (new) :: knobsOf, coloursOf, applied, Maker; src/patina/patina-window.ts :: tuned, keep, save, rename, share, take
- kind: decision
- logged: v0.36.0 · 2026-12-29
The recipe's text stays the one truth. `knobsOf` finds lines such as `rust = 0.3  # how much rust` and makes a slider of each; `coloursOf` finds the hex colours; hue, strength, lightness, depth, width and shuffle are changes to the same text. So any recipe gets controls, also one a person wrote, and what is saved is a recipe that opens everywhere. A control redraws when it is let go, not while it moves, and one drawing waits at most: the last one wanted.

### src/patina/patina-window.ts, patina.css · a list of a thousand
- refers-to: src/patina/patina-window.ts :: filter, thumb, toShelf; src/patina/patina.css :: .pt-item, .pt-thumb
- kind: change
- logged: v0.36.0 · 2026-12-29
Shelves in a select box, search over name, line and shelf. Rows keep a fixed height with `content-visibility: auto`, and pictures load as they come into view. A small picture is the middle of the lit ball: the raking view is nearly black for dark glazes and metals.

### src/i18n/modules/materials · the words
- refers-to: src/i18n/modules/materials (new); src/i18n/modules/patina (removed)
- kind: change
- logged: v0.36.0 · 2026-12-29
One list for the window and FormShot's own texts, with FormMaterials in place of Patina and 25 new texts, in 23 languages. The translations are ours; no native speaker has read them. The presets' own names and lines are English.

### (checks)
- refers-to: src/patina; src/ui/patina/index.ts
- kind: verification
- logged: v0.36.0 · 2026-12-29
In Chrome with a software Vulkan driver: search, sliders, colours, save under a name, one of the classics recoloured and saved with its credit line, use in the project, My Presets. No layout shift while the controls redraw. Not run: CPU and network throttling, the installed app, macOS, Windows.

## 3,000 presets in the window (0.37.0)

### src/patina/patina-window.ts · shelves with their numbers
- refers-to: src/patina/patina-window.ts :: load
- kind: change
- logged: v0.37.0 · 2026-12-29
Each shelf in the select box shows how many presets it has. The list is the same plain one: rows off screen are not laid out, and their pictures are not asked for.
In Chrome with the CPU slowed four times and a software renderer: about 4 s until the window stands with 3,000 rows and nothing moves in it after that, 0.3 s or less for each letter of a search, 0.3 to 0.5 s for a shelf, no blank rows in the pictures taken while scrolling. Not run: a slowed network, the installed app, macOS, Windows.
