# Workspaces

A workspace is a named arrangement of the window: which panels are open, how wide the library and the inspector are, which inspector page shows, and whether the timeline and the agent dock are open. FormShot has five built-in workspaces and keeps the person's own ones per user. The Workspace menu (between Scene and Render) lists them, with Full View and the inspector's section order. The code is `frontend/src/ui/workspaces/`; the rationale is in `frontend/HASHOUT_LOG.md` under "Workspaces".

## Built-in workspaces

| Workspace | Library | Inspector | Page | Timeline | Dock |
| --- | --- | --- | --- | --- | --- |
| Default | open, 280 px | open, 320 px | Scene | closed | left as it is |
| Dress | open, 320 px | open, 340 px | Material | closed | left as it is |
| Lighting | closed | open, 360 px | Lighting | closed | left as it is |
| Shots | closed | open, 340 px | Shots | open | left as it is |
| Viewport Only | closed | closed | unchanged | closed | closed |

The built-ins never open the agent dock, because opening it starts a terminal; only Viewport Only closes it. A field a workspace does not name is left as it is.

## Your own workspaces

- **Save Current as Workspace...** asks for a name and stores the current layout (all seven fields, the dock included). A name that already exists asks before replacing that workspace. Up to 40 are kept.
- **Update** stores the current layout in the chosen workspace of your own (the menu names it).
- **Rename Workspace** and **Delete Workspace** list your workspaces; deleting asks first.

The chosen workspace has a check mark and is remembered across reloads; changing a panel by hand afterwards keeps it chosen, and Update stores the change. Every workspace is also a command (`workspaces.builtin.<id>`, `workspaces.user.<id>`), so the palette finds it and Preferences > Shortcuts can give it a key.

Workspaces live in `localStorage['formshot.workspaces']` and in the service's per-user settings (`/api/settings`, the `ui` map under the same key). Each copy carries a time stamp; on start the window takes the newer one and sends its own when the service's is older, so a cleared web view or a second browser gets them back.

## Full View

Full View (Tab, also in the menu) hides every panel: library, inspector with its rail, timeline and dock. Choosing it again restores exactly what it hid. Opening any panel while in Full View ends it and keeps the current panels. A reload in Full View stays in Full View.

## Keys

| Key | Command | Acts when |
| --- | --- | --- |
| Space | Inspector (`view.toggleInspector`) | focus is on the page or in the viewport, not on a control |
| M | Library (`view.toggleLibrary`) | focus is not in a text field, a dialog, a menu, the graph editor or the dock |
| Tab | Full View (`workspaces.fullView`) | as Space; otherwise Tab moves focus as usual |

None of them acts while typing, while a dialog is open, inside `#overlay-root` (menus, the node graph window, the Final Render window), in the agent dock or on Home, or when the key repeats. Space and Tab also leave buttons, rows and the timeline alone: Space presses a focused button and plays the animation when the timeline has focus, and Tab moves focus. The keys are defaults; Preferences > Shortcuts can change them.

## Inspector section order

Drag a section's header on any inspector page to move it; the other sections step aside while you drag, and Escape cancels. The order is kept per user and per page (`localStorage['formshot.sectionOrder']` and the service settings), and **Reset Section Order** in the Workspace menu puts every page back. Sections a page adds later keep their place among the moved ones. Dragging uses pointer events, not the browser's drag and drop, so the desktop web view does not take it for a file drop.
