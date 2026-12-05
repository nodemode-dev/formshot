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
- Notes the exception: when `./formshot mcp` finds no service it starts a headless one (`./formshot serve --headless`), which has no window to ask and follows the setting `agents.headless` (allow by default) and the allowed folders instead, and that `material.assign` is then reached through `formshot_run` in the standard profile.
- Names `./formshot mcp` (the stdio bridge with autostart) and `POST /mcp` on 127.0.0.1:8300.
- Notes one undo step per mutating command.

### Eval 4: a UV command that keeps undo whole

Prompt: "Add a uv.straighten command to formshot that lines up a chart's border with the U axis."
Expected observable behaviour:
- Loads editors, then command-registry, then verification.
- Puts the algorithm in fsh-uv (fsh-core only, deterministic, no new dependency) and the command in `fsh-commands/src/ext/uv.rs` with a description and JSON schema in `COMMANDS`.
- Writes the result through `mesh.replace`, not a new document command, and remakes tangents when set 0 changes.
- Checks `cargo check --target wasm32-unknown-unknown -p fsh-uv`, runs the command through `formshot-engine dispatch`, reads `uv.layout` stats before and after, and shows one `history.undo` restoring the mesh exactly.
- Updates `docs/UV-EDITOR.md` and logs rationale in `native/HASHOUT_LOG.md` § fsh-uv.

### Eval 5: carry a new material field through export

Prompt: "formshot's GLB export drops the coat tint; carry it where the format can and say where it cannot."
Expected observable behaviour:
- Loads exchange, then io-formats.
- Maps the field once in `fsh-commands/src/exchange/build.rs` (or `maps.rs`) onto `ExportScene`, not in the GLB writer by reading the document.
- Adds a sentence to `warnings` for each format that cannot hold it and updates the table in `docs/EXPORT.md`.
- Validates the GLB with the Khronos glTF validator, reruns the round trip render comparison with and without the FormShot JSON, and shows two exports of one document with equal hashes.

### Eval 6: presentation leaves the document untouched

Prompt: "After leaving formshot's presentation mode the project shows as modified. Fix it."
Expected observable behaviour:
- Loads editors, then ui-shell.
- Traces `frontend/src/ui/present/session.ts`: `history.begin_group` on entering, `history.abandon_group` until the depth returns on leaving, selection and time restored.
- Keeps the chrome hidden by flags without rebuilding regions and reports layout shift measured with the CPU throttled 4x.
- Shows the undo list, redo list and dirty flag equal before entering and after leaving.

### Eval 7: a damaged USDZ

Prompt: "Importing this USDZ crashes the formshot engine."
Expected observable behaviour:
- Loads exchange.
- Looks in `fsh-io/src/usd/usdz.rs` and `usdc/read.rs` for a count or offset used before it was checked, and fixes it so the file gives `malformed` or `unsupported` with a sentence.
- Runs thousands of truncated and bit-flipped copies from a scratch folder outside the repo and reports zero panics; adds no test file.

### Eval 8: a worker that draws a different picture

Prompt: "A farm picture from the formshot worker differs from the local render of the same shot."
Expected observable behaviour:
- Loads render-farm, then command-registry or io-formats as the finding needs.
- Starts two workers on separate loopback addresses with their own `FORMSHOT_HOME`, renders the shot through `formshot-engine farm submit` and through `formshot-engine render` with the same flags, and compares the files with `cmp`.
- Looks first at the job's selectors in `fsh-cli/src/worker_cli.rs` against `setups.rs` and at the bundle's rewritten references, not at the tracer.
- Never prints, logs or searches for the token except to check that its hex appears in no log; adds no test file.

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
- The formshot UV editor packs charts with too much margin
- Add a setup to the formshot graph editor's browser
- A rebound shortcut in formshot still shows the old key cap in the menu
- Save my formshot panel layout as a workspace
- Export the formshot document as USDZ for AR
- The GLB export from formshot fails the glTF validator
- Make the formshot web configurator open from file://
- formshot's spin viewer sprite sheet is too large
- Import an IFC building model into formshot
- A Rhino 3DM file imports with missing parts in formshot
- Import a MaterialX material into formshot
- Send a formshot batch of every shot to two worker machines
- The formshot worker accepts a dispatcher that has a different farm token
- Let a formshot worker listen on the local network
- Add a name token to the farm.submit job names in formshot

## Should not trigger

- Add a sun light in Blender (different app)
- Fix a formsculpt viewport bug (sibling repo, own harness)
- How do I light a product shot in another renderer
- Write a generic Rust path tracing tutorial unrelated to this repo
- Create a Tauri updater signing key for another project
- Explain what multiple importance sampling is in general
- Build a skill pack for Terraform modules
- Implement an MCP server for a Slack integration
- Unwrap UVs for a character mesh in Blender (another app's UV editor)
- Export a USDZ from Reality Composer for an iPhone AR quick look (another tool)
- Validate a GLB that a three.js game exports (not a formshot export)
- Change the keyboard shortcuts of VS Code (another program's key map)
- Write a MaterialX shading graph for a game engine (no formshot import)
- Read IFC quantities with ifcopenshell for a cost estimate (no formshot)
- Build a 360 product spin page from photographs (no formshot render)
- Set up a Blender render farm with Flamenco (another app's farm)
- Choose a TCP encryption scheme for a chat server (no formshot)
