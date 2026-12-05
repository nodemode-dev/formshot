# Keyboard shortcuts

Every action in the window is a registry command, and a command may carry up to four key combinations. The Shortcuts window lets a person see every binding, find what a combination does, rebind a command with a prompt when the keys are taken, switch to a key map that suits the program they come from, and carry their key map to another computer as a JSON file. The editor is in `frontend/src/ui/shortcuts/`, the bindings in `frontend/src/shell/registry.ts`, the one key listener in `frontend/src/shell/app-shell.ts`; the rationale is in `frontend/HASHOUT_LOG.md` under "The shortcuts editor".

## Key combinations

A combination is written `Alt+Shift+Mod+K`: the modifiers in that order, then one key. `Mod` is Command on a Mac and Ctrl elsewhere, so one key map works on every computer. Keys are named by their place on the keyboard (`KeyW` is `W` on every layout), and the number row and the number pad give the same digit.

| key | written |
| --- | --- |
| letters | `A` to `Z` |
| digits | `0` to `9` |
| function keys | `F1` to `F24` |
| named keys | `Up`, `Down`, `Left`, `Right`, `Home`, `End`, `PageUp`, `PageDown`, `Enter`, `Escape`, `Tab`, `Space`, `Backspace`, `Delete`, `Insert` |
| symbols | the character: `[`, `]`, `=`, `-`, `/`, `,`, `.`, `` ` ``; a plus key is written `Mod++` |

Matching is exact. `Shift+F` never runs the command bound to `F`, and a combination that holds the modifier which is not `Mod` on this computer (Control on a Mac, the Windows or Super key elsewhere) runs nothing; the editor refuses to record it and says which key to use instead. Single keys are not taken while a text field has the focus, unless the command allows it (Undo, Save, the palette).

Key caps everywhere come from one formatter, `formatKeys` in the registry: `⌘⇧⌥` symbols on a Mac (`⇧⌘Z`), `Shift+Ctrl+Z` elsewhere. The menus, the macOS system menu, the command palette, the top bar's tooltips and the editor all read the live binding, so a change shows at once without a reload.

## The Shortcuts window

Keyboard Shortcuts... in the Edit and Help menus (the command `app.shortcuts`) opens a floating window that can be moved and resized; its place is kept for the session. Preferences > Keyboard Shortcuts holds the same editor.

- Commands are listed by group (File, Edit, View, Transform, Navigation, Scene, Render, then the others), each with its key caps. Changed commands are drawn in the accent colour, and the status line names the key map in use and how many commands differ from it.
- The search field finds a command by its name, its group or its keys.
- Find by keys: press a combination and the list shows the command it runs, or says the keys are free. Escape ends the search.
- Click a key cap, then press the new keys. Escape cancels, Backspace clears that combination. The plus button adds another combination (at most four); None adds the first.
- When the keys already run another command, a prompt asks what to do: Swap (this command takes the keys and the other command gets the combination it gave up), Replace (this command takes the keys and the other command loses them) or Cancel. Swap is greyed when nothing is given up (adding a combination). Nothing is ever moved without the prompt.
- The arrow on a row resets that command to its binding in the current key map. When that binding is now held by another command, the same prompt asks before taking it back.
- Reset All returns every command to the FormShot key map, after asking when anything was changed.

## Key maps

A key map is a set of bindings laid over the FormShot defaults; commands it does not name keep theirs, and a combination it gives away is taken from the command that held it by default. Choosing one is one step (with a question when your own changes would be lost) and Reset All goes back to FormShot. Bindings for commands this version does not have are skipped.

| key map | bindings |
| --- | --- |
| FormShot | the defaults: Q, W, E, R for the gizmo modes, F and Shift+F framing, Home resets the camera, Alt+Mod+1 to 6 the standard views |
| Number row views | Q, W, E, R for the gizmo modes, 1 front, 2 back, 3 left, 4 right, 5 top, 6 bottom, 0 resets the camera, A frames everything, F the selection |
| Modelling keys | G move, R rotate, S scale, Q universal; 1 front, 3 right, 7 top, and Mod with the same digit for back, left and bottom; full stop frames the selection, Home frames everything, Shift+C resets the camera, T and N show or hide the library and the inspector |

The key map in use is kept in `formshot.shortcuts.preset` (absent for FormShot). The presets are in `frontend/src/ui/shortcuts/presets.ts`.

## Storage

The bindings that differ from the defaults are kept in `localStorage` under `formshot.shortcuts` as `{"<command id>": ["<combination>", ...]}` (an empty list removes a default) and mirrored to the service's settings key `keys`, which keeps at most four combinations of 40 characters per command. Reset All Preferences clears both local keys.

## The key map file

Export... saves `formshot-keymap.json`; Import... reads one. The file is UTF-8 JSON:

```json
{
  "format": "formshot-keymap",
  "version": 1,
  "preset": "formshot",
  "bindings": {
    "edit.palette": ["Mod+K", "Shift+Mod+P"],
    "view.frameAll": ["Shift+F"],
    "view.toggleLibrary": []
  }
}
```

An export lists every command the editor shows, with its current combinations (an empty list for none), sorted by id, so an import of it gives back the same key map. On import each listed command takes exactly the listed combinations; commands the file does not list keep theirs, minus any combination the file gives to another command. Modifier names `Ctrl`, `Control`, `Cmd`, `Command` and `Meta` read as `Mod`, `Option` as `Alt`, in any order and case. A file whose `format` differs is refused as a whole. Entries that cannot be used are skipped and listed in a report:

- a command id this version does not have;
- a combination FormShot cannot use (an unknown modifier or key);
- a combination already given to another command earlier in the file;
- more than four combinations for one command;
- a value that is not a list.

In the browser the export is a download and the import a file chooser. The desktop app uses its webview's own save and open panels for the same two steps; FormShot has no service route that writes or reads a chosen path for this file yet.
