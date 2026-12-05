# The UV editor

FormShot unwraps, relaxes, packs and arranges the UV sets of a part's mesh, shows seams, stretch and texel density in millimetres, and exports the layout as SVG or PNG. The engine is `native/crates/fsh-uv` (std and fsh-core only, deterministic, built for wasm32 too), the commands are the `uv` group in `native/crates/fsh-commands/src/ext/uv.rs`, the one document command they write through is `mesh.replace` in `native/crates/fsh-scene/src/mesh_replace.rs`, and the window is `frontend/src/ui/uv/`. The rationale is in the HASHOUT logs (`native/HASHOUT_LOG.md` § fsh-uv, `frontend/HASHOUT_LOG.md` § The UV editor).

## Words

| Word | Meaning |
| --- | --- |
| UV set | one of up to 4 per-vertex texture coordinate lists of a mesh; materials pick one by index |
| chart | an island of triangles joined where their UVs agree; numbered by its first triangle |
| seam | an edge where the layout is cut: the two triangles disagree on a UV at either end |
| welded vertex | the lowest vertex index with the same position bits; seams are named by pairs of these |
| stretch | per triangle, the worst-direction stretch or squash of the 3D-to-UV map against the mesh's average density; 1 is none |
| texel density | UV units per metre, shown as millimetres per UV unit and pixels per millimetre at 2048 |

UVs are stored with v up; a picture's top row is v = 1, as the renderer samples it. Several parts may show one mesh: a UV edit changes every part that shows it, and the window says so.

## Commands

Every command names one mesh by `mesh` (its key, from `scene.meshes`) or `node` (a part; texel density then follows the part's world scale) and one set by `set` (default 0). Every write is one undo step, journalled, and restarts the render; when set 0 changes on a mesh with tangents, tangents are made again from the new UVs.

| Command | Does |
| --- | --- |
| `uv.layout` | read-only: uvs, indices, chart per triangle, edge kind per corner (0 inside, 1 seam, 2 border), welded vertex per vertex, seam pairs, stretch per triangle, stats (mean and worst stretch, flipped and degenerate triangles, overlap, outside, UV units per metre, millimetres per UV unit), set count and the parts sharing the mesh; `binary` answers base64 arrays, `picture` adds the part material's base colour image |
| `uv.unwrap` | cut at `seams`, where faces meet at more than `angle` degrees (66) and, with `existing` (default), where the layout is cut now, never at `joins`; cut closed or holed charts until each is a disc; flatten each chart by least squares conformal maps; optionally relax; pack |
| `uv.relax` | as-rigid-as-possible rounds on the given `charts` (all by default), keeping each chart's UV area and centre |
| `uv.pack` | pack every chart into the unit square: scaled by 3D area for even texel density (`uniform`), turned to its smallest rectangle (`fit`) and by quarter turns (`rotate`), `margin` pixels of a `size` texture apart; mirror copies left by symmetry stay stacked |
| `uv.symmetrize` | across the plane `axis = offset` (mesh space), triangles on the receiving side take the UVs of their mirror image, so both halves share one region of the texture |
| `uv.transform` | move (`translate`), turn (`rotate`, degrees) and scale (`scale`) chosen `charts` about `pivot` (their bounds' centre by default); `merge` true merges steps until `history.barrier`, as a drag does |
| `uv.add_set` | add a set, unwrapped automatically, or zeros with `empty` |
| `uv.remove_set` | remove a set; later sets move down one index |
| `uv.copy_set` | copy set `from` over set `to`, or into a new set |
| `uv.export_layout` | a picture of the layout, `format` svg or png, `size` pixels square, `fill`, `stretch` colours, `grid`, `background`; written to `path`, or answered as `data_b64` without one |
| `mesh.replace` | the document command underneath: a mesh's data replaced in place under the same key |

An unwrap splits a vertex only where a seam needs it, appending the copy, so vertex indices and welded vertices of the rest of the mesh stay. A dispatch example:

```
{"id": "1", "name": "uv.unwrap", "args": {"node": "12", "seams": [[4, 9]], "angle": 60}}
{"id": "2", "name": "uv.pack", "args": {"node": "12", "margin": 8, "size": 2048}}
{"id": "3", "name": "uv.export_layout", "args": {"node": "12", "path": "/tmp/body-uv1.png", "size": 2048, "stretch": true}}
```

## The window

View > UV Editor... opens a floating window on the selected part.

- **Canvas**: the unit square on a checker, the part's base colour image or nothing; charts filled, seams orange, open borders dark; millimetre rulers along the top and left; an eighths grid. Wheel zooms about the pointer, middle or right drag (or Space or Alt with the left button) pans, double click or F frames.
- **Selection**: click a chart, Shift to add or remove, drag on empty space for a box, Ctrl+A for all. Drag a selected chart to move it, a corner handle to scale, the round handle above to turn (Shift snaps 15 degrees). Each drag is one undo step.
- **Toolbar**: Unwrap, Relax (the selection, or all), Pack, Symmetry with its axis, Seams, Stretch (the heatmap: blue none, yellow 1.5, red 2 and more), the background, the UV set with add, copy and remove, and Export Layout (SVG or PNG, 1024 to 4096, stretch colours, a file beside the project or a download).
- **Seams**: with Seams on, clicking an edge marks it to cut (or, on a seam, to join); the marks are kept per mesh for the session and the next Unwrap uses them.
- **Status line**: millimetres per UV unit and pixels per millimetre at 2048, mean and worst stretch with flipped triangles, overlap, chart count and seam marks, and a warning when the mesh is shared by several parts.

## Limits

- Large single charts unwrap slowly: one conformal solve over 65000 triangles took about 40 s in a debug build. Unwrapping with angle cuts or seams keeps charts small and fast.
- Automatic cuts split non-disc charts along their normals; they do not yet split charts with high stretch, so a sphere kept as one chart stretches near its poles.
- Packing places chart bounding boxes, not their outlines.
- Mesh UV sets have no names, only indices; materials choose a set by index, and removing a set shifts the later ones.
