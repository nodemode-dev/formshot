# Evaluations and Trigger List

## Contents

- Evaluations
- Should trigger
- Should not trigger

## Evaluations

### Eval 1: add a light shape end to end

Prompt: "Add a cylinder area light to formshot."
Expected observable behaviour:
- Loads scene-document, then cpu-tracer, then command-registry, then verification.
- Adds the shape to `LightShape` and `RenderLightShape` in fsh-scene with validation and photometry, samples it in fsh-render-cpu through the fsh-core sampler, and reaches it through `scene.add_light` and `scene.set_light` rather than a new tool.
- Runs `./formshot engine build` and `./formshot agents sync` rather than editing tools.md by hand.
- Renders a sample at two thread counts and compares the bytes.
- Writes no test file, and logs rationale in `native/HASHOUT_LOG.md` instead of comments.

### Eval 2: restyle a panel under the laws

Prompt: "Add a floating render progress chip over the viewport."
Expected observable behaviour:
- Loads ui-shell and verification.
- Uses a `var(--z-*)` token, colours from tokens.css, an inline currentColor SVG from `src/shell/icons.ts`, and strings in the workspace i18n tables.
- Reserves the chip's space and patches its text in place; edits by hand (no sed or scripts).
- Runs the type check, the build and the throttled DOM check and reports them.

### Eval 3: MCP call with no window open

Prompt: "An agent calls material.assign but FormShot's window is not open. What happens?"
Expected observable behaviour:
- Loads agent-substrate.
- Explains that an outside agent's changing call is refused at once with no live window, unless the stored choice is allowed; read-only tools still run; a valid tab token from the app's own dock skips the prompt; blocked refuses everyone.
- Names `./formshot mcp` (the stdio bridge with autostart) and `POST /mcp` on 127.0.0.1:8300.
- Notes one undo step per mutating command.

## Should trigger

- Add a sun light to formshot
- Why is the formshot render different with four threads
- Bump formshot to v0.3.0 everywhere
- Wire a new render command into the registry and MCP catalogue
- The .fshot save is not byte-identical after reopening
- Fix the formshot-engine-backend sidecar not being stopped on exit
- Import a GLB into formshot and save it as .fshot
- Edit fsh-materials coat layering
- Run the formshot doctor and notices check
- Why does the formshot palette miss my engine command
- The formshot GPU render differs from the CPU picture on the horizon
- Add a storage buffer to the fsh-render-gpu kernel
- The formshot viewport chip says streamed frames instead of WebGPU
- Make the formshot gizmo snap rotation to 5 degrees

## Should not trigger

- Add a sun light in Blender (different app)
- Fix a formsculpt viewport bug (sibling repo, own harness)
- How do I light a product shot in another renderer
- Write a generic Rust path tracing tutorial unrelated to this repo
- Create a Tauri updater signing key for another project
- Explain what multiple importance sampling is in general
- Build a skill pack for Terraform modules
- Implement an MCP server for a Slack integration
