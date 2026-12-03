# Animation

This page describes FormShot's keyed animation as it is in the repository: the timeline, tracks and keys, how keys interpolate, the time the viewport shows, and the commands. Rigs (turntables, camera paths) and rendering frame sequences and movies have sections of their own, added by the parts that build them. Times are seconds, lengths metres, angles degrees unless a field says radians, and colours scene-linear ACEScg.

## The timeline

A document's animation lives in `animation` (the `Animation` block in `fsh_scene::animation`). It is left out of the saved file while it is empty, so a project that never used animation keeps its bytes.

| Field | Default | Meaning |
| --- | --- | --- |
| `fps` | 30 | frames per second, above 0 and at most 240 |
| `start` | 0 | time of the first frame, seconds |
| `end` | 5 | time of the last frame, seconds (at least `start`) |
| `tracks` | none | keyed tracks, one per target |
| `rigs` | none | generated motion, applied after the tracks |

Frames run from `start` to `end` at `fps`, both ends included: a timeline from 0 to 1 at 24 fps has 25 frames, frame `n` at `start + n / fps`. A timeline holds at most 100000 frames. `fsh_scene::animation::frame_times(doc)` lists the frame times.

## Tracks and keys

A track keys one target. Each key has a short id (`key1`, `key2`, ... unique within its track), a time, a value and the interpolation that leads to the next key. Tracks have ids too (`track1`, ...). Ids are made by the commands with the lowest free number and never change; a removed id may be used again later.

| Target | JSON | Value |
| --- | --- | --- |
| Node translation, rotation, scale | `{"kind": "transform", "node": 5, "field": "translation"}` | `[x, y, z]`; rotations a quaternion `[x, y, z, w]` |
| Camera field | `{"kind": "camera", "camera": 0, "field": "focal_length"}` | see below |
| Material parameter | `{"kind": "material", "material": 3, "param": "base_color"}` | a number or `[r, g, b]` |
| Light field | `{"kind": "light", "node": 7, "field": "power"}` | see below |
| Node visibility | `{"kind": "visibility", "node": 5}` | true or false |

- Transforms key the node's local transform (relative to its parent).
- Camera fields: `position` and `target` (`[x, y, z]`), `orientation` (a quaternion: the camera looks along its local -Z with +Y up; keying it moves the target to keep its distance and sets the up direction), `focal_length` (millimetres), `fov` (horizontal field of view in degrees, turned into a focal length through the sensor width, so keys on it change the angle evenly), `focus_distance` (metres, 0 focuses on the target) and `aperture` (the f-number). A camera is named by its index in the camera list.
- Material parameters are the `SurfaceParams` fields that are numbers or colours (`base_color`, `specular_roughness`, `emission_luminance`, `coat_weight`, ...); `anim.key`'s schema lists them.
- Light fields: `power` (in the light's unit), `colour` (`[r, g, b]`), `temperature` (kelvin, 1000 to 40000), `spread` (degrees, rect and disc lights) and `visible` (whether the camera sees the emitter itself).
- Values are checked when keyed: a key that would make its object invalid (a zero scale, a focal length out of range, a roughness above 1) is refused.

When typing a value, colours may also be an sRGB hex string (`"#d04020"`), switches a number (0.5 and above is on), and rotations Euler angles in degrees `[x, y, z]` (applied about X, then Y, then Z, fixed axes); keys store the canonical form.

If a keyed node, camera or material is removed, its track stays and does nothing (`anim.status` marks it `valid: false`); remove it with `anim.remove_track`.

## Interpolation

Each key's `interpolation` says how the value travels to the next key. Before the first key a target holds the first key's value, after the last key the last value.

| Interpolation | Motion |
| --- | --- |
| `step` | holds the value until the next key, then jumps |
| `linear` | a straight line between the keys (constant speed) |
| `smooth` (default) | a monotone cubic through all the keys: it passes interior keys without stopping, starts and ends at rest at the first and last key, and never overshoots (it stays between neighbouring key values, and a series of rising keys only rises) |
| `ease` | eases out of this key and into the next one, stopping at both |

Smooth is a cubic Hermite curve with Fritsch-Butland tangents: at an interior key the slope is the weighted harmonic mean of the slopes of the two neighbouring pieces, zero where the value turns back (a local peak or dip) and zero at the first and last key. Between only two keys smooth and ease are the same curve, `3u^2 - 2u^3`. Example: keys 0 at 0 s, 1 at 1 s and 3 at 2 s give, at 0.5 s, 0.3333 (smooth) where linear gives 0.5.

Rotations always take the shorter way between two keys (spherical linear interpolation). Linear rotations turn at a constant angular speed; ease slows into each key; smooth spreads the turn with the same monotone cubic laid over the angle turned so far, so a rotation through several keys keeps turning without stopping at each. Visibility and `visible` are always stepped, whatever the key says.

Keys apply in track order, then rigs. Keying two fields that both move the same thing (a camera's `target` and its `orientation`) is allowed; the later track wins.

## The time the viewport shows

Keys never change the stored document: the stored values are what the file saves, and the animation is laid over them at a time. The engine has one evaluation time. `anim.seek {time}` (or `{frame}`) sets it, the viewport restarts at that time (render.status's `revision` moves, so the window fetches the new frame) and still renders use it; `anim.seek {time: null}` shows the stored values again. A newly opened document starts with no time. Seeking does not touch the history and does not move `content_revision`.

While a time is set, editing a keyed field (moving a keyed part with `scene.set_transform`, for example) changes the stored value, which the key then overrides in the picture; key the new value with `anim.key` instead. The raster view modes (solid, material, wireframe) and the window's own GPU mirror draw the stored document for now.

## Commands

Document commands (undoable, journalled, in the catalogue):

| Command | Arguments | Notes |
| --- | --- | --- |
| `anim.set` | `fps?`, `start?`, `end?` | changes the timeline; merges while dragged |
| `anim.key` | `target`, `time`, `value?`, `interpolation?` | keys a target; without a value it keys what the target shows at that time (the animated value, so keying an animated target in place adds a key without changing the motion). A key already at that time (within 0.1 ms) is replaced and keeps its interpolation. Repeats on one key merge into one undo step |
| `anim.set_key` | the track (`track` or `target`) and the key (`key` or `at`), then `time?`, `value?`, `interpolation?` | changes one key; merges while dragged |
| `anim.move_key` | the track and key, `time` | moves a key; two keys of a track cannot share a time; merges while dragged |
| `anim.remove_key` | the track and key | a track left without keys is removed |
| `anim.remove_track` | `track` or `target` | |
| `anim.clear` | `all?` | removes every track; `all` also removes the rigs and resets the timeline |

`at` finds the key nearest to a time within half a frame, so an agent can address a key by the time it keyed it at.

Engine commands:

| Command | Answer |
| --- | --- |
| `anim.seek {time \| frame \| null}` | `change` (full when the picture moves), `time`, `frame`, `revision` |
| `anim.status` | `time`, `frame`, `start`, `end`, `fps`, `frames`, `duration`, `moves`, `tracks` (id, target, label, kind, valid, key `times`, `key_at_time` (the key within half a frame of the time shown, or null), and `keys` with id, time, value and interpolation) and `rigs` (a count) |
| `anim.sample {target, times?}` | the target's `values` at each time (every frame when `times` is absent), as the renderer sees them, and its `key_times`; rotations also as `euler_deg` (X, then Y, then Z about fixed axes; at Y of plus or minus 90 degrees the turn is put on Z) |

`anim.seek` answers `change: full` whenever the time shown changes on a document with tracks or rigs, including back to `null`, and `none` otherwise.

Example, a part sliding and turning over two seconds:

```json
{"name": "anim.set", "args": {"fps": 24, "start": 0, "end": 2}}
{"name": "anim.key", "args": {"target": {"kind": "transform", "node": 5, "field": "translation"}, "time": 0, "value": [0, 0, 0]}}
{"name": "anim.key", "args": {"target": {"kind": "transform", "node": 5, "field": "translation"}, "time": 2, "value": [1, 0, 0]}}
{"name": "anim.key", "args": {"target": {"kind": "transform", "node": 5, "field": "rotation"}, "time": 2, "value": [0, 90, 0], "interpolation": "linear"}}
{"name": "anim.seek", "args": {"frame": 24}}
```

## For other parts of the engine

- `fsh_scene::animation::evaluate(doc, time)` returns the document at a time; with no tracks and no rigs it returns an equal copy. Meshes are shared, so the copy costs the node, material and camera tables only.
- `fsh_scene::animation::frame_times(doc)` lists the frame times; `sample_target(doc, target, time)` reads one target.
- `Editor::set_time` and `Editor::time` set the time `Editor::snapshot` renders at; `Editor::evaluated` is the document it renders.
