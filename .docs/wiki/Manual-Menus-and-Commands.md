# Manual: Menus and commands

Every menu FormShot v0.24.0 shows, with its shortcuts. Mod means Cmd on a Mac and Ctrl elsewhere. Every item is a command: Edit > Command Palette (Mod+K or Shift+Mod+P) finds any of them by name, and Edit > Keyboard Shortcuts... changes their keys (see [Manual: Shortcuts](Manual-Shortcuts)).

A few menu entries are reserved for later and appear greyed with the note "Not built yet: this arrives in a later FormShot version". This page marks them **(greyed)** and says where the same job is done today.

## File

| Item | Shortcut | What it does |
| --- | --- | --- |
| New Project | Mod+N | An empty studio |
| Open... | Mod+O | Opens a `.fshot` project |
| Open Recent | | Recent projects |
| Save | Mod+S | Saves the project |
| Save As... **(greyed)** | Shift+Mod+S | Use Home's project menu (Duplicate) for a copy |
| Import Model... | Mod+I | glTF/GLB, OBJ, STL, PLY, 3MF, FBX, USD, Rhino 3DM or IFC; the import sheet sets the up axis, floor, centring and grouping |
| Import CAD (STEP, IGES)... | | Reads STEP and IGES through FormCAD's kernel worker (a separate download) |
| Export Scene... | | Writes GLB, OBJ, STL, PLY, usda, usdc or USDZ, baking materials where needed |
| Reimport, Recent Imports | | Reads a changed model again, keeping your materials |
| CAD Import Settings... | | Tessellation quality for STEP and IGES |
| Import Material... | | A MaterialX document or a PBR texture set |
| Open a Hand-off... | | A model sent from FormSculpt, FormSurface, FormCAD or FormBlocks |
| Export Web Configurator..., Export Spin Viewer... | | A folder a customer opens in a browser |
| Home | | Recent projects, templates and Trash |
| Close Project | | Back to Home |
| Exit | | Windows and Linux desktop app |

## Edit

| Item | Shortcut |
| --- | --- |
| Undo | Mod+Z |
| Redo | Shift+Mod+Z or Mod+Y |
| Cut, Copy, Paste, Select All | Mod+X, Mod+C, Mod+V, Mod+A |
| Duplicate **(greyed)**, Delete **(greyed)** | Mod+D, Delete |
| Command Palette | Mod+K or Shift+Mod+P |
| Keyboard Shortcuts... | |
| Preferences... | Mod+, |

## View

| Item | Shortcut |
| --- | --- |
| Library, Inspector | Show or hide the side panels |
| Show Agent Dock or Hide Agent Dock | Mod+J |
| Terminal, New Terminal | |
| Frame Selection | F |
| Frame All | Shift+F |
| Reset Camera | Home |
| Standard Views: Front, Back, Left, Right, Top, Bottom | Alt+Mod+1 to Alt+Mod+6 |
| Viewport Mode: Rendered, Material Preview, Solid, Wireframe | |
| Composition Guides: Rule of Thirds (O), Centre Lines, Safe Frame | |
| Navigation: Left-drag orbit, or Middle-drag orbit, Shift pans | |
| Timeline | |
| Console | Mod+` |
| Save Viewport Image | P |
| UV Editor... | |
| Presentation | F5 (Right or PageDown next shot, Left or PageUp previous, F11 full screen, Escape leaves) |
| Zoom In, Zoom Out, Actual Size | The interface size |

## Scene

| Item | Shortcut |
| --- | --- |
| Add Light (Area Light, Point Light, Spot Light, Sun) **(greyed)** | Add lights on the Lighting page |
| Add Camera **(greyed)** | Add cameras on the Camera page |
| Environment... **(greyed)**, Studio Presets... **(greyed)** | Use the Environment and Lighting pages |
| Group Selection **(greyed)**, Save Snapshot **(greyed)** | Mod+G |
| HDRI Editor... | Exposure, temperature, tint, saturation, contrast, blur and rotation of the environment image |
| Material Templates... | Rules that dress an imported model automatically |
| Re-tessellate CAD Parts... | Finer or coarser meshes for parts read from STEP or IGES |
| Transform: Universal, Move, Rotate, Scale; Use Local Axes or Use World Axes | Q, W, E, R |

## Render

| Item | Shortcut |
| --- | --- |
| Start Render, Stop Render | |
| Pause Render or Resume Render | Shift+P |
| Render Region | |
| Save Image... **(greyed)**, Turntable... **(greyed)** | Use Final Render... and Add Turntable on the Timeline |
| Final Render..., Render Queue..., Output Size... | The Final Render window, the queue, the picture size |
| Light Groups... | Lights grouped for separate passes |
| Render Animation..., Motion Blur | Frame sequences and movies through ffmpeg |
| Render Farm... | Workers on other machines; see [Render Farm](Render-Farm) |

## Workspace

Default, Dress, Lighting, Shots and Viewport Only arrange the panels for a job. Your own workspaces follow them. Save Current as Workspace..., Update Workspace (Update and its name when one of yours is active), Rename Workspace, Delete Workspace, Full View (Tab) and Reset Section Order.

## Window

Theme, a list of every theme **(greyed in this version)**: choose the theme in Preferences > Interface.

## Agent

Claude Code (Shift+Mod+J), Chat with Claude (Alt+Mod+J), Codex, OpenCode, Grok Build, Cursor, Antigravity, Ollama, Show Me Around the Agent Dock, and Outside Agents.... See [Manual: Assistant and agents](Manual-Assistant-and-Agents).

## Plugins

Plugins... opens the Plugins window; each enabled plugin with commands adds its own submenu here.

## Help

Keyboard Shortcuts..., Check for Updates... (desktop app) and About **(greyed)**. On a Mac, About FormShot and Preferences... are in the FormShot application menu; elsewhere Preferences > About shows the version, updates and the third-party notices.

## Right-click menus

Parts in the scene tree and the viewport have a context menu (Re-tessellate CAD Parts... for CAD parts among others). Library tiles have Apply to Selected Parts, Apply to Their Groups, Apply to Every Part with the Same Material, Favorite, Details and Remove from Library.

## The inspector pages

The inspector on the right has the pages Scene, Material, Environment, Lighting, Camera, Image, Shots and Configurator. Each is described in its chapter: [Materials](Materials), [Lighting](Lighting), [Camera](Camera), [Image](Image), and `docs/SHOTS.md` and `docs/CONFIGURATOR.md` for shots and configurations.

## Related

[User manual](User-Manual) · [Manual: Shortcuts](Manual-Shortcuts) · [Manual: Preferences](Manual-Preferences)
