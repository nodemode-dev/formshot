# Material templates

A material template is a saved set of rules that puts the right material on imported parts by name. A CAD file whose materials are called `ABS_black`, `AL6061` and `PC_clear` comes in already dressed in black ABS, satin aluminium and clear polycarbonate, and the next version of the same file is dressed the same way again. Templates are applied after an import (`template.apply`) or during it (the `template` argument of the import commands). The commands are in `native/crates/fsh-commands/src/ext/templates.rs` and `ext/templates/`; FormShot's own templates are in `assets/library/templates/`.

## How a template decides

A template has a name, a description and an ordered list of rules. For every part, the rules are tried from the top and the **first rule that matches wins**; parts no rule matches keep the material they have.

A rule looks at one thing about a part:

| `field` | What the pattern is matched against |
| --- | --- |
| `material` (the default) | the name of the material the part came in with: the material name in the file (the `usemtl` name of an OBJ, the material name of a glTF, FBX or 3MF). STEP and IGES parts come in with materials named after their colour (`Colour #1A1A1A`), so for them match the part name or `source.node` instead |
| `part` | the part's name (the object, mesh or body name in the file, as shown in the scene tree) |
| `metadata` | the value of one metadata key of the part, named by `key`. Imported parts carry `source.path` (the file), `source.node` (the path of the part inside the file, names joined by `/`), and CAD parts `cad.mesh`, `cad.unit` and `cad.quality` |

The `pattern` is a glob, compared without regard to case: `*` stands for any run of characters (also none), `?` for exactly one character, and `\` makes the next character literal (`\*` matches a star). The whole name must match, so `abs*` matches `ABS_black` and `abs` but not `PC_ABS`; write `*abs*` to find the letters anywhere.

A rule applies either a library preset, `"preset": "plastic/abs-black-satin"` (any id `library.list` shows, including the user's own `user/...` presets), or a material stored in the template, `"material": {...}` (the JSON of a document material, as `material.get` and `template.capture` give it). A stored material carries no textures or labels: those belong to one document.

A preset is built exactly as `library.apply` builds it, and a material identical to one the document already has is reused instead of copied. Applying a template is one undo step.

**The original name is kept.** When a template changes a part's material, the part keeps the name of the material it came in with in its `source.material` metadata. Later templates (and `template.capture`) match that name, not the name of the preset now on the part, so you can apply one template, change your mind and apply another.

## Example

```json
{
  "format": "formshot-material-template",
  "version": 1,
  "id": "user/enclosure",
  "name": "Enclosure",
  "description": "Our enclosure supplier's material names.",
  "rules": [
    {"field": "part", "pattern": "*screw*", "preset": "metal/stainless-steel-satin"},
    {"field": "material", "pattern": "abs*black*", "preset": "plastic/abs-black-satin"},
    {"field": "material", "pattern": "al6061*", "preset": "metal/aluminium-bead-blasted"},
    {"field": "metadata", "key": "source.node", "pattern": "*/window/*", "preset": "plastic/polycarbonate-clear"}
  ]
}
```

## FormShot's templates

| Id | Name | What it does |
| --- | --- | --- |
| `cad-materials` | CAD and engineering materials | Matches engineering material names: stainless steel (`stainless`, `inox`, `SS304`, `AISI 316`, `1.4301`), steel (`steel`, `S235`, `C45`, `1045`), cast iron, galvanised, aluminium and aluminum with alloy numbers (`AL6061`, `6063`, `7075`, `AlMg3`) and anodised colours, titanium, brass, copper, chrome, nickel, zinc, ABS with its colours, acrylic and PMMA, PC, PP, nylon and PA, POM and acetal, PE, PVC, PET, PLA, silicone, TPE, TPU, EPDM, NBR and rubber, glass, quartz, and woods. A finish in the name (polished, brushed, bead blasted, cast) picks that finish; otherwise metals come out satin and plastics in a plain moulded finish. |
| `colour-plastics` | Colour words to plastics | Matches colour words in the material name, then in the part name: black, white, grey or gray, red, blue, yellow, orange (ABS and PLA), clear, transparent, frosted (polycarbonate), smoke, amber (acrylic), natural and translucent (polypropylene). Short words such as `red` only count between `_`, `-` or spaces, so `Covered` is not red. There is no green plastic in the library, so green parts are left alone. |

## Where templates are kept

| Whose | Folder | Id |
| --- | --- | --- |
| FormShot's | `templates/` in the app's library resources (`assets/library/templates/` in the repository), beside `studios/` and `materials/`; `FORMSHOT_LIBRARY` names another library | the file name without `.json` |
| The user's | `<user data>/formshot/library/templates/`, beside the user's saved studio presets and material presets. The user data folder is `FORMSHOT_USER_DATA` when set, else `%APPDATA%`, `~/Library/Application Support`, `$XDG_DATA_HOME` or `~/.local/share` | `user/<slug>`, the slug made from the name |

A template file is UTF-8 JSON: `format` (always `formshot-material-template`), `version` (1), `id`, `name` (at most 64 characters), `description` (at most 500), `rules` (at most 1000). Files are read fresh on every command; a file that does not read is listed with its error and cannot be applied. Copying a file into the user folder is a supported way to share templates.

## Commands

| Command | What it does |
| --- | --- |
| `template.list` | Every template, FormShot's first: id, name, description, number of rules, file, `valid` and `error`, and `missing_presets` (preset ids the library no longer has). |
| `template.get {id}` | One template with its rules in order, each with the preset's name. |
| `template.save {name, description?, rules, id?}` | Saves a new user template (`user/<slug>`; a taken slug gets `-2`, `-3`), or replaces the user template `id`. Every rule is checked: the field, the key of a metadata rule, the pattern (not empty, at most 256 characters), that each preset id builds a material and that a stored material is valid. All problems are reported at once. |
| `template.remove {id}` | Deletes a user template. FormShot's own cannot be removed. |
| `template.capture {name, description?, save?}` | Builds a template from the open document: one rule per distinct source material name on the parts (compared without case, as the glob does), applying the material those parts wear now, stored in the template. When parts that came in with one name now wear different materials, the one most of them wear is kept (on a tie, the one the part with the lowest id wears) and a note says so. With `save: true` it is also saved; otherwise its rules are answered, ready for `template.save`. |
| `template.preview {id, parts?}` | What the template would do, without changing anything: for every part its source material name, its material now, the rule that matched (or none), the target and whether it would change; counts of matched, unmatched and changing parts; and the parts per rule. `parts` limits it to some parts or groups. |
| `template.apply {id, parts?}` | Applies the template as one undo step. The reply lists the materials assigned with their parts, the materials made and reused, and the counts. When nothing would change, no undo step is made. |

## The Material Templates dialog

The window opens the dialog from the command palette, the Scene menu and the New menu of the Material page (the entry "Material Templates..."). It lists FormShot's templates and the user's own, each with its name, a badge for where it comes from and its description.

- **Scope.** Apply to the selected parts, or to the whole scene. The dialog remembers the choice.
- **Preview.** Counts of matched, unmatched and changing parts, and a line per part: the part, its source material name, the target the rule picked and "already" when the part wears it. This is `template.preview`; nothing changes until Apply.
- **Apply.** `template.apply`, one undo step.
- **Editing.** A user template opens in the rule editor; a FormShot template offers Edit a copy. The editor has the name, the description and the rules in order. Each rule says whether it looks at the material name, the part name or a metadata key (with the key), gives the pattern, and picks a library preset (grouped by category) or "Keep this material: <name>" for a material stored in the template. Rules can be added, moved up and removed. Save runs local checks, then `template.save`; the engine's own errors are shown beside the rule.
- **Capture from this scene.** `template.capture`, opened in the editor as an unsaved draft so it can be adjusted before saving.
- **Remove.** Only user templates, after a confirmation.

The import sheet also has a "Material template" choice (valid templates, the user's marked "(yours)"), which adds the `template` argument to the import; the last pick is remembered.

## Rendering with a template

Templates change materials, not renders, so there is no render command of their own. A template applied before a render shows in it like any material change. To render several looks of one product use variants (`SHOTS.md`) and the configurator (`CONFIGURATOR.md`); both queue through the Final Render window, which sends its own options to the engine (`OUTPUT.md`).

## While importing

`file.import`, `file.open` (of a model) and `import.start` take `template`: a template id. The id is checked before the file is read. When the import finishes, the template dresses the parts the import added (and only those), inside the import's own undo step, so one undo removes the import and its materials together. The import reply gains `template`, the `template.apply` answer for those parts; `import.status` shows it in the job's `result`.

**STEP and IGES.** Background imports (`import.start`) of CAD files apply the template too. A synchronous `file.import` or `file.open` of a STEP or IGES file does not yet: the engine sends those straight to the CAD reader, which does not read `template`. Use `import.start`, or `template.apply` after the import.

**Re-importing.** `file.reimport` keeps the materials of the parts it matches (whatever a template put on them), and the parts keep `source.material`, so the template can be applied again to dress the new parts a re-import adds: `template.apply {id, parts: [<the import's group>]}` changes only what is not dressed yet.

## Working with the agent tools

```
template.list
template.preview {"id": "cad-materials"}
template.apply   {"id": "cad-materials"}
template.capture {"name": "Our CAD names", "save": true}
file.import      {"path": "enclosure.step", "template": "user/our-cad-names"}
```
