# The configurator

The configurator describes a product the way a customer chooses it: a list of options (colour, trim, accessories), each with choices, and rules that keep combinations valid. Choosing a choice changes the scene; listing the configurator gives every valid combination; one command queues a render of each. The data and the document commands are in `native/crates/fsh-scene/src/configurator.rs` and `configurator/`, the listing and rendering commands in `native/crates/fsh-commands/src/ext/configurator.rs`.

## Options, choices and actions

An option has an id, a name, its choices in display order, the choice selected last and, optionally, a default choice. The choice in force is the selected one, else the default, else the first. A choice has an id, a name and a list of actions, run in order when the choice is made:

| Action | Fields | What it does |
| --- | --- | --- |
| `material` | `material` (a material key, or null for the default material), `nodes` | puts the material on every part under the nodes |
| `show` | `nodes` | shows the nodes |
| `hide` | `nodes` | hides the nodes |
| `variant` | `set`, `variant` | makes the variant the active one of its variant set |
| `model_set` | `model_set` | shows the model set and hides the other model sets' nodes |
| `shot` | `shot` | applies the shot (camera, look, lighting and the rest the shot keeps) |

Material, show and hide actions ignore node locks: a configuration is a deliberate change. The variant, model set and shot actions use the material variants, model sets and shots of the same document (see `SHOTS.md`); in a build where those are not connected yet, choosing such a choice fails with a plain message and `config.check` lists it as `action_unavailable`.

Ids are short strings of letters, digits, `_`, `-` and `.`, at most 64 characters. Option and rule ids are unique in the configurator, choice ids within their option. When a command is not given an id it makes one from a prefix and the lowest free number (`option1`, `choice2`, `rule1`); an id never changes, names are free to change.

## Rules

A rule reads "while option X is on choice A, option Y requires one of choices B" (kind `requires`) or "... excludes choices B" (kind `excludes`). A configuration (one choice per option that has choices) is valid when it keeps every rule. Rules link two different options; a rule naming a missing option or choice is ignored by the search and reported by `config.check`.

Example: a green body only comes without a handle.

```json
{"name": "config.add_rule", "args": {"option": "colour", "choice": "green", "target": "parts", "choices": ["plain", "stand"]}}
```

## Commands

Document commands (undoable, journaled, in the catalogue with their argument schemas):

| Command | Arguments | Effect |
| --- | --- | --- |
| `config.add_option` | `id?`, `name?`, `index?`, `choices?`, `default?` | adds an option, optionally with its first choices |
| `config.set_option` | `option`, `name?`, `default?` | renames it or changes its default (null clears it) |
| `config.remove_option` | `option` | removes it with its choices and every rule naming it |
| `config.move_option` | `option`, `index` | moves it in the list |
| `config.add_choice` | `option`, `id?`, `name?`, `index?`, `actions?` | adds a choice |
| `config.set_choice` | `option`, `choice`, `name?`, `actions?` | renames it or replaces its actions |
| `config.remove_choice` | `option`, `choice` | removes it; rules it triggers go, it leaves rules' choice lists, and a rule left with no choices goes |
| `config.move_choice` | `option`, `choice`, `index` | moves it within its option |
| `config.add_rule` | `id?`, `kind`, `option`, `choice`, `target`, `choices` | adds a rule |
| `config.remove_rule` | `rule` | removes a rule |
| `config.select` | `option`, `choice` | makes the choice and runs its actions; see below |
| `config.apply` | `selection` (choice id per option id) | sets a whole configuration and runs every option's actions |

None of the editing commands change the scene. `config.select` keeps the chosen choice fixed and looks for the valid configuration nearest the current one: each other option keeps its choice when the rules allow, and an option a rule now forbids moves to its first allowed choice. The chosen choice's actions run, then those of every option that moved, and the whole change undoes as one step. When no valid configuration has that choice, the command fails and nothing changes. `config.apply` does the same with several fixed choices (options it leaves out keep theirs where the rules allow) and then runs the actions of every option in option order, so the scene shows exactly that configuration; where two options touch the same part, the later option wins.

Engine commands (read only, except that `config.render_all` adds render jobs):

| Command | Answer |
| --- | --- |
| `config.get` | the options with their choices, actions and the choice in force, for each choice whether it keeps every rule with the other options as they are (`allowed`, for greying out choices; selecting one that is not moves other options), the rules, and the current configuration's name and validity |
| `config.check` | `ok` and the problems: `duplicate_id` (from a hand-edited file), `option_empty`, `missing_choice`, `rule_missing_option`, `rule_missing_choice`, `rule_same_option`, `rule_empty`, `no_configuration`, `option_impossible` (no choice keeps every rule), `never_chosen` (no valid configuration uses the choice), `not_checked` (too many combinations), `selection_invalid`, `action_missing` and `action_unavailable` |
| `config.list {limit?}` | every valid configuration in option and choice order, up to `limit` (default 100, at most 10000), each with its name, its `selection` (ready for `config.apply`) and whether it is the current one; `total` counts them all and `more` the ones left out |
| `config.render_all {limit?, ...}` | queues one render per valid configuration (up to `limit`) |

A configuration's name joins "<option name> <choice name>" for each option with " - ", for example `Colour Green - Parts Stand`.

The search walks the options in order and drops a branch as soon as two chosen options break a rule, so products with many options and few rules list quickly. It stops after four million tried choices; `complete` is then false and the count is a lower bound.

## The Configurator page

The Configurator page of the inspector shows the options as sections of chips, the rules as sentences and a footer to render. It re-reads the configurator whenever the document changes (undo, an agent, the Shots page or this page), so it always matches the scene.

**Choosing.** Each option is a row of chips, one per choice, with the choice in force marked. Click a chip, or move with the arrow keys, to make that choice; the page runs `config.select`, one undo step. A choice that no valid configuration can use (the `never_chosen` problem) is disabled, and its tooltip gives the reason. A choice that the current configuration does not allow stays clickable and is drawn dashed; its tooltip names the rules and says that choosing it moves other options. After such a click the status line says what moved ("Green moved Parts to Plain to keep the rules.") and the moved options carry a badge until they hold a different choice again, for example after Undo.

**Editing.** The Edit options toggle in the page head turns on editing: rename an option, move it up or down, remove it, add an option, and add a choice to it. Each of those is the command of the same name in the table above. Rules are sentences ("When Colour is Green, Parts must be Plain or Stand"; "cannot be" for an exclusion), removed in edit mode, and added with a form: when [option] is [choice], [option] must be or cannot be [choices]. Problems that `config.check` finds are listed under the option or rule they belong to, and the chips they name are outlined.

**The choice sheet.** Opening a choice shows a sheet beside the inspector, so the scene and its selection stay usable. It holds the choice's name, Move earlier and later, whether it is the option's default, its own problems and its actions in order. The actions it can add are a variant (a set and a variant), a model set, a shot (with Show in Shots), show nodes, hide nodes, and material on parts. For the node actions use the selection fills in the nodes from the scene; the material comes from the document's materials or the default material. Actions can be moved earlier or removed, and a name that no longer exists is shown as "Missing: <id>". Save sends one `config.set_choice`, so it is one undo step; Cancel changes nothing.

**The footer.** It counts the valid configurations ("8 valid configurations", or "At least 8" when the search was capped), keeps the file name template (it must hold `{config}`; the default is `{project}_{config}_{pass}`) and has the button Render all configurations and a button that opens Final Render.

## Rendering every configuration

`config.render_all` takes every argument of `render.queue_add` (folder, name template, format and its options, size, samples, passes, camera, device, label) except `project`. For each valid configuration it makes a copy of the open document, applies the configuration to the copy with `config.apply`, and queues it through the render queue, so the open document and its history never change. The file name template knows two more tokens: `{config}`, the configuration's name, and `{variant}`, the names of the active variants joined with " - " (empty when the document has none). The template defaults to `{project}_{config}_{pass}`. Each job's label is the configuration's name (after the given label and a colon, when one is given). With `camera` set to `all` there is one job per camera per configuration.

```json
{"name": "config.render_all", "args": {"folder": "/renders/kettle", "name": "{config}_{pass}", "samples": 256, "format": "png"}}
```

**Through the Final Render window.** In the window, Render all configurations opens Final Render on Output Settings with the configurations as the source; its footer says how many valid configurations will be rendered and with which file name template. Add to Queue and Render Now then send `config.render_all` with the window's options: format and its options, transparent background, replace files, camera, folder, and the document's width, height, samples, passes and denoising passed explicitly, plus the page's own file name template (the window's template is not used, because configurations need `{config}`). The window also offers Draw measurements (see `MEASURE.md`). The same route is available to any client as `render.source`; with `"open": false` it queues at once and answers the engine's reply.

## Exporting for the web

`export.web {folder, mode?, size?, samples?, ...}` turns the configurator into a static folder a customer opens in a browser, with no server and no network: the product in FormShot's own small 3D viewer (`mode` `3d`), a path-traced picture for every valid configuration (`images`), or both with a switch (`both`). The page shows each option as a row of choices (with colour swatches where a choice sets a material), keeps the rules (a choice that would break one takes the exported configuration that keeps the most other choices, as `config.select` does), and switches the product or the picture to match. Configurations are taken in `config.list` order, at most `limit` of them (32 by default); like `config.render_all`, it applies each configuration to a copy of the open document, so the document and its history never change. A document without options exports as one configuration. `export.web_status` follows the picture jobs and `export.web_cancel` stops them. See [`WEB-CONFIGURATOR.md`](WEB-CONFIGURATOR.md) for the folder, the viewer and its limits.

## In the file

The configurator is the `configurator` block of `scene.json` in a `.fshot` project:

```json
"configurator": {
  "options": [{"id": "colour", "name": "Colour", "choices": [{"id": "green", "name": "Green", "actions": [{"kind": "material", "material": 9, "nodes": [1]}]}], "selected": "green"}],
  "rules": [{"id": "rule1", "kind": "requires", "option": "colour", "choice": "green", "target": "parts", "choices": ["plain", "stand"]}]
}
```

Every part of it is left out when empty, and the whole block is left out of a document without options and rules, so projects written before the configurator existed load unchanged and save byte for byte.
