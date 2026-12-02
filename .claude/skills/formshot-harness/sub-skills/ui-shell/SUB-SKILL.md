---
name: ui-shell
description: "Changes formshot's window: the static frame in index.html and its pre-paint script, tokens.css and the z-index scale, the registry (commands, menus, panels, inspector pages, settings pages, topbar buttons), app-shell, menus and the macOS native menu, the palette, Preferences, Home and the project library client, the workspace (viewport, library, inspector, status bar), the engine client and render loop, icons and the i18n tables. Load for any change under frontend/src."
---

# UI Shell

## Purpose

Own `frontend/` outside the viewport. The viewport itself (raster modes, picking, gizmo, the viewport engines) belongs to `sub-skills/viewport/SUB-SKILL.md`. Hands back a change with no flash, no layout shift and every string translated.

## Preconditions

State at 0.2.0: the frame, Home, the workspace, menus, Preferences and the dock build and type-check; the workspace ran in headless Chrome against a stand-in engine. Planned: the WebGPU viewport with solid, wireframe and material preview modes (0.4.0), the material library contents (0.5.0 to 0.6.0). Since then the viewport's modes landed (raster in WebGL2, the WebGPU engine optional and falling back to streamed frames), Preferences > Rendering gained the device block, Viewport quality and Adaptive sampling, and the `gpuview` i18n namespace was added beside `workspace`. Then came the modules `import` (`src/ui/import/`: the import sheet, uploads, drops, launch opens), `handoff` and `cad` (entries in `src/modules.ts`), the Material inspector page (`src/ui/pages/material.ts` over `src/ui/material/`), the graph editor window (`src/ui/graph/`), the virtual-grid library panel (`src/ui/library/`), and the namespaces `import`, `handoff`, `cad`, `material`, `graph` and `library` (with English placeholders until translated; `labels` is reserved by the stub `src/ui/labels/index.ts`).

## Procedure

1. Read `frontend/HASHOUT_LOG.md` for the module you touch.
2. Slots in `index.html` have one owner each; library, viewport and status accept only panel hosts made by `registerPanel`. Never write into another module's container.
3. Every action is a registry command. Menus, the palette, the topbar `data-cmd` buttons and shortcuts run commands; never add a keydown branch elsewhere. A menu entry for something not built yet stays a disabled row with its reason.
4. Patch in place: `patchList`, `setText`, `setAttr`, `swapMedia`. Reserve the space a later value fills.
5. Colours, spacing and stacking only from tokens; z-index only as `var(--z-*)`.
6. Icons are inline currentColor SVG in `src/shell/icons.ts`; no icon library.
7. A new string goes into the module's `src/i18n/modules/<namespace>/strings.json` and every language table, then `./formshot i18n check`.
8. Engine calls go through `src/engine/client.ts`; it never touches the DOM. Controls whose command is missing are disabled with the reason as tooltip.
9. A command id another module already registered (the workspace's `file.import`) is taken over in place through `getCommand(id)`, never registered twice (the registry throws). Home owns the `library.*` window ids, so the material library's are `preset.*`.
10. Edits that drag send live commands at most once per frame and close with `history.barrier` or a `history.begin_group`/`end_group` pair, so a drag is one undo step. Overlays (sheets, prompts, the graph window, drag hints) live in `#overlay-root` with a `--z-*` token and reserve their full size before the first paint; long lists are virtual (a fixed node pool rebound in place).
11. Read engine data through engine commands, never by unpacking the project snapshot: the Material page and the graph editor use `material.get`, the CAD module `cad.parts`. A mutating dispatch that answers `change: none` already schedules a summary refresh (one hook in `src/shell/commands.ts`), and outside edits arrive as service events; do not add per-module refresh workarounds. A value drag on a graph sends `material.set_graph {merge: true}` and ends with `history.barrier`.

## Gate

Done when `npx tsc --noEmit` and `npm run build` pass in `frontend/`, `./formshot i18n check` is clean, and the page was loaded (headless Chrome or a window) with no console errors and no layout shift where the change lives.

## Hands back

The commands, strings and files touched, and what was looked at.

## Owned resources

None bundled. Related: `sub-skills/agent-substrate/SUB-SKILL.md` § the dock, `sub-skills/verification/SUB-SKILL.md`.
