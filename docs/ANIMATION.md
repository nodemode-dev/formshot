# Animation

This page describes FormShot's keyed animation as it is in the repository: the timeline, tracks and keys, how keys interpolate, the time the viewport shows, and the commands, then rigs (turntables, orbits, camera paths), motion blur and the timeline in the window. Rendering frame sequences and movies is in [`VIDEO.md`](VIDEO.md). Times are seconds, lengths metres, angles degrees unless a field says radians, and colours scene-linear ACEScg.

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

Removing a node with `scene.remove` also removes the tracks keyed on it and a turntable on it, and a camera path looking at it looks at the point where its centre was, in the same undo step; removing a camera removes its rigs and tracks and renumbers the later ones. A track keyed on a removed material stays and does nothing (`anim.status` marks it `valid: false`, as for any target that is gone); remove it with `anim.remove_track`.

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
| `anim.set_track` | `target`, `keys` (`[{time, value, interpolation?}]`, 1 to 100000), `track?` | sets every key of the target's track at once, replacing the keys it had (creating the track); two keys at the same time are refused. For baked and streamed motion (0.31.0) |
| `anim.clear` | `all?` | removes every track; `all` also removes the rigs and resets the timeline |

`at` finds the key nearest to a time within half a frame, so an agent can address a key by the time it keyed it at.

Engine commands:

| Command | Answer |
| --- | --- |
| `anim.seek {time \| frame \| null}` | `change` (full when the picture moves), `time`, `frame`, `revision` |
| `anim.status` | `time`, `frame`, `start`, `end`, `fps`, `frames`, `duration`, `moves`, `tracks` (id, target, label, kind, valid, key `times`, `key_at_time` (the key within half a frame of the time shown, or null), and `keys` with id, time, value and interpolation) and `rigs` (the list of rigs, each with its id, kind, name, start, end and its other fields; `rig_count` counts them) |
| `anim.sample {target, times?}` | the target's `values` at each time (every frame when `times` is absent), as the renderer sees them, and its `key_times`; rotations also as `euler_deg` (X, then Y, then Z about fixed axes; at Y of plus or minus 90 degrees the turn is put on Z) |

| `anim.clip_info {clip \| path}` | an F3CLIP clip's `name`, `fps`, `frames`, `duration`, `looping`, `root_motion`, `root`, `travel`, `joints` (name and parent) and `animated_joints`; changes nothing |
| `anim.apply_clip {clip \| path, bindings?, root?, space?, start?, cycles?, in_place?}` | plays a clip on nodes as one undo step (see Characters with motion); answers `bound`, `start`, `end` and `keys` |

`anim.seek` answers `change: full` whenever the time shown changes on a document with tracks or rigs, including back to `null`, and `none` otherwise.

Example, a part sliding and turning over two seconds:

```json
{"name": "anim.set", "args": {"fps": 24, "start": 0, "end": 2}}
{"name": "anim.key", "args": {"target": {"kind": "transform", "node": 5, "field": "translation"}, "time": 0, "value": [0, 0, 0]}}
{"name": "anim.key", "args": {"target": {"kind": "transform", "node": 5, "field": "translation"}, "time": 2, "value": [1, 0, 0]}}
{"name": "anim.key", "args": {"target": {"kind": "transform", "node": 5, "field": "rotation"}, "time": 2, "value": [0, 90, 0], "interpolation": "linear"}}
{"name": "anim.seek", "args": {"frame": 24}}
```

## Characters with motion

From 0.31.0 a character made of parts (a part per bone, or groups holding the parts that move together) can play skeletal motion in form3d's F3CLIP format, read by form3d's `frg-motion`. FormShot ships no clips; `clip` takes a clip as base64 and `path` a `.f3clip` file (relative paths start at the document's folder, as for other files an engine command reads; because both commands take `path`, the restricted MCP profile does not offer them). `anim.clip_info` lists a clip's joints.

`anim.apply_clip` binds nodes to joints: `bindings` as `[{node, joint}]`, or, without it, every node under `root` (the whole scene when absent) whose name is a joint's name, ignoring case. A clip's space is Y up, Z forward, metres; `space` names the node whose frame it is (the world when absent). Each bound node follows its joint's motion relative to the clip's first frame: at time t its world placement is `S J(t) J(0)^-1 S^-1 W0`, where J is the joint's world placement in the clip, S the space's and W0 the node's placement now, so the node keeps where it is and how it is turned and only the motion is carried over. A node under another bound node follows relative to it (its local placement is its parent's placement at t, inverted, times its own), so a chain of bound parts stays attached; an unbound parent stays still. The clip is sampled at its own frame rate from `start` (seconds, 0 by default) for `cycles` plays (1 to 1000; a looping clip carries its root travel on from cycle to cycle), `in_place` removes the root's horizontal travel, and each node gets a translation and a rotation track of linear keys through `anim.set_track`, replacing the translation and rotation keys it had. The timeline's end moves out to the last key when it is earlier. Everything is one undo step, and what results is ordinary keyed animation: both tracers, motion blur, `anim.sample`, the timeline and the exports read it like any other keys.

Live links stream motion too: `link.sync` takes a `time` that keys the placements it sends, and upserts with `motion` follow a joint of a clip sent in the same sync; see [`LIVE-LINK.md`](LIVE-LINK.md).

## Rigs: turntables, orbits and camera paths

A rig makes motion from a few settings instead of keys. Rigs are applied after the keyed tracks at every time, turntables first, then camera rigs, each in list order. Every rig has an `id` (made for you, such as `turntable1`), a `name`, a `start` and `end` time in seconds, and `ease_in` and `ease_out`: the share of the run spent speeding up from rest and slowing down to rest (both 0 by default, so the motion runs at one steady speed). Before its start a rig holds its first position and after its end its last. A rig whose node or camera was removed does nothing.

**Turntable.** Turns one node with everything under it, or the whole product when no node is given, about the vertical axis through the centre of its bounds. The pivot you set for the gizmo does not matter, and studio lights never turn. Settings: `node`, `turns` (1 by default; fractions allowed), `direction` (`ccw`, counterclockwise seen from above, or `cw`) and `start_angle` in degrees. At the start the product is exactly where you left it.

The quickest way to a seamless loop is `anim.turntable {"frames": 36, "fps": 30}`: the animation becomes exactly 36 frames and the product turns 10 degrees per frame, so frame 36 would be frame 0 again and the loop never shows a repeated frame. `seconds` works the same way (rounded to whole frames). Without either, the turntable loops over the animation's current range.

**Orbit.** `anim.orbit {}` circles the active camera (or `camera`, by index) around the product at its current distance and height, always looking at the product's centre with the horizon level. Settings: `turns`, `direction`, times and easing. A counterclockwise orbit makes the product appear to turn clockwise.

**Camera path.** `anim.camera_path {"points": [[3,1,3], [0,2,4], [-3,1,3]]}` moves the camera along a smooth curve that passes through every point, at constant speed along the curve. `closed: true` brings it smoothly back to the first point (for loops). `look_at` is `{"point": [x, y, z]}` or `{"node": id}` (the camera follows that node's centre even while a turntable moves it); without it the camera looks at the product's centre. `roll` tilts the camera in degrees (positive banks right). Cameras with keep focus carry their focus distance along.

**Editing.** `anim.add_rig {"rig": {"kind": "turntable", ...}}` adds any rig with only the fields you want to change from the defaults; `anim.set_rig {"id": "turntable1", "values": {"turns": 2}}` changes fields (null clears `node` or `look_at`); `anim.remove_rig {"id": "orbit1"}` removes one. All are undoable. `anim.status` lists the rigs with their settings.

## Motion blur

When parts or the camera move during an animation, motion blur smears them along their path the way a camera's open shutter does. It is off by default and lives in the render settings:

```json
{"name": "render.set_settings", "args": {"values": {"motion_blur": {"enabled": true, "shutter": 0.5, "position": "centred"}}}}
```

| Setting | Values | Default | Meaning |
| --- | --- | --- | --- |
| `enabled` | true, false | false | Blur what moves while the shutter is open. |
| `shutter` | 0 to 1 | 0.5 | How long the shutter stays open, as a fraction of a frame. 0.5 is the classic 180 degree shutter; 1 blurs across the whole frame; 0 turns the blur off. |
| `position` | `centred`, `opening`, `closing` | `centred` | Where the open shutter sits around the frame's time: centred on it, opening at it, or closing at it. |

At 24 frames per second with the defaults, frame 24 (1 s) is exposed from 0.98958 s to 1.01042 s.

What blurs: parts that move, turn or change size between the shutter's opening and closing (turning follows the arc, not a straight line), and the camera's position and direction. The camera's lens, focal length, focus and projection are taken at the middle of the shutter, so a zoom or focus pull does not blur.

What does not move within one exposure: lights, the environment and sky, the ground, materials and visibility. They are taken at the middle of the shutter. A part that glows (an emissive material) blurs where the camera sees it, but the light it casts on other things comes from its place at the middle of the shutter. A part that appears or disappears during the shutter is drawn still, as it is at the middle.

Motion blur needs the animation to move something: a still scene with blur on renders exactly as without it. It adds noise, because moving parts need more samples to smooth their streaks than still ones; each frame keys nine positions across the shutter, and fast turns are interpolated smoothly between them. Where the GPU renders it, and where it falls back to the CPU, is in [`TRANSPORT.md`](TRANSPORT.md).

## The timeline in the window

The timeline panel sits at the bottom of the viewport. Folded it is a thin bar with an Animate button; open it holds a transport (to start, previous frame, play or pause, next frame, to end, loop), a frame and time readout, the fields Rate, Begins and Ends (`anim.set`), a ruler, one row per rig and one lane per track. Its state (open or folded, loop) is kept per machine. The View menu and the command palette have Timeline, Play Animation and Add Turntable.

- **Scrubbing and playing.** Drag in the ruler to scrub frame by frame; Right and Left step a frame with the timeline focused, and Space plays or pauses. Playback follows the clock and always asks for the frame that is due, so slow pictures drop frames instead of queueing. While playing, the streamed viewport shows a quarter-size preview at a small sample count and returns to full size when paused. Playback in the in-window GPU engine was not verified.
- **Keys.** Each key is drawn by its interpolation (step square, linear diamond, smooth circle, ease rounded diamond). Click selects, Shift or Ctrl click adds, dragging moves keys and snaps to frames (hold Alt to move freely); one drag is one undo step. The right-click menu sets the interpolation of the selected keys, goes to the key or deletes it, and Delete removes selected keys. A curve toggle on each lane draws the values sampled per frame (rotations as Euler angles).
- **Keying.** The Keys menu has Key transform (translation, rotation and scale of the selected nodes), Key camera (position, target and focal length of the active camera) and a picker for a material parameter, a light, shown or hidden, a camera setting or a part's placement, with an optional typed value. Keys are made at the time shown, and each is one undo group.
- **Rigs.** The Rigs menu adds a turntable (frames, turns, direction, whole product or the selected node), a camera orbit or a camera path. Add camera position here builds a path: the first press keeps a point, the second makes the path, later ones insert points by time. A rig row is a bar from start to end with its name, an edit popover (name, start, end, turns, direction, start angle, node, closed, roll, ease) and remove.
- **Keyed camera.** When the active camera is under keys or a rig and a time is set, navigating in the viewport switches the view to Material Preview so the navigated view and posed parts show, while the rendered picture keeps showing the keyed camera. A pill offers Key camera here and Back to the keyed view; changing the time goes back. Under a rig only Back is offered, because rigs apply after keys and a key would not hold the view.

Not done yet in the window: dragging several keys at once as a group, zooming the timeline, dragging the ends of a rig bar and typing a key's value in a lane (`anim.set_key` does it by command). The selection outline and gizmo are drawn at the stored pose, not the posed one, while a time is set.

## Rendering frames and movies

`anim.render` renders the animation as a frame sequence and optionally a movie. The Render Animation dialog, the sequence options and the movie encoder are in [`VIDEO.md`](VIDEO.md); the queue is in [`OUTPUT.md`](OUTPUT.md).

## For other parts of the engine

- `fsh_scene::animation::evaluate(doc, time)` returns the document at a time; with no tracks and no rigs it returns an equal copy. Meshes are shared, so the copy costs the node, material and camera tables only.
- `fsh_scene::animation::frame_times(doc)` lists the frame times; `sample_target(doc, target, time)` reads one target.
- `Editor::set_time` and `Editor::time` set the time `Editor::snapshot` renders at; `Editor::evaluated` is the document it renders.
