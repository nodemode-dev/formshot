# Editors

The windows where you change how FormShot's material graphs, UV layouts, labels, preferences, keys and layout work, and the mode for showing the result. Each section here says what the editor is for; the full description is the document named in it, in the repository.

## The node editor

**Edit graph** on the Material page opens a window, which can be moved and resized, where a material's graph is built: nodes, the wires between them and the material output they drive. Add nodes with Tab or Shift+A at the pointer, from the browser on the left (search reaches operations inside nodes, so "rings" finds the wave node set to rings), or by letting go of a wire on empty canvas, which offers only the nodes that can connect there. A node dropped onto a wire is inserted into it. Six setups (tiled texture, noise into a ramp, fine bumps, roughness variation, cells with dark edges, two colours by checker) add several linked nodes in one step, and you can save your own from a selection. Tidy lays the graph out, and a live preview shows the material on a ball under the studio or the scene's light. Every finished gesture is one undo step. See `docs/GRAPH-EDITOR.md`.

## The UV editor

**View > UV Editor...** opens a floating window on the selected part. It unwraps, relaxes, packs and arranges the UV sets of the part's mesh, shows seams, stretch and texel density in millimetres, lets you move, scale and turn charts, mark seams to cut, add, copy and remove UV sets, and exports the layout as SVG or PNG. A mesh shared by several parts changes for all of them, and the window says so. Every change is one undo step. See `docs/UV-EDITOR.md`.

## Labels

A label is an image printed on the parts that wear a material. Select one in the Labels section of the Material page and its footprint appears on the part in the viewport: drag inside it to slide it over the surface, a corner to scale it, the round handle to turn it, Ctrl (Command on a Mac) to snap, Escape to put it back. Dropping an image file onto a part prints it there as a label. One drag is one undo step. See `docs/LABELS.md`.

## Preferences

Preferences (Ctrl or Command+comma) are built from one table, so every setting has a help text, a default and a reset button; search at the top finds a setting by what it does, Reset Page and Reset All Preferences go back to defaults, and Export Preferences and Import Preferences carry your settings to another computer as one file. See `docs/PREFERENCES.md`.

## Keyboard shortcuts

Keyboard Shortcuts... in the Edit and Help menus lists every command with its keys. Search by name or press a combination to see what it runs, click a key cap to rebind it (a prompt asks before keys already in use move), switch to a key map that suits the program you come from, and export or import your key map as a file. See `docs/SHORTCUTS.md`.

## Workspaces

The Workspace menu arranges the window: five built-in workspaces (Default, Dress, Lighting, Shots and Viewport Only), your own saved ones, Full View (Tab) to hide every panel and bring them back, and a Reset Section Order for the inspector, whose sections you can drag into the order you like. Space shows or hides the inspector and M the library. See `docs/WORKSPACES.md`.

## Presentation mode

**View > Presentation** (F5) shows the path-traced picture alone on black with a slim strip to step through the shots and switch the configurator's options, for showing a client. Esc leaves it, and the document is exactly as it was: nothing you did while presenting is kept or undoable. See `docs/PRESENTATION.md`.

Related: [Materials](Materials) for the graph and labels as data, [Viewport](Viewport) for how a drag in the viewport is taken, and [Library](Library) for presets.
