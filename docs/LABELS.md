# Labels

A designer prints artwork on the product: a logo on a bottle, a rating plate on a housing, a sticker on a box. In FormShot that artwork is a label, an image projected onto the parts wearing a material, kept in the document with the material and placed by hand in the viewport.

The label as data, its compiled program and the four document commands are described in [`MATERIALS.md`](MATERIALS.md) (section Labels). This page describes how a label is placed and edited in the window.

## What a label is, in short

`fsh-scene/src/labels.rs` holds each label in the object space of the parts wearing its material: `origin` (its centre on the surface), `normal` (the direction it is projected along), `up` (the image's top before rotation), `size` (width and height in metres), `rotation` (radians about the normal, counter-clockwise seen from the front) and `depth` (the thickness of the projection volume, centred on the origin). The frame is right = up x normal, so the image reads unmirrored from the front. There is one projection, a planar box along the normal: the window offers no projection choice because the engine has no other one.

Because a label lives in object space, a material worn by several parts prints its labels on each of them at the same place in each part's own space, and a label follows its part when the part moves.

## The Labels section

The Labels section of the Material page (`frontend/src/ui/labels/index.ts`) lists the shown material's labels in print order and edits the selected one: name, image, width and height in millimetres (with a proportions lock), rotation in degrees, depth, opacity, printing on both sides and its own roughness and metalness. Add from Image picks an image and adds a label of 100 mm width; Place on Surface takes one click on a part and puts the label there. Reordering, hiding and removing are in each row. Scrubbing a field is one undo step.

## Placing in the viewport

While a label is selected in the section and the section is on screen, the viewport draws the label's footprint on every visible part wearing the material: the projected rectangle, lightly filled, an arrow from its centre to the middle of its top edge (the image's up), a square handle at each corner and a round rotate handle a little beyond the top edge. It is drawn on the overlay canvas through the same live camera as the gizmo and the measurements, so it follows orbiting, panning and zooming at once, before the engine's picture catches up. A footprint on a face turned away from the camera is drawn dashed and has no handles.

- **Slide.** Drag inside the footprint to move the label over the surface. Each animation frame at most one `view.pick` is asked under the pointer (kept at the same offset from the label's centre as where the drag began); the hit's point and normal become the new origin and normal in the part's object space. Up is carried from the old normal to the new one by the smallest rotation and then laid flat on the surface, so it turns smoothly around a cylinder or a sphere instead of snapping to a world axis. The pointer may cross onto another part wearing the material; over the background or a part with another material the label stays where it was.
- **Scale.** Drag a corner handle. The opposite corner does not stay put: the label keeps its centre and grows or shrinks on both sides, its width and height following the pointer's distance from the centre along the label's own axes. Shift keeps the proportions.
- **Rotate.** Drag the round handle around the centre.
- **Snap.** Hold Ctrl (Command on macOS) while dragging. A slide rounds the origin to whole millimetres in the part's object space along the two axes that lie most across the surface (the axis closest to the normal is left alone, so the label stays on a flat face) and lands on the part's bounds centre line when it is within 10 pixels of it; the centre comes from `view.bounds` of the part. Scale rounds width and height to whole millimetres (with Shift, the width, the height following the proportions). Rotate snaps to 15 degree steps. Pressing or releasing Ctrl or Shift during a drag applies at once.
- **Cancel.** Escape during a drag puts the label back where it began.

The section's fields follow every step of a drag. The cursor shows what a press would do (move, a resize arrow along the corner's diagonal on screen, a hand on the rotate handle).

### One drag, one undo step

A drag sends `history.barrier` when it begins, then `material.label_set` with only the changed fields at most once per frame (the next waits for the previous answer, and edits in between are merged into it), then the last change and one `history.barrier` when the pointer is released. The engine merges consecutive `label_set` calls on the same label (its merge key is the material and the label id), so the whole drag is one entry in the history and one Undo puts it back. Escape waits for what is in flight, then sends `history.undo` once if any `label_set` was applied (the entry holds only this drag, because of the opening barrier), and the barrier; when the engine has no undo it sends the starting values instead. `render.interaction` is on for the length of a drag, as for the gizmo. A second drag may start while the first is still finishing; its work waits behind the first's in the same queue.

A label's handles and body take the press before the transform gizmo does, so a label lying under the gizmo of its selected part can still be dragged; the gizmo works everywhere outside the footprint. A pick request (Pick focus and other one-click picks) and an armed region come first, and nothing is taken while the measure tool is active.

## Dropping an image on a part

Dropping an image file (PNG, JPEG, HDR or EXR) onto a part in the viewport prints it there as a label:

1. `view.pick` at the drop point names the part, the point and the normal; the part's material carries the label. A drop on the background or on a part without a material only says so on the status line.
2. In a browser the file is uploaded through `POST /api/textures`; in the desktop app the dropped path is used as it is.
3. `material.label_add` adds the label with the image (`path`), its name from the file name, the placement in the part's object space (up from world +Y, or world -Z on faces that point up or down, as Place on Surface does) and a width of half the part's bounding radius, between 5 mm and 100 mm, at the image's proportions when they are known; then `history.barrier`. Each dropped image is one undo step.
4. The part is selected, so the Material page shows its material, and the new label is selected in the section. On the desktop the image's size is read by the engine afterwards and the section corrects the height to the image's proportions in a second step.

Model files dropped anywhere keep importing as before. In the browser the labels module takes the drop in a capture listener only when every file is an image and the drop is inside the viewport, and marks it handled, which the import drop zone already respects. In the desktop app the import drop zone asks `claimNativeDrop` claimants before importing.

## Where it lives

| File | Role |
| --- | --- |
| `frontend/src/ui/labels/index.ts` | the Labels section; publishes the selected label as the viewport's focus, follows drags live, selects a dropped label |
| `frontend/src/ui/labels/focus.ts` | the shared state between the section and the viewport: the focused label, drags in progress, the label to select next |
| `frontend/src/ui/labels/footprint.ts` | geometry: the parts wearing a material, projection, the footprint and its handles, plane hits, the carried up, snapping |
| `frontend/src/ui/labels/tool.ts` | the viewport tool: the overlay painter, hover cursors, the grab (slide, scale, rotate), the send queue and Escape |
| `frontend/src/ui/labels/drop.ts` | image drops on a part, browser and desktop |
| `frontend/src/ui/viewport-input.ts` | `addViewportGrab` (a press the viewport hands to a module before the gizmo) and the tool's mount beside the measure tool |
| `frontend/src/ui/import/drop.ts` | `claimNativeDrop` for desktop path drops |

## Not built

- Projections other than the planar box (the engine has one).
- A footprint that bends with a curved surface: the outline is the flat rectangle in the label's plane, while the print itself wraps within the projection depth.
- The import drop card still reads "Drop to import into the scene" while an image is dragged over the viewport.
- Fisheye, equirectangular and cylindrical cameras: the footprint is projected as a pinhole or orthographic camera.
