# FormShot plugins

Six folders, each a complete plugin: `plugin.json` and, where it has code, `plugin.py`. The format and the Python API are described in [`docs/PLUGINS.md`](../docs/PLUGINS.md).

| Folder | Kind | What it does |
| --- | --- | --- |
| `template` | code | One command, one panel with a field of each simple kind and one event handler; copy it to start a plugin |
| `anodised-metals` | materials only | Twelve dyed anodised aluminium presets for the library, no code and no prompt when enabled |
| `colourways` | code | A panel that cycles the selected parts through five colour sets of library materials, one batch and one undo step each |
| `render-cameras` | code | Renders one picture per saved camera into a folder, by default the agent output folder |
| `auto-materials` | code | Dresses parts from words in their names, material names and a metadata value, in English, German, French, Spanish and Japanese |
| `mood-grades` | code | One-click image grades with a strength slider, each a single image command |

Install one from the Plugins window, or copy its folder to `<home>/.formshot/plugins/`. A plugin with code asks for your permission when you enable it.

To write your own, copy `template` under a new id (the Plugins window can do this for you), edit `plugin.json` and `plugin.py`, and enable it. A plugin talks to FormShot through `p.client`, which runs any command of the engine catalogue (`formshot-engine catalogue` lists them with their arguments).
