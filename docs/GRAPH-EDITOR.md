# The node editor

The node editor is the window where a material's graph is built and changed: nodes, the wires between them and the material output they drive. It opens from the Material page (Edit graph) as an overlay window that can be moved and resized, and it sends every finished gesture to the engine as one `material.set_graph`, so each edit is one undo step. The window is in `frontend/src/ui/graph/`, the commands it adds in `native/crates/fsh-commands/src/ext/graph.rs`. The graph's data and node kinds are described in [`MATERIALS.md`](MATERIALS.md); the rationale is in the HASHOUT logs.

## Layout

```
+--------------------------------------------------------------+
| Node editor: <material>            add  frame  tidy  ?  x    |
+----------------+---------------------------------------------+
| [=] search     |                                             |
| live preview   |   canvas: nodes, wires, material output     |
| Light: Studio  |                                             |
| Inputs ...     |                                             |
| Patterns ...   |                                             |
| Setups     +   |                                             |
+----------------+---------------------------------------------+
| status, Revert                          N nodes, M links 100% |
+--------------------------------------------------------------+
```

The browser on the left is 248 px wide, or a 36 px rail when collapsed (T or its button). Its width never changes while content loads, so nothing on screen moves; collapsing it shifts the view by the same amount, so the nodes stay where they were.

## Adding nodes

| Where | How |
| --- | --- |
| Add menu | Tab or Shift+A at the pointer, the + button, or a right click on the canvas |
| Browser | double-click a row, Enter on a row, or drag it onto the canvas |
| Browser search | Mod+F or /, type, Enter adds the first result at the canvas centre |
| A dropped wire | drag from a socket and let go on empty canvas: the add menu opens with only the nodes that can connect there, and the new node is linked |

With nothing typed the menu and the browser list node kinds by category. Typing also reaches the operations inside nodes: "multiply" offers Multiply (Math), already set to multiply; "noise" offers Noise and Fractal noise; "rings" offers the wave node set to rings. Each result names the operation and, on the right, the node kind. The searched settings are the math operation, the gradient and wave shapes, the wave profile, and the voronoi feature and metric; a colour constant is offered as "Colour".

## Wires

Drag from an output to an input, or from an input back to an output. Sockets that cannot take the wire dim while dragging, and the status line says why (a type that does not convert, a loop, a node feeding itself). Dragging a linked input away picks its wire up; dropping it on empty canvas disconnects it. L on a focused node lists every connection it could make or break.

A node with no links, dragged from the browser or moved on the canvas, is inserted into the wire under the pointer when it has an input for the wire's type and an output the wire's end takes; the wire shows in the accent colour while the drop would insert.

## Setups

A setup is several linked nodes added in one step. FormShot ships six:

| Setup | Nodes |
| --- | --- |
| Tiled texture with scale | Mapping (scale 4) into Image texture, colour to base colour |
| Noise into colour ramp | Noise into a two-stop Colour ramp, to base colour |
| Fine bumps from fractal noise | Fractal noise into Bump, to normal |
| Roughness variation | Noise, multiply by 0.3, add 0.25, to specular roughness |
| Cells with dark edges | Voronoi cell edges into a Colour ramp, to base colour |
| Two colours by checker | Checker driving the factor of a Mix of two colours, to base colour |

A setup's outputs are connected only to material inputs that nothing drives yet. Save Selection as Setup (the + beside Setups) keeps the selected nodes, the links between them and the material inputs they drive as one of your setups, in `<user data>/formshot/graph/setups.json` (`FORMSHOT_USER_DATA` moves the folder); your setups have a remove button. Setups belong to you, not to the document, so saving or removing one is not an undo step.

## Layout and Tidy

Node positions are part of the document: each node's `position` in the graph JSON, saved in the `.fshot` file. The output node's place and the zoom are kept for the window session only.

A graph nobody arranged (two or more nodes all at the same position, as a graph written by an agent without positions arrives) is laid out when the editor shows it. That layout is not written by itself: opening the editor never adds an undo step, and the positions are saved with the next edit. Tidy (Shift+T or its button) lays out the current graph and saves it as one undo step. The layout puts each node in a column by how far it is from the output, columns to the left of the output node, ordered so wires cross as little as a simple pass allows.

## The live preview

The box at the top of the browser shows the material on a ball under the neutral studio or under the scene's environment (Light). The engine renders it on its own worker with the CPU tracer and the denoiser, never on the live render, after each finished edit (450 ms after the last one), and the window asks for it without blocking: the picture is replaced only when the new one has decoded, and the box keeps its size while it waits.

| Command | Arguments | Answer |
| --- | --- | --- |
| `graph.preview` | `key`, `size` 64 to 512 (256), `samples` 1 to 256 (32), `environment` studio or document, `wait_ms` 0 to 30000 (0) | `hash`, `state` (queued, rendering, ready, failed, dropped), `png_base64` when ready, `error` when failed |
| `graph.setups` | none | `setups`: `id`, `name`, `builtin`, `graph` |
| `graph.setup_save` | `name`, `graph` (nodes, links, optional outputs) | `id` (`user/<n>`), `setups` |
| `graph.setup_remove` | `id` of a user setup | `setups` |

A newer `graph.preview` replaces a queued one and stops a running render of an older version; answers are kept by a hash of the material, its textures, the light, size and samples, so asking again for an unchanged material answers at once. The WebAssembly engine has no preview.

## Keys

| Keys | Action |
| --- | --- |
| Tab, Shift+A | add a node at the pointer |
| Mod+F, / | search nodes, operations and setups |
| T | show or hide the node browser |
| Shift+T | tidy the graph |
| L | connect or disconnect the focused node |
| Delete, Backspace, X | delete the selected nodes |
| Mod+C, Mod+X, Mod+V, Mod+D | copy, cut, paste (also into another material), duplicate |
| Mod+A | select every node |
| F, Home | frame all nodes |
| Mod+=, Mod+-, Mod+0 | zoom in, out, to 100% |
| arrows, Shift+arrows | move focus to the nearest node, move the selected nodes |
| Enter, Escape | edit the focused node, go back |
| Space (hold), middle drag | pan |
| ? | show the keys |
| Mod+Z, Shift+Mod+Z | undo and redo (the app's keys) |

## Undo

Every gesture is one `material.set_graph` and so one undo step: adding (from the menu, the browser, a dropped wire or a setup), connecting, disconnecting, moving, inserting onto a wire, deleting, pasting and Tidy. A value drag sends merged changes while it runs and closes them with `history.barrier`, so the whole drag is one step. A graph the engine refuses stays on screen with the failing nodes badged and the wire dashed red, and Revert goes back to the last graph it accepted. When something else changes the material (undo, an agent, another page), the editor reads the graph again and patches only what changed.
