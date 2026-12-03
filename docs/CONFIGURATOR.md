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

## Rendering every configuration

`config.render_all` takes every argument of `render.queue_add` (folder, name template, format and its options, size, samples, passes, camera, device, label) except `project`. For each valid configuration it makes a copy of the open document, applies the configuration to the copy with `config.apply`, and queues it through the render queue, so the open document and its history never change. The file name template knows two more tokens: `{config}`, the configuration's name, and `{variant}`, the names of the active variants joined with " - " (empty when the document has none). The template defaults to `{project}_{config}_{pass}`. Each job's label is the configuration's name (after the given label and a colon, when one is given). With `camera` set to `all` there is one job per camera per configuration.

```json
{"name": "config.render_all", "args": {"folder": "/renders/kettle", "name": "{config}_{pass}", "samples": 256, "format": "png"}}
```

## In the file

The configurator is the `configurator` block of `scene.json` in a `.fshot` project:

```json
"configurator": {
  "options": [{"id": "colour", "name": "Colour", "choices": [{"id": "green", "name": "Green", "actions": [{"kind": "material", "material": 9, "nodes": [1]}]}], "selected": "green"}],
  "rules": [{"id": "rule1", "kind": "requires", "option": "colour", "choice": "green", "target": "parts", "choices": ["plain", "stand"]}]
}
```

Every part of it is left out when empty, and the whole block is left out of a document without options and rules, so projects written before the configurator existed load unchanged and save byte for byte.
