# Measurements

A designer checks and shows the real size of the product: distances between points, size boxes of parts and angles, kept in the document, listed with their current values, drawn over the viewport and, when asked, into final renders.

## The document block

`DocumentData.measurements` (`fsh-scene/src/measure.rs`) holds an ordered `list` and the document's label `precision` (digits after the decimal point, default 1, at most 6). The block is left out of the `.fshot` file while it is empty and the precision is 1, so projects without measurements load and re-save byte for byte.

Each measurement has a short `id` (made by the command when not given: `distance1`, `size1`, `angle1`, the lowest free number per prefix, never reused while the item exists), an editable `name`, `visible` (left out when true), `label` options (`precision` overriding the document's, `show_name`, `hidden`; left out when default) and its kind:

| kind | fields | value |
| --- | --- | --- |
| `distance` | `a`, `b` points; `axis` `direct` (default), `x`, `y` or `z` | the straight distance, or only its part along one world axis, in metres |
| `size` | `nodes` (groups stand for their parts); `frame` `world` (default) or `local` | width (x), height (y, up) and depth (z) of the bounds of the parts together, in metres |
| `angle` | `vertex`, `a`, `b` points | the angle at `vertex` between the lines to `a` and `b`, in degrees |

A point is `{"node": 12, "point": [x, y, z]}`: pinned to node 12 in the node's own space, so it follows the node when it (or a parent) moves, turns or scales; without `node` it is a free point in the world. Size boxes are measured on the parts' vertices (on the eight corners of a part's own box when the part is not turned against the measuring axes, which is exact), so a turned part reads its tight world size; `local` measures in the first node's own world axes (its rotation, not its scale), so a turned product reads its own width, height and depth. Hidden parts under the nodes are left out unless all of them are hidden.

Values are shown in the document's display unit (`units.set_display`; `unspecified` reads as metres) with the label's precision, and an angle with a degree sign. A size box's text is `W x H x D unit`.

## Document commands

All six are in fsh-scene's command table: undoable, journaled, in the catalogue with schemas, change level `none` (measurements never change the rendered scene). The undo record keeps the whole block once per command (tx flag 8192).

- `measure.add_distance {a, b, axis?, id?, name?, visible?, label?, index?}`
- `measure.add_size {nodes, frame?, id?, name?, visible?, label?, index?}`
- `measure.add_angle {vertex, a, b, id?, name?, visible?, label?, index?}`
- `measure.set {id, name?, visible?, label?, a?, b?, vertex?, axis?, nodes?, frame?}`; `label` changes only the options given. Without `id`, `measure.set {precision}` sets the document's precision.
- `measure.remove {id}`
- `measure.clear {keep_precision?}`

Points in arguments are world points (as `view.pick` and `measure.pick` answer them) unless `"space": "local"`; resolving turns a world point on a node into the node's own space and stores that, so redo and journal replay repeat exactly. Node ids may be integers or decimal strings. The add commands answer `"id": "<new id>"` beside the usual reply (`Command::answer`).

## Engine commands (`fsh-commands/src/ext/measure.rs`)

- `measure.list {id?, visible_only?}` answers `{unit, precision, count, measurements: [...]}`; each entry has `id`, `name`, `kind`, `visible`, `label`, `precision`, `text`, `ok`, `metres` (distance), `value` (distance in the display unit), `degrees` (angle), `size` (`width`, `height`, `depth` in metres and `text` per axis), `points` (world: a distance's two ends; an angle's vertex then its arm ends; a size box's eight corners, corner `i` at the high end of the first axis when `i & 1`, of the second when `i & 2`, of the third when `i & 4`), `axes` (a size box's three world axes), `nodes`, `missing` and `definition` (the stored form). Removing a part with `scene.remove` keeps each measurement's value: a point pinned to the part becomes a world point where it was, a size box drops the removed parts (and goes when none is left), all in the same undo step. A document saved before that rule, or edited by hand, can still name a missing node: it is listed in `missing` with `ok` false and the value null, and nothing panics.
- `measure.pick {x, y, width, height, snap?, radius?}` is `view.pick` (the same camera ray and the same BVH cache in the engine state) plus `local` (the point in the part's own space), `part` (its name) and `snapped`. `snap: "vertex"` moves the point to the picked part's nearest vertex within `radius` viewport pixels (default 12) that lies near the picked surface (within one and a half radii at the hit's depth), so a vertex behind the part is not taken. There is no edge snapping and no `measure.snap` state: snapping is an argument of each pick.
- `measure.render` takes `render.queue_add`'s arguments (without `project`) and queues the open document through `ext::output::queue_documents` with the visible measurements drawn into the beauty. `render.queue_add` itself never draws them (off by default).

## Drawing into final renders

`measure.render` evaluates the visible measurements at queue time into world-space shapes (lines, the eight box corners, the label texts in the display unit) and hands them to each job in the file name token `measure` (a short JSON text; no template uses that token). The file writer (`ext/output/run.rs`, one region after the final beauty is made) calls `ext::measure::draw_into`, which projects the shapes through the job's own camera at the job's size and draws into the scene-linear beauty before it is developed and written, so every format and bit depth carries them and the other passes stay clean. Pinhole, shifted and orthographic cameras are drawn; fisheye, equirectangular and cylindrical cameras are left untouched.

The style is plain and built in: white lines 1.6 pixels wide per 720 pixels of the shorter side over a dark halo, end ticks on distances, an arc at an angle's vertex, a size box's twelve edges with each dimension labelled on its edge nearest the camera, and labels on a dark plate. Lines are covered by distance to the segment (anti-aliased, round ends) by the rasteriser in `ext/measure/draw.rs`; labels use FormShot's own 5 by 7 pixel font with descenders (`ext/measure/font.rs`: digits, A to Z, a to z, `. , - + : ' " / ( ) % _ ?`, the degree and multiplication signs), scaled by whole pixels (one font pixel per 360 picture rows). White is written as 8 times two to the minus exposure, so it develops near white under every tone map; drawn pixels become opaque in a transparent render.

## The `measurements` argument and the render route

Measurements can be drawn into any render the queue makes, not only through `measure.render`. `render.queue_add`, `shot.render`, `config.render_all` and `anim.render` take `measurements: true`: the visible measurements are drawn into the beauty of each job, as `measure.render` draws them. Frames of an animation are drawn from the document evaluated at the frame's own time, so a size box follows a part that turns. Without the argument nothing is drawn (it is off by default), and when no measurement is visible the argument does nothing. Drawing works for pinhole and orthographic cameras.

In the window the Final Render window has a Draw measurements check beside Transparent background and Replace files. It is greyed and invisible (its place kept) while the document has no visible measurement; ticked, it sends `measurements: true` with the window's own render, with shots, with configurations and with animations (all of which queue through the window, see [`OUTPUT.md`](OUTPUT.md)). The choice is kept per computer.

If a measured part is removed, a point pinned to it becomes a world point where it was, so the value is kept; a size box drops the removed nodes and goes when none are left. The window's "Part removed" state now shows only for documents saved before this rule. Duplicated parts are not added to existing size boxes.

## Window

`frontend/src/ui/measure/` adds a Measure island at the viewport's bottom left: Measure Distance (key M, which also stops the tool), Measure Angle, Measure Size Box and the Measurements list.

- Distance: click two points on parts; hold Shift while clicking to snap to the nearest corner (vertex). Angle: click the corner, then the end of each arm. Size Box: with parts selected, the button adds a size box of the selection at once; with nothing selected it arms, and a click on a part measures that part. Escape drops the points placed so far, a second Escape (or the active button) stops the tool. A hint at the bottom centre says what the next click does. A click on empty space places nothing.
- Lines, end ticks, arcs, dashed size boxes and value labels are drawn on the overlay canvas above the picture in one painter registered through `addOverlayLayer` (one region in `overlay.ts`), projected through the live view camera at paint time, so they follow orbiting without waiting for the engine; part moves follow through a coalesced `measure.list` after each document change (one request in flight, one queued). Nothing is cleared before new data arrives, so nothing flickers.
- The list is a floating panel of its own above the island (the Scene page has no registry hook): rename by double-clicking a name, show or hide, remove, remove all, the document's decimals and whether new size boxes use the parts' own axes. Rows are patched by key (`patchList`), never rebuilt; hovering a row highlights its measurement in the accent colour. A measurement whose part was removed reads "Part removed" with the missing ids in its tooltip.
- Clicks reach the tool through one region of `viewport-input.ts` (`withTool`): while a mode is active a click (not a drag) is offered to the tool first, so orbiting, panning and zooming still work. The tool picks through `measure.pick` (falling back to `view.pick` on older engines), the same engine picking path the selection uses.

Strings live in `frontend/src/i18n/modules/measure/`.