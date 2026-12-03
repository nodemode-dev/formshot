# GPU Engine

`native/crates/fsh-render-gpu` is the GPU path tracer: wgpu 30 compute shaders in WGSL, one megakernel in which one invocation is one pixel taking its samples. The full description, with every buffer layout and the shader module map, is `docs/GPU-ENGINE.md` in the repository; this page is the short version.

## How it is built

- **Same paths as the CPU.** The same sampler, draw order, BSDF (with the same energy tables), light, environment and emissive tables as `fsh-render-cpu`. The CPU engine is the specification: changes land there first.
- **Two traversal paths.** FormShot's own BVH, flattened into storage buffers, runs wherever compute runs. Hardware ray queries are used where the adapter offers them, and their hits are refined to match the software path exactly. `FORMSHOT_GPU_TRAVERSAL=software|hardware|auto` forces a choice.
- **Materials are data.** Changing a material writes a record; it never compiles a shader. Texture slots, graphs and labels are a small program the kernel interprets, stored with the textures' pixels in the float table; a scene with no such material leaves the interpreter out. Thin film and dispersion are part of the record. Switching adaptive sampling is a flag in the frame uniform and never compiles one either.
- **Render region.** `render.region` limits passes and sample statistics to a rectangle of the image; the rest keeps its samples. The CPU engine does not have this yet and says so.
- **Eight storage buffers.** The scene fits the WebGPU default limit: nodes, triangles, vertex normals, instances, materials, lights, one float table (environment, BSDF energy, textures, programs, emissive and lighting blocks) and the film. New data goes into the float table or a uniform, never into a new binding: light shaping, IES profiles and light links are a lighting block in the table, and render passes are extra records after each pixel in the film.
- **Override constants.** Six constants leave out code a scene does not need: lamps, the shadow catcher, authored normals, material programs, render passes and the lighting block.
- **Bands and budgets.** The film is split into row bands that fit one storage binding, and each pass into dispatches of about 0.1 s, so the operating system's GPU watchdog is never tripped.

## Shader modules

`bindings`, `math`, `features` and `sampler` are the base; `traverse_common`, `traverse_sw` and `traverse_hw` (selected through the one-line `trace` and `trace_hw`) do traversal; `camera` (every projection and aperture), `env`, `surface`, `lights`, `catcher`, `bsdf_tables` and `bsdf` are ported from the CPU engine; `lighting` reads the lighting block; `texture`, `procedural` and `program` sample textures, compute the procedural patterns and run material programs; `integrator` holds the path loop; `kernel` is the megakernel entry, `adaptive` the adaptive-sampling pass, and `plumbing` a minimal smoke kernel.

## Measured

At 320 by 240 and 16 samples, against the CPU: mean absolute differences of 0.00000 to 0.00003 with the software traversal on lavapipe and llvmpipe, 0.000001 to 0.000051 with ray queries on lavapipe. BSDF parity over 52,000 cases on four software routes: within 7.8e-3 relative, every larger case a near-delta lobe where the CPU itself is that sensitive.

## Running it without a graphics card

Install Mesa's lavapipe (`mesa-vulkan-drivers` on Debian and Ubuntu) and run with `VK_ICD_FILENAMES` pointing at its `lvp_icd` JSON file; `./formshot cli devices` then lists a Vulkan adapter with ray queries. Without it, Mesa's llvmpipe may still offer OpenGL. Software rendering is slow and only proves the picture matches.

## Not run

Physical graphics cards, Metal, Direct3D 12, ray-tracing hardware, and the full kernel in a browser (software WebGPU runs out of memory compiling it).
