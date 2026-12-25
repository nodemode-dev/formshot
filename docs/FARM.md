# The render farm

The render farm shares the pictures of one project between machines. A dispatcher (the machine you work on) packs the open project once, sends it to each worker (a machine running `formshot-engine worker`), hands the workers one job each, and writes every picture that comes back into a folder. A job is one picture: a shot, a configuration of the configurator, a frame of the animation or the current view. A worker renders a job with the same code as `formshot-engine render`, so the picture a worker returns is the picture a local render of the same job writes.

The farm is native only. It lives in the crate `native/crates/fsh-farm`, which has no engine of its own: the worker renders through a `JobRunner` that `fsh-cli` implements over an engine session per job, and the browser build has no farm commands. Everything is local to your network: there is no account, no relay and no discovery, so a worker is added by its address, and the only secret is one farm token that every machine of the farm holds.

This page covers a quick start, the workers, the wire, the conversation, the bundle a project travels in, the engine commands and the command line, the window, security, limits and what has run. The rationale of each part is in [`native/HASHOUT_LOG.md`](../native/HASHOUT_LOG.md) (the "P19 Farm" sections) and [`frontend/HASHOUT_LOG.md`](../frontend/HASHOUT_LOG.md) (the render farm in the window).

## Quick start

Two machines, one making the project and one more rendering, with `formshot-engine` built on both (`./formshot engine build`; `./formshot cli ARGS` runs it).

1. **Make the token once and carry it to the others.**

   ```sh
   # on the machine you work on
   formshot-engine farm token create
   formshot-engine farm token export /media/usb/farm.token
   # on every worker machine
   formshot-engine farm token import /media/usb/farm.token
   formshot-engine farm token status      # the same 8-digit fingerprint on every machine
   ```

   Delete the exported file once every machine has imported it. The window does the same under Render > Render Farm (Create Token, Import, Export).

2. **Start a worker on each worker machine.** A worker listens on 127.0.0.1 unless you give it the machine's network address:

   ```sh
   formshot-engine worker --bind 192.168.1.20 --name studio-1
   ```

3. **Check the workers from the dispatcher.**

   ```sh
   formshot-engine farm workers 192.168.1.20,192.168.1.21
   ```

   It prints each worker's name, version, cores, slots and devices, or why it did not answer (an address nobody listens on is unreachable; a worker with another token is refused).

4. **Submit from the command line.** The project must be saved:

   ```sh
   formshot-engine farm submit product.fshot --workers 192.168.1.20,192.168.1.21 --all-shots --out /renders/product
   ```

   It prints a line whenever a job or a worker changes state and ends when every picture is in the folder.

5. **Or submit from the window.** Render > Render Farm... lists the workers (Add by address), and Send to Farm there, or Render on farm in the Final Render window, sends the open document: the current view, all shots, all configurations or a frame range, at the Final Render window's size, samples and format.

## Workers

```text
formshot-engine worker [--bind ADDR] [--port N] [--name NAME] [--slots N] [--threads N]
                       [--device cpu|gpu|auto] [--cache DIR] [--once]
```

| Option | Meaning |
| --- | --- |
| `--bind ADDR` | The IP address to listen on, default `127.0.0.1`. A host name is refused. |
| `--port N` | The port, default 7740 (1 to 65535). |
| `--name NAME` | The name dispatchers show, default the host name. |
| `--slots N` | Jobs rendered at once, 1 to 64, default 1. Each job runs in its own engine session. |
| `--threads N` | CPU threads per job, default 0 for every core. |
| `--device D` | `cpu` (default), `gpu` or `auto` (the GPU, falling back to the CPU). A job that names its device uses that one. |
| `--cache DIR` | The bundle cache, default `<user cache>/formshot/farm`; `FORMSHOT_FARM_CACHE_MB` (default 4096) limits its size (see [The worker's cache](#the-workers-cache)). |
| `--once` | Exit when the first dispatcher leaves, for scripts. |

`formshot-engine worker --help` prints the same list. Without a farm token the worker stops with a sentence naming `farm token create` and `farm token import`.

**The bind rule.** A worker is the one listening socket in FormShot that may be given an address other than 127.0.0.1, and only by the `--bind` flag: there is no setting, the window starts no worker, and nothing else in FormShot (the service, the scripting channel, a plugin) listens off the loopback. A worker bound to a network address prints a note that any machine that reaches it and holds the farm token can send it jobs. `--bind 0.0.0.0` listens on every address of the machine.

What a worker does:

- It accepts dispatchers, one connection each, up to 32 at once (a thirty-third is closed before a thread is made). A handshake that does not finish in 10 seconds is dropped, and a refused handshake is one log line and no byte back.
- It asks for a bundle it does not have, unpacks it into its cache and renders each job through `setups::render`, the function `formshot-engine render` calls, with the job's selectors (`--shot`, `--config`, `--camera`, `--frames F-F`, `--studio`), size, samples, seed and transparency, and the job's device, else its own.
- Jobs wait for a slot in the order their `render` messages arrived, across every dispatcher; `working` goes out about once a second for every job it holds.
- `cancel` stops a waiting job at once and a rendering one at its next pass (0.2 to 0.5 seconds in the runs at 256 by 160). A dispatcher that drops has its jobs cancelled and their folders removed.
- It writes nothing outside its cache and its spool folder (`<temp>/formshot-farm-worker-<bind>-<port>`, emptied when the worker starts on a free port and removed when it ends). Ctrl-C ends the process without a handler.
- It logs to stderr as `worker: ...`: peers, job ids and the first 12 digits of a bundle's hash, never the token.

## The wire

Contract A, in `fsh-farm/src/wire.rs` and `wire/`. TCP, one connection per dispatcher and worker, 7740 by default.

**The handshake.** Each side sends one 73-byte hello:

| Offset | Size | Field |
| --- | --- | --- |
| 0 | 8 | `FSHFARM1` |
| 8 | 1 | role: `D` (dispatcher) or `W` (worker) |
| 9 | 32 | a random nonce |
| 41 | 32 | an ephemeral X25519 public key |

The dispatcher sends its hello first. The worker reads it, checks the magic, that the role is `D` and that the nonce and key differ from its own, and only then sends its own, so a peer that is not a farm end, or a reflected hello, gets no byte from a worker. Then, on both sides:

1. `dh = X25519(own secret, peer key)`; an all-zero result is refused.
2. HKDF-SHA256 with `ikm = dh || token` (64 bytes), `salt = nonce_D || nonce_W` (64 bytes) and `info = "formshot farm 1" || pub_D || pub_W` gives 96 bytes: `k_dw` (bytes 0 to 31, dispatcher to worker), `k_wd` (32 to 63) and `k_confirm` (64 to 95).
3. The dispatcher sends `confirm_D = HMAC-SHA256(k_confirm, "D" || hello_D || hello_W)` (32 bytes). The worker checks it in constant time and only then sends `confirm_W = HMAC-SHA256(k_confirm, "W" || hello_D || hello_W || confirm_D)`, which the dispatcher checks. A dispatcher with another token never sees a worker's proof.

Every read and write of the handshake times out after 10 seconds. Any failure shuts the socket without another byte. A wrong token, a replayed or reflected handshake and a man in the middle without the token all fail here, and the token itself never crosses the wire.

**The records.** After the handshake each direction has its key and a 64-bit counter that starts at 0. A record is:

| Field | Size | Meaning |
| --- | --- | --- |
| length | 4, big endian | the length of what follows, 17 to 1 MiB + 17 |
| ciphertext | length - 16 | ChaCha20-Poly1305 of `kind` (1 byte) followed by the data |
| tag | 16 | the Poly1305 tag |

The nonce is 4 zero bytes followed by the counter as 8 big-endian bytes, and the 4 length bytes are the associated data, so a changed length fails the tag like a changed byte. The nonce is implicit: a replayed, reordered, dropped or foreign record fails its tag. The counter is never reused, and the connection refuses to pass the largest 64-bit value. The kinds:

| Kind | Name | Data |
| --- | --- | --- |
| 0 | header | the message as UTF-8 JSON, at most 1 MiB |
| 1 | chunk | payload bytes, 1 byte to 1 MiB |
| 2 | end | exactly 40 bytes: the payload's total length (u64 big endian) and its SHA-256 |

A message is one header record. `bundle` and `result` follow it with their payload as chunk records and an end record; every other message has none. A payload is at most 4 GiB. A failed tag, an out-of-order counter, a record over the limits, a missing or short end record, a length or SHA-256 that does not match, or bytes that are not JSON of a known message close the connection. After a message has begun each record must arrive within 120 seconds, and a write that stalls for 120 seconds fails.

A file payload is sent as it is read, and an arriving payload is written to a part file `<spool>/farm-<16 hex>.part`, created new with mode 0600 and checked against the end record, so a 4 GiB bundle never sits in memory. The sender refuses, leaving the connection open, a header over 1 MiB, a `bundle` or `result` without a payload, a payload on any other message, a payload over 4 GiB and a `bundle` whose `size` differs from its payload.

**The messages** (`msg.rs`; every header carries `type`, and an unknown field of a job spec is refused):

| Type | From | Fields |
| --- | --- | --- |
| `hello` | both | `name`, `version`, `protocol` (1), `cores`, `slots`, `devices` (at most 64 names), `busy` (jobs held for all dispatchers); the dispatcher sends `cores` 0 and no devices |
| `bundle_have` | worker | `hash`: this bundle is unpacked in my cache |
| `bundle_need` | worker | `hash`: send me this bundle |
| `bundle` | dispatcher | `hash`, `size`; the payload is the bundle's bytes |
| `render` | dispatcher | `job`, `bundle` (hash), `spec` |
| `working` | worker | `job`, `progress` (0 to 1), `elapsed` seconds |
| `result` | worker | `job`, `format`, `width`, `height`, `seconds`; the payload is the picture's bytes |
| `failed` | worker | `job`, `message`, `code`, `retry` |
| `cancel` | dispatcher | `job` |
| `bye` | both | optional `reason` |

A job `spec` is `{name, format, width?, height?, samples?, camera?, shot?, config?, frame?, studio?, device?, transparent?, seed?}`: `name` is the file name without extension, already expanded by the dispatcher and never holding a folder; `format` is `png`, `jpeg` or `exr`; `device` is `cpu`, `gpu` or `auto`; `frame` counts from 1. Text fields are at most 4,096 bytes.

## The conversation

The dispatcher keeps one connection per worker. After the handshake both ends send `hello`; an end whose peer speaks another `protocol` says `bye` and closes (the worker names both protocols, and the dispatcher shows that worker as refused). The engine's version is shown but not compared, so two machines must run the same build for pictures to match. For each free slot of a worker (its `slots`, else its `cores`) the dispatcher sends the next queued job as `render`, oldest batch first.

- A worker that lacks the bundle answers `bundle_need` once for all the jobs waiting on it; the dispatcher sends `bundle` once per connection and hash, from the file as it is read; the worker unpacks it (two dispatchers sending the same bundle unpack it once) and answers `bundle_have`, then runs the waiting jobs. A worker that has the bundle answers `bundle_have` at once.
- The worker sends `working` about once a second, then `result` with the picture or `failed`.
- A picture arrives in a part file in the dispatcher's spool folder; it must be the format asked for (its first bytes are checked), then it is moved to `.<name>.<ext>.<job>.part` in the batch's folder, flushed, and renamed to `<name>.<ext>`. A file under a picture's name is always whole; a part file is removed on every failure. The extension is `png`, `jpg` or `exr`.
- A worker that drops (its connection ends, it says `bye`, or it says nothing for 30 seconds while it has jobs) gives its jobs back to the queue; a job gets at most 3 tries, then fails with the last reason and "(tried 3 times)". A connection that was lost is tried again after 1 second.
- `failed` carries `retry`. A worker says `retry: false` for the job's own faults (a render error, invalid arguments, a cancel), and the job fails at once; for the worker's own (a bundle that would not unpack, an I/O error, a panic, `worker_stopped`) it says `true`, and the job is queued again within its 3 tries. A picture that cannot be written counts as a try.
- `farm.cancel` drops the queued jobs and sends `cancel` for the running ones; their workers answer `failed` with code `cancelled` and `retry: false`, and a picture that still arrives for a cancelled job is thrown away.
- Removing a worker gives its running jobs back to the queue without counting a try.

## Bundles

A bundle carries one project to a worker: the saved `.fshot` with everything it embeds, plus every file the project names from outside, packed into one file with deterministic bytes and named by its SHA-256. The dispatcher packs the open document once per batch (`fsh_farm::bundle::pack`), sends it once per connection and hash, and the worker unpacks it into its cache (`Cache::unpack`), where every job of that bundle opens the same project.

### What travels

The project member is the saved project with its embedded textures, IES profiles, environment pictures and kept CAD sources inside it, as [`FILE-FORMAT.md`](FILE-FORMAT.md) describes. Packing also reads every reference to a file on disk and copies the file into the bundle:

| Reference in `scene.json` | Where it is | How the packer finds the file |
| --- | --- | --- |
| texture path | `textures.<key>.path`: material maps, labels, IES profiles, backplates and background pictures | absolute, else from the document's folder |
| environment picture | every `{"kind": "hdri", "path"}`: the document's environment and each shot's | absolute, else from the working folder, then the document's folder |
| OpenColorIO config | every `{"ocio": {"config"}}`: the document's image style and each shot's | as the environment picture |
| LUT files of a config | each `FileTransform` `src` of a carried config | absolute, else each `search_path` entry under the config's folder, then the folder itself, with the config's `environment` variables expanded |
| CAD source kept by path | node metadata `source.cad` (sources above 64 MiB) | as the environment picture |

References that start with `fshot:` (members of the project), `builtin:` or another scheme are left alone. The document's folder is the project file's folder for `pack`; `pack_from(project, base, out_dir)` names it for a project saved to a temporary file. A reference whose file cannot be found keeps its text and is listed in `Bundle::missing` as the project named it (a LUT as `<config>: <src>`); the job renders with the fallback, as it would locally. Import origins (`source.path` and the other `source.*` metadata) are not carried: rendering never reads them.

Each file is copied once, as `files/<first 32 lowercase hex digits of its SHA-256>.<ext>`, where the extension is the original's in lowercase (`bin` when it is not one to eight letters or digits). The same file named twice, or two files with the same bytes, become one member. Each reference becomes `files/<name>`. A carried OpenColorIO config is rewritten so that each `src` it resolves names the flat file instead (the evaluator finds it in the config's own folder), and the rewritten text is stored as `files/<sha>.ocio`. When anything was rewritten, `scene.json` is written again in canonical form and the project is put back together with the same members in the same order; the result must load before the bundle is written.

### The container

| Offset | Size | Field |
| --- | --- | --- |
| 0 | 8 | `FSHBNDL1` |
| 8 | 4 | member count N, little endian, 1 to 65,535 |
| 12 | per member | the index: kind (1 byte, 0 for a plain file; nothing else is accepted), name length (2 bytes LE, 1 to 1024), name (UTF-8), size (8 bytes LE), SHA-256 of the data (32 bytes) |
| after the index | sizes | the members' data in index order, without padding |

The first member is `project.fshot`; the others are `files/<sha>.<ext>` in ascending byte order, each name matching the SHA-256 the index gives. The file ends after the last member. The same project and outside files always give the same bytes, so packing twice gives the same hash; the bundle is written to a part file, synced and renamed to `<out_dir>/<hash>.fshbundle`. A bundle holds at most 4 GiB. Files are streamed in and out in 1 MiB pieces, so a large texture is never held in memory (a 300 MiB file packed and unpacked at 13 MiB peak); the project member itself is read whole, as the engine reads it.

### The worker's cache

The cache is `--cache DIR`, else `<user cache>/formshot/farm` (`FORMSHOT_CACHE`, else `$XDG_CACHE_HOME` or `~/.cache` on Linux, `~/Library/Caches` on macOS, `%LOCALAPPDATA%` on Windows), created 0700. Each bundle unpacks to `<cache>/<hash>/` holding `project.fshot`, `files/` and a `.used` stamp.

`Cache::unpack(hash, file)` refuses, before or while writing into a temporary folder `<cache>/.unpack-...` that is removed on any refusal:

| Refusal | Check |
| --- | --- |
| a hash that is not 64 lowercase hex digits | before anything (the hash names a folder) |
| a bundle file that is a link or not a plain file, or above 4 GiB | before reading |
| a wrong signature, member count or name length | the index |
| a member that is a link or any other kind of entry | the index |
| an absolute name, a backslash, a colon, an empty, `.` or `..` part | the index |
| a name outside `project.fshot` and `files/<sha>.<ext>`, a name not matching its SHA-256, a first member that is not the project, names out of order or repeated | the index |
| a member above 4 GiB, or members above the cache's limit together | the index, before any member is written |
| a file length other than the index's sum | the index |
| a member whose bytes do not match its SHA-256 | each member, as it is written |
| a whole file whose SHA-256 differs from the hash | after the last member |
| a project that does not load | after unpacking |
| `<cache>/<hash>` already present as a link, a file or a folder without a project | before writing |

Every member is created new, never through an existing path. The engine opens environment pictures, OpenColorIO configs and CAD sources as written, not from the project's folder, so after the checks the unpacked project's `files/...` references are rewritten to the files' absolute paths in the cache; the folder is then renamed into place. A bundle already in the cache is reused without reading the file again (`Cache::project`, which also marks it used). `Cache::trim(keep)` adds up the bundles' sizes and removes the least recently used ones, never those in `keep` (the bundles of running jobs), until the cache fits `FORMSHOT_FARM_CACHE_MB` (default 4096); temporary folders older than an hour go too. Links found in the cache are skipped, never followed or removed.

An unpacked project renders the same picture as the original: at the same samples and seed, `formshot-engine render` wrote byte-identical PNGs for a project embedding its textures, HDRI and IES profile, and for one naming three textures, an IES profile, an HDRI, an OpenColorIO config with a LUT, a shot and a CAD source from outside, with the original files moved away.

## Engine commands

The farm's commands are the group `farm.*` of the engine (`native/crates/fsh-commands/src/ext/farm.rs`, with `farm/run.rs` and `farm/schema.rs`). They exist in the desktop app and the service's engine; the browser build has none, because the group is empty on wasm32. One farm runs per engine process, in a `OnceLock`, so the session's state gains no field: it starts at the first command that needs it, loads the workers kept in `<home>/.formshot/farm/workers.json` (`{"workers": [...]}`, written through a part file) and connects to each of them. `<home>` is `FORMSHOT_HOME`, else the user's home folder.

Every reply carries `ok`, `name` and `change: "none"` (the commands never change the document); the fields below are the ones a window or a script reads. Unknown arguments are refused, as is a relative `folder` or `path`.

| Command | Arguments | Answers |
| --- | --- | --- |
| `farm.workers` (read only) | none | `{workers: [worker]}` |
| `farm.add_worker` | `address`: `host` or `host:port` (an IPv6 address in brackets) | `{worker, workers}` |
| `farm.remove_worker` | `address` | `{removed: bool, workers}` |
| `farm.token` | `action`: `status`, `create`, `import`, `export`; `path` (absolute) for import and export; `replace` for create | `{action, exists, path, fingerprint, problem, exported}` for every action; `exported` is the file written |
| `farm.submit` | `jobs`: `shots`, `configs`, `frames`, `current`; `folder` (absolute); optional `frames` (`A-B` or `A`), `step`, `name`, `width`, `height`, `samples`, `format` (`png` by default, `jpeg`, `exr`), `device` (`cpu`, `gpu`, `auto`), `transparent`, `seed`, `skip_existing`, `label` | `{batch, jobs, skipped, bundle: {hash, size, missing}, status, warnings}` |
| `farm.status` (read only) | optional `batch` | `{batch}` for one batch, `{batches: [batch]}` without |
| `farm.cancel` | `batch` | `{cancelled: bool, batch}`; `cancelled` says whether the batch was running |

`farm.add_worker` and `farm.remove_worker` keep the list in `workers.json`. `farm.token` never answers the token: `fingerprint` is the first 4 bytes of its SHA-256 as 8 hex digits, the same on every machine of one farm, and `problem` is a sentence when the file or its folder is readable by others or the file is not a token. `create` is refused when a token exists unless `replace` is true (every machine then needs the new one); `export` refuses a file that exists; `import` takes a plain file of at most 256 bytes holding 64 hex digits.

A worker is `{address, name, version, state, cores, slots, devices, jobs, error}`. `state` is `connecting`, `ready`, `busy` (every slot has a job), `unreachable` (not answering; tried again after 1, 2, 4, 8 and 16 seconds and then every 30) or `refused` (it answered, but the handshake failed, most often because it holds another farm token, or it speaks another protocol). `jobs` lists the ids of the jobs it renders now; `error` says why it is unreachable or refused and when the next try is.

A batch is `{id, label, state, folder, total, done, failed, cancelled, jobs}`, its `state` `running`, `done` (every job done), `failed` (finished with at least one failed job) or `cancelled`. Each job is `{id, name, state, worker, progress, attempts, file, error, seconds}` with `state` `queued`, `sending`, `rendering`, `done`, `failed` or `cancelled`; `file` is the finished picture. Batches are kept for the engine process only: a restarted engine lists none of the earlier ones, and the pictures already written stay in their folder. Errors map to `invalid_arguments` (a bad address, template or range), `file` and the render-class codes `farm_token`, `farm_bundle`, `farm_handshake` and `farm_protocol`.

### What farm.submit does

1. It plans the jobs first, so a wrong argument changes nothing: one job per shot (`shot.list`), per valid configuration (`config.list`, up to 10,000), per frame of the range (every frame of the animation when `frames` is absent, every `step`th frame) or one for the current view. In the window, when the timeline shows a time and the document moves, the jobs that are not a frame range are rendered at the frame shown. A frame range past the animation's end is refused, and so is a batch when the farm has no workers.
2. It names each job from the name template with the command line's tokens and rules (those of `formshot-engine render --name`, except that a farm job has one shot or one configuration): `{name}` is the shot or configuration (for a frame range or the current view, the document's title), `{shot}`, `{config}`, and `{frame}` in four digits (the frame shown now for jobs that are not a frame range). Values are made safe for file names by the render queue's rule; `{shot}` or `{config}` in a batch without shots or configurations, other tokens and folders are refused; a frame range whose template has no `{frame}` gets `_{frame}` added; equal names get `_2`, `_3`. Without a template the names are `<title>_<shot>`, `<title>_<configuration>`, `<title>_<frame>` and `<title>`; the title is the document's name, else its file's stem, else Untitled.
3. A shot or configuration is sent to the workers by its name, or by its id when two share the name (a configuration's id counts from 1), and the worker applies it exactly as `formshot-engine render --shot` or `--config` does, so a farm picture equals the local one.
4. It saves the open document as it is now to a temporary project (the document's path and saved state do not change), packs it into a bundle with the files it references (relative paths start at the document's own folder, or the temporary folder for a document never saved), and queues the batch. The temporary folder is removed once the batch stops running, on the next submit, status or cancel. A file the project names that cannot be found is listed in `bundle.missing` and in `warnings`, and the workers render without it.
5. With `skip_existing`, a job whose picture (`<name>.<ext>` in the folder) exists is left out, and `skipped` counts them.

## The command line

```text
formshot-engine worker [options]                 (see Workers)
formshot-engine farm token status [--json]
formshot-engine farm token create [--replace]
formshot-engine farm token import FILE
formshot-engine farm token export FILE
formshot-engine farm workers HOST[:PORT],... [--timeout S] [--json]
formshot-engine farm submit PROJECT.fshot --workers HOST[:PORT],... --out DIR
        (--all-shots | --all-configs | --frames A-B [--step N] | --current)
        [--name TEMPLATE] [--width W] [--height H] [--samples N] [--seed S] [--transparent]
        [--format png|jpeg|exr] [--device cpu|gpu|auto] [--camera C] [--studio S]
        [--skip-existing] [--json]
```

`farm token` prints the token's path and fingerprint, never the token; `import` and `export` take a path that may be relative. `farm workers` connects to each worker (5 seconds each unless `--timeout` says 0.5 to 120), shakes hands, prints its hello (name, version, cores, slots, devices) or why it did not answer, and exits 1 when any did not. `farm submit` keeps no workers: it uses the ones given, opens the project in an engine only to list its shots, configurations and animation, packs the saved project, prints a line whenever a worker or a job changes state, and waits for the batch to end; it exits 1 when a job failed. Its names follow the rules above, with the project's file name as the title. `--camera` and `--studio` are applied on the workers as `render --camera` and `--studio` do; the engine command and the window have no such argument. `--json` prints the final batch status instead of the lines. [`CLI.md`](CLI.md) lists the subcommands.

## The window

Render > Render Farm... (also in the command palette as Render Farm) opens the farm's window, and the Final Render window has a section Render on farm beside the local render. Both are the module `frontend/src/ui/farm/` and talk to the engine through the `farm.*` commands; with an engine that has none (the browser build, an older service) every place says "This engine has no render farm" and its buttons are disabled.

- **Farm token.** Create Token, Import and Export, and the fingerprint. Import and Export take a full path typed into the field; the desktop app adds a Choose button for the system's file panel. The window never shows or stores the token.
- **Workers.** Add by address (`host` or `host:port`), a row per worker with its name, address and version, cores, slots and devices, the job it renders, and a chip: Connecting, Ready, Rendering, Unreachable or Refused (with the reason). Remove asks first when the worker renders, since its jobs go back to the queue.
- **Batches.** A form for the jobs (Current view, All shots, All configurations, or a frame range with every nth frame) and Send to Farm; the size, samples, format and folder come from the Final Render window (its folder, else the project's `renders` folder). A row per batch with its counts, Open Folder and Cancel, and a row per job with its worker, progress, seconds, error or `try n`, and a chip. A finished batch gives a toast with the picture count and Open Folder, or the failures, or says it was cancelled.
- **Refusals.** Send is disabled, with the sentence in the status line, when the engine has no farm, there is no token, there are no workers, no document is open, the format is not PNG, JPEG or OpenEXR (TIFF and PSD are refused), the folder is missing or relative, or the frame range is malformed or reversed. The window sends no name template, so pictures are named `<title>_<shot>`, `<title>_<configuration>`, `<title>_<frame>` or `<title>`.
- **Stability.** The lists are patched in place by address and job id, progress moves one bar's scale and nothing else, and the window polls the engine every second while a batch runs or a worker connects and every 3 seconds otherwise, only while something is watching the farm. In the runs below the module caused no layout shift. Its text is in the `farm` namespace and is translated into every language of the window.

## Security

- **The token.** Every connection is bound to the farm token: a machine without the same token cannot complete the handshake, and shows as `refused`. The token never crosses the wire and is never in an argument list, a log, a reply or the window; `farm.token` and `farm token status` show only a fingerprint. In memory it is cleared when dropped, and the keys of the handshake and of each direction are cleared too (the cipher and HMAC crates take their `zeroize` feature).
- **The file.** `<home>/.formshot/farm/token` holds 64 hex digits, mode 0600 in a 0700 folder; a token file or folder with any group or other permission bit is refused with the chmod to run. Windows has no mode check (access lists are not read). `export` writes a new 0600 file and refuses to overwrite one; carry it to the other machine, import it, and delete the copy.
- **What the token allows.** Whoever holds it can make a worker open and render any project it is sent, and can act as a dispatcher or as a worker of the farm. Records are authenticated and encrypted per connection with keys from fresh ephemeral X25519 pairs, so a recorded session cannot be replayed to either end and a flipped, dropped, reordered or truncated record closes the connection. There is no certificate and no per-machine identity: one shared token, replaced by `create --replace` on every machine when it leaks.
- **The one network socket.** A worker listens on 127.0.0.1 unless you give it another address with `--bind`; it is the one listening socket of FormShot that may face a network, and only when you say so on the command line. Put workers on a network you trust. Beyond 32 open connections a worker closes new ones.
- **A hostile bundle.** A worker unpacks a bundle only after the checks in [The worker's cache](#the-workers-cache): paths, links, sizes and hashes are checked before and while anything is written, and nothing is written outside the cache.
- **What the dispatcher writes.** Only the batch's folder (pictures and their part files), its spool folder under the system's temporary folder (0700) and `<home>/.formshot/farm/workers.json`. Job names cannot hold a folder, so a picture cannot land outside the batch's folder, and a picture is accepted only when its first bytes are the format asked for.
- **Agents.** `folder` of `farm.submit` and `path` of `farm.token` are checked by the service's headless path rule like any other `folder` and `path`. `farm.workers` and `farm.status` are read only; the other farm commands change nothing in the document but are not read only, so an outside agent's first call asks the person in the window like any change. No reply carries the token. Outside agents (MCP, including `formshot_run` and `formshot_batch`, and `/api/agent`) may ask `farm.token` for its `status` only: `create`, `import` and `export` are refused for them with a sentence saying the token is the person's, so no agent can write the token into a file it could read. The window and the scripting channel (the person and their own scripts) are not limited.

## Limits

- One job is one picture on one worker. A single large still is not split between machines, and a batch of one job runs on one worker.
- The farm renders PNG, JPEG and OpenEXR stills. Passes, movies, TIFF and PSD are not farm outputs, and a frame range is a set of stills, not a sequence file.
- No worker discovery, no relay or NAT traversal, no TLS certificates, no per-machine keys and no way to revoke one machine short of replacing the token.
- The worker version is shown and not compared: only the protocol must match, so a worker built from another source version may draw a different picture. A GPU worker draws what its own device draws, which the CPU path tracer matches within the tracer's tolerance but not byte for byte.
- A bundle and a picture are at most 4 GiB; a bundle's index holds at most 65,535 members; the cache keeps at most `FORMSHOT_FARM_CACHE_MB` (default 4096) between jobs and may exceed it while jobs use it.
- A worker takes up to 32 connections and 64 slots; a job that waits for a slot waits in arrival order across dispatchers, with no priority.
- Batches live in the engine process: they are not saved, and a batch whose dispatcher quits stops (its workers cancel its jobs).
- The worker has no signal handler: Ctrl-C ends the process, and its spool folder is emptied at the next start on that port.
- A batch of every configuration lists at most 10,000.
- The window cannot start a worker, set a name template, pick a camera or a studio preset, or resume a batch.
- The command line has no `farm cancel` (Ctrl-C ends the submit, and the workers stop its jobs when it leaves), and `farm submit` takes one of `--all-shots`, `--all-configs`, `--frames` or `--current`, not shot and configuration pairs as `render` does.
- 32 idle connections from anyone who reaches a worker's port keep real dispatchers out for as long as they are held (each is closed 10 s after it fails to shake hands); a dispatcher turned away then reads the worker as refused. Keep workers on a network you trust.
- A dispatcher that is killed (a service restart, Ctrl-C) leaves its temporary bundle folder (`formshot-farm-cli-<pid>` or `formshot-farm-pack-<pid>-<n>`) in the system temporary folder; a submit that finishes leaves nothing.
- Apart from its cache and spool, a worker writes only what the GPU driver keeps on its own: listing the devices at start lets a Mesa driver write its shader cache under `$XDG_CACHE_HOME`.

## What has run

Every part was run by its builder on this machine (Linux, two cores, no physical GPU), some against stand-ins for the parts that had not yet been merged; the details and numbers are in the HASHOUT logs.

- **Wire and token.** Separate worker, dispatcher and tampering-proxy processes: every message kind exchanged, a 5 MiB file payload and an empty one, and 33 tampering cases (a wrong token; flipped bytes in the hellos, confirmations, headers, chunks, tags and end records; changed lengths; replayed, reordered and dropped records; oversize lengths; streams cut mid-record; a reflected hello; recorded sessions of either end replayed) each closed the victim's socket with no byte after the point of detection and left no part file. A 1 GiB bundle sent over loopback to a part file with SHA-256 on both ends ran at 126 to 159 MiB/s.
- **Bundles.** Two projects (one embedding its textures, HDRI and IES profile, one naming outside textures, an IES profile, an HDRI, an OpenColorIO config with a LUT, a shot and a CAD source) packed to the same hash from two working folders, unpacked and rendered byte-identical PNGs with the originals moved away. Hostile bundles (paths out of the folder, links, a 5 GiB member, a flipped byte, a trailing byte, a repeated member, a bundle that is a link, hashes that are paths) were refused with the cache left empty; a 300 MiB file packed and unpacked at 13 MiB peak memory. A real CAD import was not run (the kept source was put in by a script).
- **Worker.** On stand-ins for the wire and bundle, 13 of 13 pictures (seven jobs on `--slots 2`, six jobs of two projects from two dispatchers at once) were byte-identical to `formshot-engine render` of the same project with the same flags. Cancel of a rendering job landed in 0.17 to 0.54 s, a dispatcher that left mid-job had its job stopped and its folder emptied, a different token, a different protocol, a busy port and a missing token each gave the sentence documented here, and `working` arrived at 0.96 to 1.03 s gaps.
- **Dispatcher.** With two worker processes on 127.0.0.2:7771 and 127.0.0.3:7772 (network namespaces could not be joined on that builder's machine, which had no `ip` tool): every shot, every configuration and frames 1 to 6, spread over both workers, gave 13 pictures byte-identical to the local render; a worker killed mid-job had its job done on try 2; killed three times it failed with "(tried 3 times)"; an address with no worker went unreachable and ready when a worker started there; a cancel of a 512-sample batch left both workers ready and the folder empty; no part file was ever left in an output folder.
- **The parts together.** When this page was written, a release engine built from the merged tree ran the real wire, token, bundle, worker and dispatcher with no stand-in: one dispatcher home, the token exported and imported into two worker homes, two workers on 127.0.0.2:7791 and 127.0.0.3:7792 (`farm workers` showed both ready), and `farm submit` of a project with four shots (two named alike), three configurations and a six-frame animation at 4 samples. All four shots, all three configurations and frames 1 to 6 step 2 as JPEG came back (10 of 10 jobs done, 3.8, 3.4 and 2.6 s), the shot jobs shared between both workers, and every picture was `cmp`-equal to `formshot-engine render` of the same project with the same name template. The token was in neither worker's log, and the farm folder was 0700 with the token file 0600.
- **Window.** Against a stand-in that answered the farm commands with the real shapes, in headless Chrome at 1440 by 900 with the CPU throttled 4 times and a layout-shift observer: 11 checks passed unthrottled and throttled, with 0 layout shift from the module.
- **Not run.** Two separate machines or two network namespaces (the release's own check, not recorded in the logs above); the window against the real farm commands; the desktop shell's file panels; a GPU job; Windows and macOS; a real CAD import through a bundle; stopping a worker by a signal.
