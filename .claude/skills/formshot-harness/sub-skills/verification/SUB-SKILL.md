---
name: verification
description: "Proves a formshot change by building and running it: doctor, engine check, a command line render with byte comparison across thread counts, frontend type check and build, i18n and notices checks, agents check, a throttled DOM check, the multi-site version bump and the law scan. Load before calling any formshot work done, before a release, or when asked what to run to check a change."
---

# Verification

## Purpose

Turn "should work" into output that was read. Hands back the checks run, their results and what was not run.

## Preconditions

FormShot has the test suites the owner asked for at 0.15.2 and no others: `backend/tests/` and the integration tests of fsh-accel, fsh-farm and fsh-commands. Any further suite still waits for the owner to ask in words. Other checks are builds, runs and scratch programs kept outside the repository.

## Procedure

1. Environment: `./formshot doctor`.
2. Engine: `./formshot engine check` (cargo check and clippy), or `cargo check -p [crate]` for one crate on a small machine.
2a. Tests: in `native/`, `cargo test --release --tests -p fsh-accel -p fsh-farm -p fsh-commands`; then `cargo build --release -p fsh-cli` and, in `backend/` with `requirements_test.txt` installed, `python -m pytest tests` (the live service module runs against that engine and says it skipped when none is built). A change to what a suite covers extends that suite in the same pull request.
3. Renders: `./formshot render sample.glb out.png --samples 256` with `--threads 1` and `--threads 2`; the two files must be identical (compare hashes).
3a. GPU: without a graphics card, point `VK_ICD_FILENAMES` at Mesa's lavapipe ICD file; `./formshot cli devices` must list the adapter, and `./formshot cli bench` must show every GPU within 0.005 mean absolute difference of the CPU (`mad_vs_cpu` in `--json`). Say which drivers ran: software Vulkan and GL prove parity, not speed, and say nothing about Metal, Direct3D 12 or ray-tracing hardware.
3b. Browser engine: `./formshot engine wasm`, then `vite build` with and without `frontend/src/engine/pkg`; in headless Chromium with SwiftShader WebGPU, report whether the kernel compiled or the guard fell back, and read pictures back (a WebGPU canvas is not composited headless).
3c. Import and materials: an import corpus kept outside the repository (licences recorded; never committed) imported, saved, moved to a fresh folder, reopened with every `fshot:` texture present and resaved byte-identically; an older project resaved byte-identically; `material.program` on the changed materials. STEP and IGES need the CAD worker (`./formshot cad fetch` into a scratch `FORMSHOT_CACHE`); say whether the real worker or a stand-in answered. Library: `library.list` without warnings on `assets/library` and a thumbnail looked at.
4. Window: in `frontend/`, `npx tsc --noEmit` and `npm run build`; load the page and watch for console errors.
5. Throttled DOM check: observe mutations on the shell while idle and while the render converges. Expected: no unexpected node churn, no flash, no layout shift.
6. Kit: `./formshot i18n check`, `./formshot notices --check`, `./formshot agents check`.
7. Law scan on the change: raw z-index numbers, icon-library imports, emoji, em dashes, new comments, test files outside the suites above.
8. Release gate: the version bumped at every site together (`VERSION`, `frontend/package.json` and lock, `frontend/src/version.ts`, `backend/app/__init__.py`, the crates' `Cargo.toml` and `native/Cargo.lock`, `src-tauri/Cargo.toml` and `tauri.conf.json`, the README version and Live status badges, CHANGELOG), a Conventional Commit authored as nodemode-ai (a release is nodemode-ai's own work; a contributor, and any chat or agent working for one, commits under the contributor's own name and GitHub email, and nobody else's commits are re-authored, re-signed, squashed or rebased), the desktop build launched.
9. Report literally what ran and what did not.

## Gate

Done when each applicable step ran with output read, or is reported as not run with the reason.

## Hands back

A short list of checks with results.

## Owned resources

None bundled.
