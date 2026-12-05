---
name: render-farm
description: "Changes formshot's render farm (P19, 0.14.0): the crate native/crates/fsh-farm (the farm token in token.rs, the sealed wire in wire.rs, messages in msg.rs, bundles and the worker's cache in bundle.rs, the worker in worker.rs and its JobRunner trait, the dispatcher in dispatch.rs), the farm.* engine commands (fsh-commands ext/farm.rs and ext/farm/), formshot-engine worker and farm (fsh-cli worker_cli.rs, farm_cli.rs), and the Render Farm window (frontend/src/ui/farm/). Load for any change to workers, the token, the handshake, bundles, batches, job names, the --bind rule or Render on farm."
---

# Render Farm

## Purpose

Own the farm: a dispatcher packs the open project once, sends it to workers on other machines, hands them one job each (a shot, a configuration, a frame or the current view) and writes every picture that returns. Hands back a change after which a farm picture still equals the local render of the same job, no byte of the token leaves its file, and a worker still writes nothing outside its cache and spool.

## Preconditions

The contract is `docs/FARM.md` (the wire, the conversation, the bundle container, the commands, limits and what ran); read it before the code and keep it true. Rationale and what ran: `native/HASHOUT_LOG.md` (the "P19 Farm" sections and "Lead fixes for P19") and `frontend/HASHOUT_LOG.md` (the render farm in the window).

State at 0.14.0, all in the tree: `fsh-farm` has no engine and depends on `fsh-format` and the crypto crates only; `fsh-commands` reaches it for native targets only (`ext/farm.rs` is empty on wasm32); `fsh-cli` implements `JobRunner` and the two subcommands. Not built: worker discovery, relays, TLS certificates, per-machine keys, splitting one picture between workers, farm outputs other than PNG, JPEG and OpenEXR stills, a window that starts a worker, batches that outlive the engine process. Not run by the builders: two separate machines or network namespaces, a GPU job, Windows and macOS, a real CAD import through a bundle, the window against the real commands.

## Procedure

1. **One code path.** The worker renders through `setups::render`, the function `formshot-engine render` calls, never through its own copy of the selectors; a job's picture equals the local one by construction. The two hooks in `fsh-cli/src/main.rs` (`worker_cli::checkpoint`, `observe`, `still_pass`) are the only worker code `render` runs, and they do nothing off a worker's job thread. A change to `render`'s setups is checked with a worker.
2. **The wire.** `FSHFARM1`, role byte, nonce and X25519 key (73 bytes) each way, dispatcher first; HKDF-SHA256 over `dh || token` gives `k_dw`, `k_wd` and `k_confirm`; confirmations are HMACs over every handshake byte; records are ChaCha20-Poly1305 with a counter nonce and the length as associated data. Any change to the bytes changes `PROTOCOL` (`fsh-farm/src/lib.rs`) and `docs/FARM.md` together, and both ends refuse another protocol. A failed tag, counter, size, kind or end record closes the connection with no further byte. Add no crate beyond the seven the contract names, and put each in `NOTICE.md`.
3. **The token.** `.formshot/farm/token` under the home folder (`FORMSHOT_HOME`, else the user's home), 64 hex digits, 0600 in a 0700 folder; `Token` prints as `Token(..)` and is zeroized on drop. It never appears in an argument list, a log, an error, an engine reply, a window string or storage: replies carry only the 8-digit fingerprint. Anything new that touches it is searched for the token's hex (whole, upper case and its first 16 digits) in every log of the run.
4. **Payloads go through files.** `wire::Outgoing::File` sends a file as it is read and an arriving payload lands in a part file of the receiver's spool (`wire::Arrived`), so a 4 GiB bundle never sits in memory. A picture reaches its final name only by a rename of a flushed part file in the batch's folder; a part file is removed on every failure.
5. **Bundles.** `bundle::pack` writes deterministic bytes (the same inputs give the same SHA-256) in the `FSHBNDL1` container and `Cache::unpack` refuses every member outside the flat layout, link, oversize or mismatching hash before writing it. A reference the engine opens as written (an environment picture, an OpenColorIO config, a CAD source) is rewritten to an absolute cache path after unpacking. A new kind of outside file is added to `bundle/refs.rs` and proven with the original files moved away.
6. **The one open socket.** A worker binds `--bind` (default 127.0.0.1) and nothing else in FormShot may take a network address; no setting, window or service starts a worker. A worker closes connections past 32, finishes a handshake in 10 s or drops it, and says nothing to a peer that is not a farm end.
7. **Commands.** The seven `farm.*` commands are declared only in `ext/farm.rs`, with `farm.workers` and `farm.status` read only, every reply carrying `ok`, `name` and `change: "none"`, unknown arguments refused, and `folder` and `path` absolute and checked by the service's headless path rule. One `Farm` lives per engine process in a `OnceLock`, so `State` gains no field. `farm.submit` plans and checks every job before it saves or packs. After a catalogue change run `./formshot agents sync` (see `sub-skills/command-registry/SUB-SKILL.md`); the counts in README, ARCHITECTURE and this pack are recounted from `formshot-engine catalogue`.
8. **The window.** `frontend/src/ui/farm/` patches rows by address and job id, moves progress with one scale variable, reserves every box's height, polls only while something watches the farm, and reads the commands' shapes tolerantly. New strings go to `frontend/src/i18n/modules/farm/strings.json` (sorted, English only; translators add the languages). Follow `sub-skills/ui-shell/SUB-SKILL.md` for the laws.
9. **Job names.** `dispatch/names.rs` copies the command line's tokens (`{name}`, `{shot}`, `{config}`, `{frame}`), safe-name rule and `_2`, `_3` rule, because fsh-cli is not a dependency of fsh-commands; change them together with `fsh-cli/src/setups.rs`.

## Gate

Done when `cargo clippy -p fsh-farm -p fsh-commands -p fsh-cli --all-targets -- -D warnings` and `cargo clippy -p fsh-wasm --target wasm32-unknown-unknown -- -D warnings` are clean (the farm must not leak into the browser build), and, for the path changed, ran as real processes from a scratch folder outside the repository with their own `FORMSHOT_HOME`:

- Two workers (two loopback addresses, or two network namespaces with `ip netns`) and one dispatcher: every shot, every configuration and a frame range through `farm submit`, the jobs shared between both workers, every picture back, each `cmp`-equal to `formshot-engine render` of the same project with the same flags.
- A wrong token is refused at the handshake and `farm workers` says so; a flipped, replayed, reordered or truncated record closes the connection; a half-open handshake and 33 connections leave the worker serving others.
- A worker killed mid-job: the job runs again on another worker (at most 3 tries); a cancel stops running jobs and leaves no part file under a picture's name.
- The token file mode, a search of every log and reply for its hex, and a check that a worker wrote nothing outside its cache and spool.
- The window, if touched: `npx tsc --noEmit`, `npx vite build`, headless Chrome with the CPU throttled 4 times and a layout-shift observer over the changed paths.

## Hands back

What ran with numbers (jobs, workers, bytes equal, tries, timings), the addresses used and whether they were loopback, namespaces or machines, what was not run (separate machines, GPU, Windows, macOS), and the HASHOUT_LOG entries in `native/` and `frontend/`.

## Owned resources

None bundled. Related: `sub-skills/command-registry/SUB-SKILL.md`, `sub-skills/io-formats/SUB-SKILL.md` (the `.fshot` file a bundle carries), `sub-skills/agent-substrate/SUB-SKILL.md` (consent and the folder rule that reach `farm.submit`), `sub-skills/ui-shell/SUB-SKILL.md`, `sub-skills/verification/SUB-SKILL.md`.
