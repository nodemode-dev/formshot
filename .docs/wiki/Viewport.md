# Viewport

The viewport in the middle of the workspace has four shading modes: Rendered (the path tracer), Material preview, Solid and Wireframe. The last three are drawn in the window with WebGL2 from the engine's mesh listing, so they respond at once. The full description is `docs/VIEWPORT.md` in the repository.

## Working in it

- **Select.** Click a part; Shift adds, Ctrl toggles, Ctrl+Shift removes, Alt or a double click takes the whole group. Box-select with Shift or Ctrl and a left drag in the FormShot navigation preset. The selection is outlined in every mode.
- **Move.** The gizmo has universal (Q), move (W), rotate (E) and scale (R) modes in world or local space; hold Ctrl to snap. A drag is one undo step.
- **Look.** Left drag orbits, middle or right drag pans, the wheel zooms, Alt and the wheel change the focal length; other navigation presets, a trackpad and touch are supported. F frames the selection, Shift+F everything, Home resets the camera, Alt+Mod+1 to 6 give the six views, O toggles the rule-of-thirds guide.
- **Place labels.** With a label selected in the Material page, its footprint is drawn on the part: drag inside it to slide, a corner to scale, the round handle to turn, Ctrl to snap. It takes the press before the gizmo, so it can be dragged even under the gizmo of its part. Dropping an image file on a part prints it there as a label. See [Editors](Editors).
- **Present.** F5 shows the path-traced picture alone on black with a strip for shots and configurations; Esc leaves, with the document unchanged. See [Editors](Editors).

## The path tracer while you work

While the camera moves, the engine renders single-sample passes at a reduced resolution, then climbs back to full resolution and keeps refining once you stop. The chip says Moving, Refining or Settled, which device is drawing, and, when the window is not drawing the path tracer itself, why. The island menu chooses the device, the viewport quality (smooth, balanced, sharp) and adaptive sampling.

## Two ways to show the path tracer

- **Streamed frames.** The engine renders natively, on the processor or a graphics card, and the window shows its frames. This always works and is what the window uses today.
- **In the window.** With the browser engine built (`./formshot engine wasm`) and WebGPU available, the window can run the GPU path tracer itself on a copy of the document. It has 45 s to compile and finish its first pass; if it cannot, or its device is lost, the window switches to streamed frames and remembers why for the tab. After its first pass it also checks a small view against the CPU path tracer; if the two disagree, WebGPU stays off on that computer and the device menu says why. Choosing a device in the island menu switches the viewport to streamed frames from that device. `?gpuview=streamed` or `?gpuview=window` in the address overrides the automatic choice. The window develops its picture like the engine (grading, effects, AgX and ACES), but shows PBR Neutral for an OpenColorIO choice for now.

The in-window path tracer has not drawn a frame on any machine yet: the software WebGPU available for testing runs out of memory compiling the kernel, and no browser with a real graphics card was tried. Region render works with the GPU engine: choose Render Region in the island menu and drag a rectangle; on the processor the engine answers that regions are not supported on that device yet and renders the whole frame.
