# CAD and Hand-offs

## STEP and IGES

STEP and IGES files are opened by FormCAD's kernel worker, a separate program built on OpenCascade. FormShot does not include it: download it once from **Preferences > CAD Import** (or the Download line in the import sheet, or `./formshot cad fetch`). The download is checked file by file against a published record before it is installed in your cache folder. `./formshot cad status` tells whether it is there.

- **Quality.** Draft, Medium (default), High, Ultra, or Custom (the largest gap between the mesh and the surface as a share of the model's size, and an angle). The default is set on the CAD Import page.
- **What comes in.** Assemblies as groups, one part per body, colours as materials (face colours of STEP files and solid colours of IGES files are read from the file itself), identical bodies sharing one mesh. The STEP or IGES file is kept inside the project.
- **Re-tessellate.** **Scene > Re-tessellate CAD Parts** rebuilds the selected CAD parts, or all of them, at another quality. Each part keeps its name, position, material, visibility and selection, and it is one undo step.
- **Limits.** The worker reports no progress inside one body, so a big file waits on one step. Starting the worker can take a while on a busy machine; FormShot waits up to 120 s for it (`FORMSHOT_CAD_HELLO_TIMEOUT` changes that). Only tested on Linux.

## Hand-offs from the Form apps

FormShot picks up what the other Form apps hand over:

- **FormSculpt** and **FormFabric** send models through their GoF folder; FormShot takes the entries meant for any app.
- **FormBlocks** sends brick models through the same GoF folder with its Send to FormShot (Ctrl+Shift+E), and starts FormShot with the model; its Keep in Sync sends every change, which arrives without a prompt once FormBlocks is always allowed. Try **ABS, moulded brick** from the Plastic presets on them.
- **FormSurface** exports painted maps (in its own names or any of its templates, with texture sets and UDIM tiles) and its OBJ; FormShot puts the maps on the matching materials as textures with the right roles.
- **FormCAD** models (GLB, 3MF) arrive with their title and design unit; its STEP files go through the CAD worker.

While the FormShot window is open, the service watches those folders. Nothing comes in on its own: each arrival asks **Decline**, **Open once** or **Always allow** for that app, and whether to add it to this document or open it as a new one. **Preferences > Hand-offs** keeps the choice per app (ask, always, block) and shows the watched folders. **File > Open a Hand-off** lists everything waiting. A hand-off is one undo step, and every node records which app it came from. Agents use the same `handoff.inspect` and `handoff.open` tools, under the same consent as any other change.
