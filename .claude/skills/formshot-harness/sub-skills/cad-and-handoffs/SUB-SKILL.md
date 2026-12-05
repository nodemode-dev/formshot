---
name: cad-and-handoffs
description: "Changes how formshot reads STEP and IGES through FormCAD's kernel worker (fsh-cad: locate, the JSON-lines client, quality presets, the .mesh file, colours and shared shapes, STEP and IGES file scans, probe), the CAD branch of import and jobs, kept sources, scene.retessellate and scene.set_part_mesh, the worker fetch (backend/app/routers/cad.py, setup/cad_worker, ./formshot cad), the CAD Import page and re-tessellate dialog, and hand-offs from FormCAD, FormSculpt, FormSurface and FormFabric (fsh_io::family, handoff.* commands, the watcher and consent prompt). Load for any CAD or hand-off change."
---

# CAD and Hand-offs

## Purpose

Own `native/crates/fsh-cad`, `native/crates/fsh-commands/src/ext/cad.rs` and `ext/handoff.rs`, `native/crates/fsh-io/src/family/`, `backend/app/routers/cad.py` and `handoff.py`, `setup/cad_worker`, and `frontend/src/ui/cad/` and `ui/handoff/`. Hands back a CAD or hand-off change that keeps the engine off the network, keeps part ids through retessellation, and asks the person before anything another program sent changes the document.

## Preconditions

STEP and IGES are read by FormCAD's kernel worker (OpenCascade 8.0.1, release `occt-8.0.1`), a child process speaking JSON lines (`hello`, `xde_read`, `tessellate`, `shutdown`; protocol 2), never linked. Its source and protocol are in FormCAD's `kernel/` folder; FormCAD is another repository, read-only from here. `docs/IMPORT.md` describes the user-facing behaviour; `native/HASHOUT_LOG.md` § fsh-cad and § fsh-commands, `backend/HASHOUT_LOG.md` and `frontend/HASHOUT_LOG.md` § CAD and hand-offs hold the decisions and what ran. Only Linux x86_64 has run. The worker sends no progress, no face colours, no IGES colours and no instance matrices; fsh-cad's `scan.rs` reads colours from the file and `read.rs` derives sharing by matching tessellations.

## Procedure

1. Read the logs above, then `fsh-cad/src/lib.rs` and the module you touch.
2. The engine never downloads. The worker is found by `FORMSHOT_CAD_WORKER`, beside the program, then `[cache]/formshot/workers/[tag]/`; the service and `./formshot cad fetch` install it there after checking the pinned record (`RELEASE`, `RECORD_SHA256` in cad.py), `SHA256SUMS` and every file. A new worker release changes those two constants and nothing else.
3. Every worker call goes through `Worker::call` with a timeout and the `Watch`; cancel and timeout kill the child. Worker starts wait `fsh_cad::hello_timeout()` (`FORMSHOT_CAD_HELLO_TIMEOUT`, 120 s by default). The window learns which parts are CAD from `cad.parts`, not from node metadata in a snapshot; a save writes only the sources some part names. Keep `fsh-cad` out of the wasm32 tree (fsh-commands depends on it natively only).
4. CAD reads produce a `fsh_io::RawScene` in metres, Z up, and go through the shared clean-up with instancing off; nodes carry `source.path`, `source.node`, and parts `source.cad`, `cad.mesh`, `cad.quality`, `cad.unit`, `cad.up`. Keep `Engine::import`'s CAD branch at its top and the job path in `ext/import/jobs.rs`.
5. Retessellation and re-import swap meshes with `mesh.add` plus `scene.set_part_mesh`, so part ids, materials, selection and shared meshes survive; never rebuild a part.
6. Kept sources (`fshot:sources/[fnv64].[ext]`, at most 64 MiB) live in `Preserved::sources` and in the session folder; a change keeps saves without sources byte-identical to older ones.
7. Hand-offs: readers in `fsh_io::family` recognise what each app writes (GoF manifests, FormSurface map names and templates, writers' generator lines). Anything that arrives on its own is held by the service and offered in the window (deny, once, always per app); only the window's own choice or an agent under MCP consent opens it. No URL scheme, no new file association. A hand-off is one undo step and records `source.app` and the other `source.*` keys.
8. FormCAD, FormSculpt, FormSurface and FormFabric are not edited from here; a missing feature on their side is written down as an ask in the log.

## Gate

Done when `cargo clippy -p fsh-cad -p fsh-commands --all-targets -- -D warnings` is clean and `cargo check --target wasm32-unknown-unknown -p fsh-commands` passes; with the real worker fetched into a scratch `FORMSHOT_CACHE`, a STEP and an IGES sample imported through `formshot-engine dispatch` (and through `import.start` with a cancel), saved, reopened and resaved identically, and retessellated with part ids unchanged and undo exact; a hand-off change ran `handoff.inspect` and `handoff.open` on real exports of the sending app, and the prompt was seen in a browser.

## Hands back

The samples and their licences, triangle counts per quality, timings, whether the real worker or a stand-in answered, and what was not run (platforms, Tauri).

## Owned resources

None bundled. Related: `sub-skills/io-formats/SUB-SKILL.md`, `sub-skills/engine-service/SUB-SKILL.md`, `sub-skills/ui-shell/SUB-SKILL.md`.
