# FormShot Link for Blender

FormShot Link is a Blender add-on (Blender 4.2 and later) that keeps a FormShot scene in step with a Blender scene. It sends evaluated meshes, their placement, a first material per part and custom properties to FormShot running on the same computer, can keep sending changes while you model, and can drive FormShot's camera from Blender. It speaks FormShot's local scripting channel and the live link messages described in [`docs/LIVE-LINK.md`](../../docs/LIVE-LINK.md) and [`docs/SCRIPTING.md`](../../docs/SCRIPTING.md).

```
integrations/blender/
  README.md                 this file
  HASHOUT_LOG.md            rationale and what was run
  formshot_link/            the add-on (copy or zip this folder)
    __init__.py             bl_info, register and unregister; imports nothing from Blender at import time
    blender_manifest.toml   the Blender 4.2 extension manifest
    channel.py              discovery file and loopback socket client (standard library only)
    sync.py                 live link messages from plain scene data (standard library only)
    blender.py              the Blender side: scene reading, operators, panel, handlers, timer
```

## Install

Make a zip of the add-on folder with the licence beside it:

```
cd integrations/blender/formshot_link
zip -r ../formshot_link.zip . -x '__pycache__/*'
zip -j ../formshot_link.zip ../../../LICENSE
```

In Blender, Edit > Preferences > Get Extensions, the menu at the top right, Install from Disk, and pick `formshot_link.zip`. The same zip installs as a legacy add-on (Add-ons > Install from Disk) on builds that offer it. For development, link or copy the `formshot_link` folder into Blender's user extensions or add-ons folder.

## Use

Start FormShot (the window, `./formshot serve`, or `./formshot serve --headless`). In Blender, open the 3D viewport's sidebar (N) and the FormShot tab.

| Control | What it does |
| --- | --- |
| Connect | Reads the discovery file, connects, says hello and opens the link (`link.hello`) |
| Send All | Sends every visible object as one complete sync: FormShot hides parts of this link that are no longer in the scene |
| Send Selected | Sends the selected objects only; nothing else is hidden |
| Auto Sync | After a quarter second without edits, sends what changed (new, moved, reshaped, hidden or deleted objects, changed custom properties). Scope Scene keeps every visible object in step, Sent only the objects already sent |
| Mirror Camera | Drives FormShot's active camera from the scene camera or the 3D viewport's view |
| Source | The link's name in FormShot; empty uses `blender:<file name>`. One source is one group of parts in FormShot |

Connect is optional: Send All and Send Selected connect first when needed. Every sync is one undo step in FormShot. A send whose meshes did not change goes out as placement only.

## What is sent

- **Objects.** Mesh, curve, surface, metaball and text objects, as Blender evaluates them (modifiers and geometry nodes applied), plus the objects that collection instances and instancing produce. Lights, cameras and empties are not parts.
- **Keys.** Each object gets a stable key, kept in the custom property `formshot_link_key` so it survives saving and reopening the file. A duplicated object carries its original's key; the add-on notices and gives the copy a new one. Objects from linked libraries are keyed by name. Instances are keyed by their instancer and Blender's persistent instance id.
- **Placement.** World matrices, converted from Blender's Z up to FormShot's Y up (x, z, -y) and from scene units to metres with the scene's unit scale, column-major. The mesh stays in the object's own coordinates, so no vertex is rewritten for the axis change.
- **Meshes.** Triangles from Blender's loop triangles with one vertex per face corner, so split normals, flat shading and UV seams arrive as Blender shows them. Corner normals, the active UV map (v flipped to point down), little-endian float32 and uint32 buffers in base64. An object with several materials is split into one part per used material slot (keys `<key>`, `<key>#<slot>`); slot indices above the object's slot count use its last slot, as Blender does.
- **Materials.** From the Principled BSDF that drives the material output (or the first one in the material): base colour, metallic, roughness, alpha as opacity, emission colour times strength. A socket driven by a texture falls back to the material's viewport colour, metallic and roughness. FormShot applies a material only when the part first arrives; after that the part's material, name, labels and visibility belong to FormShot.
- **Metadata.** The object's custom properties as text (lists and groups as JSON), except names starting with `_`, `link.` or `source.` and the key property.
- **Camera.** Position, a target along the view direction at the focus distance (scene camera) or the view distance (viewport), focal length, and the horizontal sensor width (the scene camera's sensor fit and the render's aspect are taken into account; the viewport uses 72 mm, Blender's own viewport sensor). Sent at most 20 times a second and only when it changed.

## Protocol in short

The add-on reads `<home>/.formshot/scripting.json` (`FORMSHOT_HOME` if set, else the user's home), connects to `127.0.0.1:<port>` and writes one JSON object per line, every one carrying `id`, `token` and `op`: `hello`, then `link.hello {source, client, protocol}`, then `link.sync {source, label, txn, complete, upserts, deletes}` and `link.camera {source, position, target, focal_length_mm, sensor_width_mm}`. Replies are matched by `id`; a sync answers while the next edits are made, and Auto Sync waits for the previous answer before sending again. `txn` is the time in milliseconds, kept increasing, so a new Blender session never sends a number older than the last one FormShot applied. A refused sync makes the next send a full one. The token is never shown or logged.

`channel.py` and `sync.py` import only the Python standard library and can be used without Blender, for example by another modelling tool's script or to replay recorded data.

## Licence

The add-on is FormShot's own code under the Apache License 2.0, like the rest of the repository (`LICENSE` at the root). It contains no code, text or assets from Blender.

- **Blender's API is imported only at run time, inside Blender.** `__init__.py` imports nothing from Blender; `register()` imports `blender.py`, the one module that uses `bpy`, when Blender loads the add-on. `channel.py` and `sync.py` use only the standard library.
- **FormShot never links or ships Blender.** The engine, the service and the window do not import `bpy` or any Blender library, and nothing of Blender is in the repository, an installer or a requirements file. The add-on and FormShot are separate programs that talk over a loopback socket in JSON lines.
- **Running the add-on inside Blender.** Blender is licensed GPL-2.0-or-later, and its project treats add-ons that use its Python API as works that run inside Blender. Apache-2.0 is compatible with GPL-3.0, so this add-on can be loaded into Blender and passed on together with Blender under GPL-3.0-or-later terms by anyone who does so, while its source stays available from this repository under Apache-2.0.
- **Blender's extension site** has its own licence rules for listed add-ons; listing the add-on there is a separate decision.

## Limits

- Hair curves, point clouds, volumes, grease pencil and lights are not sent; FormShot's own studio lights the scene.
- Image textures are not sent: a textured base colour falls back to the material's viewport colour. Dress the part in FormShot.
- One sync is one line of at most 64 MiB; a scene larger than that has to be sent in parts with Send Selected.
- The viewport camera is the first 3D viewport found; orthographic views are sent with their lens as a perspective camera.
