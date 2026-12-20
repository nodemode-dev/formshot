# The material library

FormShot ships a library of 325 material presets made from measured and published physical data and, for skin and eyes, values of its own, with commands to list, search, apply and save them, CPU-rendered thumbnails, and a panel in the window. The presets are in `assets/library/`, the commands in `native/crates/fsh-commands/src/ext/library.rs` and `ext/library/`, the thumbnail route in `backend/app/routers/library.py` and the panel in `frontend/src/ui/library/`. [`assets/library/README.md`](../assets/library/README.md) is the presets' own description; the rationale is in the HASHOUT logs.

## Format

```
assets/library/
  README.md                         sources, licences, how presets were made
  materials/
    index.json                      every preset, generated
    <category>/<slug>.json          one preset per file
```

The fourteen categories, in the window's order, with their counts: Metal 110, Plastic 39, Glass 31, Paint 22, Rubber 9, Fabric 13, Wood 10, Stone 10, Ceramic 10, Liquid 21, Gem 27, Emissive 9, Skin 6, Eye 8. The folder is the category in lower case. The whole tree is about 495 KB and must stay under 2 MB.

A preset file is UTF-8 JSON with two-space indentation, keys in this order:

| Field | Meaning |
| --- | --- |
| `format` | always `formshot-material-preset`; any other value is refused |
| `version` | 1; a reader refuses versions it does not know |
| `id` | `<folder>/<slug>`, equal to the file's path below `materials/` without `.json`; slugs are `[a-z0-9]+(-[a-z0-9]+)*`, at most 48 characters. Never reused or renamed: favourites, thumbnails and documents refer to it |
| `name` | plain English, unique within its category, sentence case with the finish after a comma ("Steel, brushed"); data, not a translated string |
| `category` | one of the fourteen, matching the folder |
| `type` | a material type id ([`MATERIALS.md`](MATERIALS.md)); it becomes the material's type |
| `params` | surface parameters by `SurfaceParams` field name; an unknown key is an error |
| `tags` | at most 8 from a fixed vocabulary (finish, optics, colour family, substance, use, and the flags `needs-graph` and `synthetic`) |
| `source` | `kind` (measured, published or authored), `reference`, `urls`, `notes`, and `authored` (the parameters chosen by us rather than measured) |
| `licence` | the SPDX id of the file: `Apache-2.0` for every preset in the repository; `NOASSERTION` for the user's own |

Colours are scene-linear ACEScg (converted with fsh-core's linear-sRGB matrix, 8-bit sRGB decoded first). Ranges are those of `SurfaceParams::validate`. `emission_color` is normalised to ACEScg luminance 1, so `emission_luminance` is the surface's real luminance in nits (a channel may exceed 1). Numbers are rounded to 4 decimal places. Format 1 presets store the full value of every field that defines their look, so they do not depend on later changes to type defaults; they carry no graph and no slots.

`index.json` (`format: formshot-material-index`, `version`, `count`, `categories` with counts, `presets` with id, name, category, type, tags, file and the SHA-256 of the file's bytes) is generated, sorted by category then name. The generator and the validator are kept outside the repository; a preset added by hand needs its index entry with the file's SHA-256 in the right place.

## Sources and licences

Every preset is our own work under Apache-2.0, written from public data; no preset, name or description comes from another renderer's library. Only numbers are taken from these sources:

| Source | Used for | Licence |
| --- | --- | --- |
| refractiveindex.info database (M. N. Polyanskiy, Sci. Data 11, 94, 2024), commit e6d15e364f70de1cad8a96a20f75689f2fba8b21 | n and k of metals and alloys; n and dispersion of glasses, polymers, liquids and crystals; absorption of water and window glasses. Each preset cites the original paper and the file URL at that commit | CC0 1.0 |
| CIE 1931 2 degree colour matching functions and illuminant D65, as tabulated in colour-science | turning spectra into colours (not stored) | CIE standard data; package BSD-3-Clause |
| USDA AMS Sucrose Conversion Table (Appendix XV) | refractive index of sugar solutions | US government work |
| MFA Boston CAMEO gemstone table; GIA Gem Encyclopedia (emerald); LibreTexts Gemology (beryl); orders of magnitude of luminance | refractive indices, dispersion and lamp and display luminance | facts cited |

**Metals.** n and k are interpolated from 380 to 780 nm in 5 nm steps; the unpolarised Fresnel reflectance is integrated against the CIE 1931 functions under D65 at normal incidence (the base colour, F0) and at 82 degrees (cosine 1/7); `specular_color` is the F82 tint of the OpenPBR metal model, the ratio of the true 82-degree reflectance to the Schlick curve through F0. The fit error of the model against the exact reflectance is 0.0016 (silver) to 0.042 (red brass) over 50 angles. Data sets that give normal reflectances far above handbook values or do not cover the visible range were rejected.

**Dielectrics.** `specular_ior` is n at 587.6 nm and the Abbe number `(nd - 1) / (nF - nC)`; for gems quoted with a B-G dispersion, `nF - nC = 0.5845 (nG - nB)` from Cauchy's two-term law. Water and window glasses get a Beer-Lambert transmission colour at their stated depth. Anodised titanium uses the Airy reflectance of a TiO2 film on titanium at six thicknesses.

**Authored.** Finish roughness, dye and pigment colours (given as 8-bit sRGB in the notes), coat settings, subsurface parameters, some polymer and liquid IORs and a few luminances are our choices, listed in each preset's `source.authored`.

**Thin film and graphs.** Six anodised titanium and two pearl paint presets use thin film, which both path tracers now render (the film colours match the preset names: bronze, violet, blue, light blue, gold, magenta). Wood, stone and metallic paint presets are tagged `needs-graph`: their look comes from their type's procedural graph, which applying gives them and both tracers run. Graph thumbnails were rendered and looked at for all 28 `needs-graph` presets: metallic paints read as their own colours (red, silver, pearl white, champagne, black, gunmetal, blue, pearl blue), marbles show veins and the other stones mottling; wood presets read as flat tones at 128 px, because their rings (250 per metre) are finer than a pixel on the 1 m ball and the anti-aliasing shows their mean.

## Finding the library

The engine looks in order at `FORMSHOT_LIBRARY` (which must hold `materials/index.json`), then the app's bundled resources (`../Resources/library` on macOS; `library` or `resources/library` beside the program on Windows; `../lib/FormShot/library`, `$APPDIR/usr/lib/FormShot/library` or `/usr/lib/FormShot/library` on Linux), then `assets/library` in any folder above the program (development). The desktop bundle carries `assets/library/materials` as the resource `library/materials`; the desktop shell sets `FORMSHOT_LIBRARY` to `<resource_dir>/library` for the service when the person has not set it and the bundled index exists, and when the service runs frozen with the variable still unset it finds that folder from its own executable and sets it for the engine.

The index is checked against every file: a missing file, a file whose hash, fields or JSON disagree with the index, or a file the index does not list is one warning in `library.list` and the preset is left out (a hash mismatch alone keeps the preset). Reading is strict: unknown keys and unknown params are refused with the preset named, and the built parameters must pass `validate()`. Nothing in a bad library crashes or touches the document.

## Commands

All are engine commands, listed in the catalogue with schemas, so the window, the command line, MCP and Python get the same behaviour. Ids are `<folder>/<slug>` for built-in presets and `user/<slug>` for the user's own.

| Command | Answer |
| --- | --- |
| `library.list {category?, query?, shelf?, limit?, offset?}` | `{root, origin, shelf, total, count, offset, categories, presets, warnings}`. Shelf all, favorites, recent or user. A query matches every word against name, tags, category or type, ignoring case and accents, word prefixes counting; results are ranked (whole name starts with the word 100, a name word equals it 80, starts with it 60, a tag equals it 45, category or type 40, name contains it 30, tag prefix 25, category or type prefix 20, summed; then shorter names) |
| `library.get {id}` | the entry, the preset file, its source, the material applying it would make, the file path, and `graph`: none, type or flat |
| `library.apply {id, nodes, scope?}` | applies to parts as one undo step labelled "Apply <name>" (see below); answers the change plus `{id, material, reused, parts, scope}` |
| `library.favorite {id, on = true}` | `{id, favorite, favorites}` |
| `library.recent {}` | the presets applied most recently (24 kept), newest first, with `used_at` |
| `library.save {material, name?, category}` | saves a document material as `user/<slug>` |
| `library.remove {id}` | deletes a user preset; built-in presets cannot be removed |
| `library.thumbnail {id, size = 128, wait?, timeout?, inline?, retry?}` | `{id, size, sha256, path, state, error?, png_base64?}`; a missing picture is queued and answered at once |
| `library.thumbnails {ids, size}` | queues several in the order given |

Each entry in a list is `{id, name, category, type, tags, sha256, user, favorite, needs_graph}`.

**Applying.** The material is built as `SurfaceParams::default()`, then the type's defaults, then the preset's `params`, with the type's graph when it has one, tuned to the preset (the wood node's colours at 1.3 and 0.55 times the base colour, the marble node's at 1.08 and 0.45, the paint flakes' roughness and metalness lerps around the preset's values and their colour mix around 1.5 times its base colour, and for stones other than marble (concrete, limestone, sandstone, slate, travertine, granite) a fractal mottling graph instead of the marble veins, granite with 4 mm grains). An identical material already in the document (same name, type, params, graph, slots and textures) is reused instead of duplicated. Scope `part` (default) reaches every part in the given nodes' subtrees; `group` every part under each node's parent group; `same_material` every part wearing a material that the reached parts wear. The preset goes to the front of the recent list.

**Saving.** `library.save` writes `<user data>/formshot/library/materials/<folder>/<slug>.json` in format 1 with every parameter that differs from the type's defaults, `source.kind` authored and licence `NOASSERTION`; slots, textures and the material's own graph are not stored (the reply's `notes` says so). The slug comes from the name (accents folded, at most 40 characters); a taken slug becomes `-2`, `-3`. Favourites and recent presets are kept in `<user data>/formshot/library/state.json`, re-read on every call and written atomically, so the command line and the service agree. The user data folder is `FORMSHOT_USER_DATA`, else `%APPDATA%`, `~/Library/Application Support`, `$XDG_DATA_HOME` or `~/.local/share`.

## Thumbnails

A thumbnail is FormShot's own material ball (a sphere with an inset band, on a dark pedestal) wearing the preset, rendered by the CPU path tracer under the built-in studio with one soft key light, a shadow-catcher ground, 48 samples and the denoiser; an emitting preset lowers the exposure so its colour reads. Renders run on one background thread per engine with its own document, so commands are never blocked. Pictures are cached at `<user cache>/formshot/library/thumbs/<sha256 of the preset file>-<size>.png`, so a changed preset gets a new picture; a `.look` marker in that folder names the scene version (`ball-4` since the preset graphs were corrected), and when it changes the old pictures are dropped once. About 10 s per 128 px picture on a busy two-core machine.

The service serves `GET /api/library/thumbnail/<id>?size=128&h=<sha256>`: with a matching `h` and a cached file it answers at once with an immutable cache header, without asking the engine; otherwise it queues the render and polls, answering 503 with `Retry-After` while it runs. `GET /api/library/index` passes through `library.list`; `POST /api/library/thumbnails` queues a batch.

The node editor's live preview is not a library thumbnail. `graph.preview` renders a document material on a plain sphere with its own worker and keeps its last eight pictures in memory, with no disk cache and no use of the preset hash (see [`GRAPH-EDITOR.md`](GRAPH-EDITOR.md)). The editor's node setups are likewise separate from presets: they are graph fragments kept in the user data folder, and `library.save` still stores no graph.

## The panel

The Library panel on the left of the workspace has a search field (180 ms debounce; Enter searches now, Escape clears), shelves (All, Favorites, Recent, In project, User), the fourteen categories with live counts of the current shelf and search, a grid of tiles in three sizes, and a save button. The grid is virtual: a fixed pool of tile nodes is rebound as you scroll, and thumbnails are asked for only when a tile is in view, so a long list scrolls without building nodes. Double-click or Enter applies a preset to the selected parts; the tile menu also applies to whole groups or to every part sharing the material, toggles favourite, shows details (the preset's source and references) and removes user presets. Dragging a tile onto the viewport outlines the part under the pointer and applies on drop (Alt: the whole group; Shift: every part with the same material). In project lists the document's own materials. The panel keeps its shelf, category, search, tile size, scroll and active tile across reloads.
