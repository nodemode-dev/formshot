# FormShot

The Form family's 3D product renderer. Start with [Getting Started](Getting-Started), then [Architecture](Architecture), [Rendering](Rendering), [GPU Engine](GPU-Engine) and [Viewport](Viewport).

At 0.2.0 the repository held the shell (launcher, service, window, desktop shell and agent dock), the document and its `.fshot` project file, the CPU path tracer and the command line render. The GPU tracer (0.3.0) and the live viewport (0.4.0) have since landed in the tree: a GPU path tracer that matches the CPU picture, device choice with a fallback to the processor, WebGL2 raster modes with selection and a gizmo, and an optional engine in the window through WebAssembly and WebGPU. FormShot is unreleased.

GPU rendering has run only on software drivers (Vulkan through lavapipe and SwiftShader, OpenGL through llvmpipe), and the path tracer in the window has not drawn a frame yet; the window shows streamed frames from the engine instead. [Rendering](Rendering) lists every known limit.
