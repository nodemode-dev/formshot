# Manual: Shortcuts

FormShot's keyboard shortcuts, how to change them, and the key maps for people coming from other programs. Mod is Cmd on a Mac and Ctrl elsewhere. The full reference is `docs/SHORTCUTS.md`.

## The default keys

| Keys | Does |
| --- | --- |
| Mod+N, Mod+O, Mod+S | New project, open, save |
| Mod+I | Import a model |
| Mod+Z, Shift+Mod+Z or Mod+Y | Undo, redo |
| Mod+K or Shift+Mod+P | Command palette |
| Mod+, | Preferences |
| F, Shift+F | Frame the selection, frame everything |
| Home | Reset the camera |
| Alt+Mod+1 to Alt+Mod+6 | Front, back, left, right, top, bottom view |
| Q, W, E, R | Universal, move, rotate, scale gizmo |
| O | Rule of thirds guide |
| P | Save the viewport image |
| Shift+P | Pause or resume the viewport render |
| Tab | Full view (hide the panels) |
| F5 | Presentation; Right or PageDown for the next shot, Left or PageUp for the previous, Escape to leave |
| F11 | Full screen |
| Mod+J | Show or hide the agent dock |
| Shift+Mod+J, Alt+Mod+J | Claude Code, Chat with Claude |
| Mod+` | Console |

Single keys do nothing while you type in a text field, except the commands that allow it (Undo, Save, the palette).

## Changing a shortcut

Open Edit > Keyboard Shortcuts... (or Preferences > Keyboard Shortcuts). Commands are listed by group with their keys; changed ones show in the accent colour.

1. Find the command with the search field, or press keys in Find by keys to see what they run.
2. Click its key cap and press the new keys. Escape cancels; Backspace clears that combination. The plus button adds another (up to four).
3. If the keys already run another command, choose Swap, Replace or Cancel. Nothing moves without asking.
4. The arrow on a row resets that command; Reset All resets everything.

Export... saves your key map as formshot-keymap.json and Import... reads one, so you can carry your keys to another computer.

## Key maps

| Key map | What changes |
| --- | --- |
| FormShot | The defaults above |
| Number row views | 1 front, 2 back, 3 left, 4 right, 5 top, 6 bottom, 0 resets the camera, A frames everything, F the selection |
| Modelling keys | G move, R rotate, S scale, Q universal; 1 front, 3 right, 7 top (Mod with the same digit for back, left and bottom); full stop frames the selection, Home frames everything, Shift+C resets the camera, T and N show or hide the library and the inspector |

## Mouse

Preferences > Navigation > Mouse navigation picks Left-drag orbit or Middle-drag orbit, Shift pans (also View > Navigation). The wheel zooms.

## Related

[User manual](User-Manual) · [Manual: Menus and commands](Manual-Menus-and-Commands)
