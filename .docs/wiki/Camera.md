# Camera

Saved cameras, lenses and depth of field. The engine side is described in `docs/GPU-ENGINE.md` (the camera block) and `docs/FILE-FORMAT.md` (the stored fields) in the repository.

## Cameras

The **Camera** page lists the document's saved cameras; choosing one makes it the camera that renders. **Add**, **Duplicate** (the copy keeps every lens setting), **Rename** (F2 or a double click) and **Delete** (a document keeps at least one camera) are undoable.

## Lens

**Camera projection** chooses how the camera sees:

| Projection | Use |
| --- | --- |
| Perspective | the usual lens, by focal length or field of view |
| Orthographic | no perspective, sized by the view height |
| Shifted perspective | a tilt-shift view: the lens shifts across or up, so vertical lines stay vertical when you look up at a tall product |
| Fisheye | equidistant or equisolid mapping, an image circle up to 360 degrees, circular or full frame |
| Equirectangular | a full 360 by 180 degree panorama |
| Cylindrical | 360 degrees across, a normal lens vertically |

Only the settings a projection uses are shown, and a line says how many degrees (or metres) the picture covers. The viewport's quick raster modes draw the new projections as a plain perspective; the rendered view shows them exactly.

## Depth of field

Turn **Depth of field** on and set the f-number and focus distance, or let the focus follow the camera's target. **Pick focus** then a click on the product focuses exactly there (one undo step). **Keep focus** keeps the focal plane where it is relative to the target when you move the camera. **Aperture shape** is round or bladed (3 to 16 blades, with a rotation), which shapes the out-of-focus highlights; **Anamorphic squeeze** stretches them into ovals. Depth of field applies to perspective and shifted perspective; the other projections are always sharp.

## For agents

`camera.get` reports a camera with its lens and coverage, `camera.lens_kinds` lists the projections and their settings, `camera.pick_focus {x, y}` focuses at a point of the image, and `camera.duplicate` and `camera.rename` manage the list.
