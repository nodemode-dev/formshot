# Presentation mode

Presentation mode shows the product the way a client should see it: the picture alone on black, path traced, with a slim strip to step through the shots and switch configurations, and nothing of the editor around it. It is the last step of the workflow, beside rendering and exchange: open the document, press F5, walk the client through the shots and options, press Esc, and the document is exactly as it was. The code is `frontend/src/ui/present/` (no engine code; it uses the commands described in `SHOTS.md`, `CONFIGURATOR.md` and `ANIMATION.md`); the rationale is in `frontend/HASHOUT_LOG.md` under Presentation mode.

## Entering and leaving

View > Presentation (F5, also in the command palette) starts it when a document is open and Home is not shown. Esc, the strip's close button or F5 again leaves it.

While presenting:

- The top bar, library, inspector, status bar, agent dock, timeline and the viewport's islands and chips are hidden, and so are other overlays (open sheets and menus). Nothing is removed or rebuilt: the regions keep their place in the window grid and are only hidden.
- The viewport covers the window on a black surround. The picture keeps the render's aspect (Final Render's width over height) and is letterboxed: as wide as the window when the window is taller than the picture, as tall when it is wider.
- The shading is Rendered (the path tracer). The shading in use before comes back on leaving.
- Composition guides, the gizmo, the selection outline and any raster preview are hidden, so only the traced picture shows. Until the first traced pass of a view arrives the picture is black.
- The selection is cleared for the presentation and put back on leaving.
- Other window shortcuts are held back, so a stray Ctrl+S or Delete does nothing. Orbiting with the mouse still works.

Entering changes the layout in one step: the frame is sized from the viewport's own size in CSS at the same moment the chrome is hidden, so no frame shows the picture at its old size in the new layout. Leaving does the same in reverse.

## The strip

A strip of controls sits over the bottom of the picture (it overlays the picture and takes no space from it):

| Part | What it does | Keys |
| --- | --- | --- |
| Previous and next | Show the previous or next shot, in the Shots page's order; from the last shot, next goes back to the first. | Left and Right, Page Up and Page Down |
| Shot chips | One chip per shot; the shot shown is marked. Clicking a chip shows that shot. | |
| Option chips | For each configurator option, its name and one chip per choice; the choice in force is marked. Clicking a chip chooses it as `config.select` does, so options the rules now forbid move as on the Configurator page. A choice that moves other options says so in its tooltip. | |
| Play and pause | Plays or pauses the timeline (the timeline's own Play Animation). Shown only when the document has an animation or turntable when the presentation starts. | |
| Full screen | Turns full screen on or off. | F11 |
| Close | Leaves the presentation. | Esc |

When the document is first presented, the shot whose state the document matches is marked; when none matches, none is marked and next starts at the first shot. A part of the strip with nothing in it (no shots, no options, no animation) is not shown.

The strip and the cursor fade out after two seconds without pointer movement and come back when the pointer moves, a button is pressed or the wheel turns. A shortcut that changes the shot also brings the strip back. The strip stays while the pointer is over it.

## Full screen

F11 or the strip's button. In a browser the page's root element goes full screen (the strip is outside the app element, so the whole page must be full screen for it to show); the browser's own Esc leaves full screen first, and a second Esc leaves the presentation. In the desktop app the Tauri window is set to full screen; if that is refused (see below) the page's full screen is used instead. Leaving the presentation turns full screen off again unless it was on before.

The desktop app's main window needs the permission `core:window:allow-set-fullscreen` in `src-tauri/capabilities/engine-page.json` for the window route; without it the page's full screen is used.

## The document is not changed

Applying a shot (`shot.apply`) and choosing a configuration (`config.select`) are undoable document edits, and there is no view-only way to show a shot or a configuration in the viewport. So the presentation groups its changes and throws the group away:

1. On entering it reads `scene.summary` (selection, the history's group depth, the render size) and `anim.status` (the time shown), then sends `history.begin_group {"label": "Presentation"}` and, when something is selected, `selection.clear`.
2. Every shot, every choice and every orbit while presenting is a step inside that group. Undo and redo are refused by the engine while the group is open.
3. On leaving it pauses playback, reads the group depth, selection and time again, sends `history.abandon_group` until the depth is back to what it was, and in parallel puts the selection back with `selection.set` (or `selection.clear`) and the shown time back with `anim.seek` when playing moved it.

`history.abandon_group` restores every step of the group and adds nothing to the history: the undo list, the redo list and their labels are those from before, the dirty flag is the same, and the camera, the materials, the visibility, the active configuration and every other part of the document are exactly as they were. Only the document's change counter moves, so the viewport renders once more.

The strip reads `shot.list` and `config.get` on entering and after each step, so the marks follow what the engine did (for example options moved by a rule).

## Known limits

- An agent's change made while presenting lands inside the presentation's group and is thrown away on leaving.
- Closing or reloading the window while presenting leaves the group open in the engine session, with its steps applied, until the document is closed or the session ends; undo is refused meanwhile.
- The play button reflects the timeline's state when the presentation starts; an animation added while presenting does not show it.
- Leaving waits for the engine (a read, then the group and the selection), with the strip hidden at once; on a busy engine this is visible.

## Commands in the window

| Id | Label | Keys |
| --- | --- | --- |
| `view.presentation` | Presentation | F5 |
| `present.exit` | Leave Presentation | Esc |
| `present.next`, `present.previous` | Next Shot, Previous Shot | Right and Page Down, Left and Page Up |
| `present.shot` | Show Shot (`{id}`) | |
| `present.choose` | Show Configuration (`{option, choice}`) | |
| `present.fullscreen` | Full Screen | F11 |

All but `view.presentation` are enabled only while presenting and are left out of the command palette. They are window commands, not engine commands, so they are not MCP tools.
