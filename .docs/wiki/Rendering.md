# Rendering

FormShot has two path tracers that make the same picture. The CPU path tracer is the reference; the GPU path tracer follows it sample for sample and must agree with it within a mean absolute difference of 0.005 at equal samples. On the four test scenes they agree within 0.00006.

## Choosing a device

```bash
./formshot cli devices                                   # cpu and one gpu:<n> per graphics adapter
./formshot render model.glb out.png --device gpu         # cpu (default), gpu (the best card) or gpu:<n>
./formshot cli bench                                     # every device on the sample scene: time, rays, difference from the CPU
```

In the window the device is chosen in Preferences > Rendering (kept for this computer) or in the viewport's island menu (this session only). The same commands are open to agents: `render.devices` and `render.set_device {id}`.

## When the graphics card cannot render

The engine falls back to the processor and says why, in the command line's `note:` line, in `render.status` and in the viewport chip:

- the scene is too large for the card, or asks for something the GPU picture would get wrong: the processor renders it, and the card takes over again when the scene fits;
- the card fails to start: the processor takes over;
- the card is lost or errors while rendering: the processor finishes the picture, and that card is listed as unavailable for the rest of the session.

## Adaptive sampling and quality

Adaptive sampling stops spending samples on pixels that are already clean, so noisy ones get them; it is on by default for the viewport and switchable in Preferences > Rendering. On the GPU engine switching it is a flag, so it never recompiles the kernel. Viewport quality (smooth, balanced, sharp) sets how far the resolution drops while the camera moves. Changing a material on the CPU engine restarts only the part of the picture around the parts that use it.

## Crash recovery

The engine keeps a journal of every change in the data folder's `sessions` folder. After a crash, `file.recover_list` lists the sessions left behind and `file.recover {session}` brings one back with its undo history. These are commands (palette, MCP, `formshot-engine dispatch`); there is no recovery dialog yet.

## Known limits

- GPU rendering has been verified only on software Vulkan (lavapipe, SwiftShader) and software OpenGL (llvmpipe), not on a physical graphics card.
- Metal and Direct3D 12 have not been run.
- Hardware ray queries have run only on a software implementation, never on ray-tracing hardware.
- The path tracer in the window (WebGPU) has not drawn a frame anywhere yet: the software WebGPU compiler runs out of memory on the kernel. The window uses streamed frames unless a real GPU proves otherwise.
- Region render (`render.region`) works on the GPU engine only; on the processor it answers that regions are not supported on that device yet and the whole picture renders.
- The Tauri desktop build has not been run.

More detail: [GPU Engine](GPU-Engine), [Viewport](Viewport), and `docs/GPU-ENGINE.md` in the repository. Final pictures, passes and the render queue are on [Rendering and Output](Rendering-and-Output); denoisers on [Denoising](Denoising).
