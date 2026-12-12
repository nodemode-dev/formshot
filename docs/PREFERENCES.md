# Preferences

Every preference FormShot keeps for a person, rather than in a project, is one row of one table: `SETTINGS` in `frontend/src/shell/settings-pages.ts`. The table drives the Preferences window (Mod+,), its search, the reset buttons, export and import, and the window commands agents and scripts read. The window is `frontend/src/shell/settings.ts`, its styles `frontend/src/styles/settings.css`; the desktop file reads and writes are two commands on the service's window-only bus (`backend/app/agent/cmd_prefs.py`). The rationale is in the HASHOUT logs.

## A row

| Field | Meaning |
| --- | --- |
| `id` | the row's name, used by `settings.get`, `settings.set`, the export file and `data-setting` in the window; never renamed once released |
| `page`, `group` | the page (`PAGES`) and the group heading the row sits under |
| `label` | the text left of the control |
| `description` | the help text shown under the label; every row has one, and search reads it |
| `control` | `toggle`, `select`, `segment`, `number`, `slider`, `text`, `command` (a toggle that runs a window command), `action` (a button), `note`, or `block` (a custom renderer such as the theme grid or the device list) |
| `def` | the default; a row with a store and a default can be reset, exported and imported |
| `store` | where the value lives (below); a row without one is not a setting (notes, actions, information blocks) |
| `key` | for service rows the field name in the service; for rows kept elsewhere in the browser the existing storage key, which `settings.get` also accepts |
| `options`, `min`, `max`, `step`, `check` | what a value may be: the choices, the range, or a test for free-form values (an accent colour, a custom CAD quality) |
| `read`, `apply` | the hooks for values kept outside the table's own storage: `read` gives the current value, `apply` puts a new one into effect at once |
| `portable: false` | kept per computer: never exported, and skipped on import (only the render device) |
| `off` | a reason the row cannot be used here; it is then disabled, never reset and never imported |

## Where values live

| Store | Kept in | Rows |
| --- | --- | --- |
| `local` | `formshot.prefs` in the browser's storage | Home at launch, Home after the last project, updates at start |
| `service` | `settings.json` in the data folder, through `POST /api/settings` | autosave, author, the Codex, Cursor, Antigravity and Grok programs |
| `render` | the `render` object of `settings.json`, sent whole; the service re-applies it when an engine session starts | render device, default samples, viewport quality, adaptive sampling, viewport denoising |
| `prefs` | `prefs.json` in the data folder, through `prefs.set` | the Claude Code program, folder and first message, the external image editor |
| `live` | the key the feature already used, read and applied by the row's hooks | the rows below |

The `live` rows keep every key a person may already have set:

| Row | Page | Key |
| --- | --- | --- |
| `theme`, `accent`, `accentIntensity` | Interface | `nodemode_ui_settings` (shared with the other Form apps) |
| `language` | Interface | `formshot.language` (the window reloads in the new language) |
| `motion` | Interface | `formshot.motion` |
| `uiScale`, `uiScaleCustom` | Interface | `formai.uiScale` (the family's interface size, 0.5 to 2); the desktop app keeps the value that counts in `ui-scale.json` in its config folder and zooms the window before the page paints. `uiScaleCustom` is not exported |
| `viewportEngine` | Viewport | `formshot.viewportEngine`, falling back to the older `formshot.gpuview`; the `?gpuview=` address parameter still wins. Used when the workspace next opens |
| `viewportMaxSide` | Viewport | `formshot.gpuview.maxSide` (64 to 8192, default 1280) |
| `viewportGuard` | Viewport | `formshot.viewportEngine.guardMs`, shown in seconds (1 to 600, default 45) |
| `navigationPreset` | Navigation | the `nav` field of `formshot.viewport`; applied through `view.navigation.<preset>` when the workspace is mounted |
| `importUpAxis`, `importStandOnFloor`, `importCenter`, `importFrame`, `importMerge` | Import | fields of `formshot.import.options`; the import sheet starts from them and remembers what is picked there |
| `cadQuality` | Import | `formshot.cad.quality`, a preset or `chord,angle` for a custom quality; the CAD Import page edits the same value |

Not in the table, on purpose: the keyboard shortcuts (their own page, with their own export), the Outside agents choice (`agents` in `settings.json`, a permission rather than a preference, changed only on its page and never imported from a file), and window state such as panel sizes, the rail's fold, dialog places and last-used counts. Pages registered by modules (Home, Hand-offs, CAD Import, Outside agents) keep their own controls; search covers them by title, keywords and text.

## The window

- A help text under every label, in space the row always has.
- Search at the top (Mod+F to focus, Escape to clear; Escape with an empty field closes the window). Every word typed must appear in a row's page, group, label, help or id, in English or the window's language. Rows, groups, pages and their tabs that do not match are hidden by flags; the window keeps its size and the tab rail its height. Matches are marked with the CSS highlight registry where the webview has it.
- A reset button at the end of each row whose value differs from its default, in a column every row reserves, and Reset Page in each page head (after a confirmation). Reset All Preferences on General clears every FormShot key in the browser and reloads.
- Changes apply as they are made; service rows are saved in the background, and a failed save says so and keeps the value.

## Export and import

Export Preferences (General, or the palette) writes one UTF-8 JSON file, `formshot-preferences.json` by default:

```json
{
  "format": "formshot.preferences",
  "version": 1,
  "app": "FormShot",
  "appVersion": "0.23.0",
  "exported": "2026-12-05T12:00:00.000Z",
  "values": { "theme": "studio", "viewportQuality": "sharp", "importMerge": true }
}
```

`values` holds every row with a store and a default that is usable here and not kept per computer. In a browser the file is downloaded; in the desktop app the native save panel picks the path and `prefs.write_file` writes it.

Import Preferences reads such a file (a file input in a browser; the native open panel and `prefs.read_file` on the desktop). A file whose `format` differs, whose `version` is not a whole number, or whose `values` is not an object is refused; a newer `version` is refused with its number. Each key is checked on its own: unknown keys, rows kept per computer, rows not usable here and values outside the row's type, choices or range are skipped and listed with the reason. The rest are applied together and saved in one request per store. A language change is applied last, when the report is closed, because the window reloads.

`prefs.write_file {path, text}` and `prefs.read_file {path}` accept only absolute `.json` paths and files up to 1 MB. Like every `prefs.*` command they are on the service's window bus and are never offered over MCP.

## Commands

| Command | Does |
| --- | --- |
| `app.settings {page?}` | opens Preferences, at a page if given |
| `settings.get {key?}` | one value by row id or storage key; without a key, every value |
| `settings.set {key, value}` | sets a value as the window would, applying it at once; answers the value kept |
| `settings.list` | the table: id, page and its title, group, label, help, type (`boolean`, `number`, `choice`, `text`), control, default, current value, store, key, options, range, whether it is exported, and the reason it is off |
| `settings.export`, `settings.import` | the two dialogs |

All five are window commands (the palette shows the two dialogs only). A change made through them emits `ui.settings.changed {id, value}`.

## Adding a preference

Add one row to `SETTINGS` with a label, a help text, a default and a store. A value the feature already keeps somewhere gets `store: 'live'`, its existing `key`, and `read` and `apply` hooks that use that key, so nothing a person already set is lost. Put the English strings into `frontend/src/i18n/modules/settings/strings.json`.
