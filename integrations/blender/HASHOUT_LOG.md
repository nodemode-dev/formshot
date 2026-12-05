# integrations/blender HASHOUT_LOG

Living log for the Blender add-on FormShot Link, _v0.13.0. Entries are anchored by file and symbol, and removed code is quoted in full.

## Org-navi-map

```text
integrations/blender/
  README.md                       install, use, what is sent, protocol, licence, limits
  HASHOUT_LOG.md                  this log
  formshot_link/                  the add-on, Blender 4.2 and later
    __init__.py                   bl_info; register and unregister import blender.py lazily
    blender_manifest.toml         extension manifest (id formshot_link, Apache-2.0, network and files permissions)
    channel.py                    discovery file, loopback socket, JSON lines, id-matched replies (stdlib)
    sync.py                       Z up to Y up, metres, base64 buffers, material split, change tracking (stdlib)
    blender.py                    bpy side: keys, mesh and material reading, operators, panel, handlers, timer
```

## Contents

- [The add-on as a whole](#the-add-on-as-a-whole)
- [formshot_link/channel.py](#formshot_linkchannelpy)
- [formshot_link/sync.py](#formshot_linksyncpy)
- [formshot_link/blender.py](#formshot_linkblenderpy)
- [Verification](#verification)

## The add-on as a whole

### formshot_link/__init__.py, blender_manifest.toml · licence and the run-time import
- refers-to: formshot_link/__init__.py :: register, unregister; blender_manifest.toml :: license
- kind: rationale
- logged: v0.13.0 · 2026-12-05
The add-on is our own code under Apache-2.0, with no code, text or assets from Blender. Blender's API is imported only at run time, inside Blender: `__init__.py` imports nothing from Blender, and `register()` imports `blender.py`, the only module that imports `bpy`. `channel.py` and `sync.py` use only the standard library, so the protocol part runs and was checked without Blender. FormShot itself (engine, service, window) never imports, links or ships Blender or `bpy`; nothing of Blender is in the tree, an installer or a requirements file, and the two programs talk over a loopback socket in JSON lines. Blender is GPL-2.0-or-later and treats add-ons using its Python API as running inside Blender; Apache-2.0 is compatible with GPL-3.0, so anyone may load this add-on into Blender and pass the two on together under GPL-3.0-or-later, while the source stays Apache-2.0 here. Listing on Blender's extension site has its own licence rules and is not part of this change. The `bpy` wheels from PyPI were installed only in the builder's scratch venvs to run the add-on headless; they never enter the repository. `bl_info` stays beside the manifest so the folder also installs as a legacy add-on. The manifest's maintainer is the organisation name only.

### integrations/blender · a side of its own
- refers-to: integrations/blender/HASHOUT_LOG.md
- kind: decision
- logged: v0.13.0 · 2026-12-05
The add-on belongs to none of frontend, backend, native, setup or src-tauri, and the P18 brief gives this builder only `integrations/blender/`, so its log sits beside the README rather than in another side's log.

## formshot_link/channel.py

### Channel · threads and the token
- refers-to: formshot_link/channel.py :: Channel.request, call, _write_loop, _read_loop, close
- kind: rationale
- logged: v0.13.0 · 2026-12-05
Contract A: one JSON object per line with `id`, `token` and `op`, op fields at the top level beside them (as `hello` and `command` have theirs), replies matched by `id` and allowed out of order. Writes go through a writer thread so a large sync never blocks Blender's interface in `sendall`; a reader thread matches replies to callbacks and passes unsolicited `event` lines on. Callbacks run on the reader thread and only set plain Python state; the Blender side reads it from its timer. `call` is the blocking form used for `hello` and `link.hello` at connect, with a timeout. A line over 64 MiB is refused before sending. The token is kept in a private field and left out of `Channel.info`, so status text and logs cannot carry it. Closing fails every pending callback with `closed`, so nothing waits for a reply that will not come. A stale discovery file shows as `unreachable` at connect; the pid in the file is not probed, because `os.kill(pid, 0)` ends the process on Windows.

## formshot_link/sync.py

### convert_matrix, camera_message · axes and units
- refers-to: formshot_link/sync.py :: Z_UP_TO_Y_UP, convert_matrix, convert_point, camera_message
- kind: rationale
- logged: v0.13.0 · 2026-12-05
FormShot's matrix is `S * C * M`, with M Blender's world matrix, C the axis change (x, z, -y) and S the scene's unit scale; mesh data stays in the object's own coordinates, so no vertex is rewritten for the axis change or the units. Matrices are world placements in the client's scene, which is how the link-engine builder's `link.sync` schema reads `matrix` ("World placement in the client's scene ... relative to the link's group"); `parent` is sent as well, and dropped to null when the parent is neither in this sync nor sent before. The camera target is the position plus the view direction (local -Z) times the focus or view distance. Numbers are rounded to 9 places (material values to 6) so float32 noise does not show as a change.

### SyncBuilder · what goes into a sync
- refers-to: formshot_link/sync.py :: SyncBuilder.expand, build, next_txn
- kind: rationale
- logged: v0.13.0 · 2026-12-05
The builder remembers, per key, the name, parent, matrix, metadata and a BLAKE2 digest of the encoded mesh. An upsert carries `mesh` only when the digest changed, `material` only on first arrival (FormShot ignores it later anyway), and a non-complete sync leaves out keys where nothing changed; a sync with nothing in it is not sent. A complete sync sends every key, unchanged ones as placement only, because FormShot hides any key a complete sync leaves out. Multi-material objects split per used slot (`key`, `key#slot`); slot indices are clamped to the last slot as Blender renders them, and an object with zero or one material is never split. A split piece's name suffix is remembered, so a placement-only update keeps "Monkey (Red paint)" instead of sending a rename. Keys that vanish (an object deleted or hidden, or a slot no longer used) go into `deletes`. `txn` is the time in milliseconds, kept increasing, so a new Blender session never sends a number older than FormShot's last applied one (the engine side parses it as u64). After a refused sync the caller resets the builder, so the next send is full.

## formshot_link/blender.py

### assign_keys · stable keys
- refers-to: formshot_link/blender.py :: assign_keys, KEY_PROP
- kind: rationale
- logged: v0.13.0 · 2026-12-05
Keys live in the object custom property `formshot_link_key` (a uuid4), so they survive save and reload and renames. Duplicating an object copies the property; when two objects share a key, the one whose name matches what was last sent keeps it and the others get new keys. Library objects cannot be written and are keyed `lib:<name_full>`. Keys are written in operators and the timer, never in the depsgraph handler. Instances are keyed `<instancer key>:<persistent id>` without Blender's 0x7fffffff padding. A text object lists itself once more as an instance of its own geometry; such self-instances are skipped. `view_layer.objects` can hold a None entry right after an object is removed and before the view layer is synced (seen in bpy 4.2), so it is skipped.

### mesh_of, material_info, metadata_of · reading the scene
- refers-to: formshot_link/blender.py :: mesh_of, principled, material_info, metadata_of
- kind: rationale
- logged: v0.13.0 · 2026-12-05
Meshes come from the evaluated object's `to_mesh()` with one vertex per face corner (positions gathered through the corner vertex index, `corner_normals`, the active UV map), triangles from `loop_triangles` and their material index; `foreach_get` into `array` buffers, no numpy, so the add-on needs nothing beyond the standard library and `bpy`. `corner_normals` exists from Blender 4.1, below the 4.2 floor. The material is the Principled BSDF feeding the active output (else the first one); a linked socket falls back to the material's viewport values; emission is colour times strength (`Emission Color` from 4.0). Metadata leaves out names starting with `_`, `link.` or `source.` (the engine refuses the latter two) and the key property.

### send, tick, on_depsgraph_update · auto sync and camera
- refers-to: formshot_link/blender.py :: send, auto_sync, tick, on_depsgraph_update, mirror_camera, camera_state
- kind: rationale
- logged: v0.13.0 · 2026-12-05
The depsgraph handler only marks: dirty objects for geometry updates, everything dirty for geometry updates on other data (meshes, node trees, collections), and a pending flag with the time. It marks while connected even with Auto Sync off, and Send All and Send Selected read every mesh anyway (the digest decides what goes out), so an edit made with Auto Sync off is never lost. One timer every 0.05 s, registered on connect and ending itself when disconnected, sends the auto sync once 0.25 s passed without updates and no sync is waiting for its answer, and mirrors the camera at most 20 times a second when it changed. Auto Sync is not complete: deletions are found by comparing the keys present with those sent. Scope Sent limits it to keys already sent. The viewport camera uses a 72 mm sensor, Blender's own viewport convention; the scene camera's horizontal sensor follows sensor fit and the render's aspect. A file load restarts the builder under the new file's source name and says `link.hello` again.

## Verification

### (add-on) · what ran
- refers-to: formshot_link/* :: (all)
- kind: verification
- logged: v0.13.0 · 2026-12-05
`bpy` installed from PyPI in scratch venvs: bpy 4.5.17 LTS and bpy 4.2.23 LTS (Python 3.11 through uv). Neither the scripting channel (contract A) nor the link commands (contract D) exist at base `5b0fe6ec`, so every run was against a stand-in channel in the builder's scratch folder: it writes the discovery file (0700 folder, 0600 file), checks the token (a wrong one gets one error and the connection closes), answers `hello` and `link.hello`, validates every `link.sync` against contract D (allowed fields, txn order, matrix shape, base64 buffer sizes, normal and uv counts, index range, first arrival with a mesh, material ranges, str to str metadata) and `link.camera`, and writes the visible parts as an OBJ. Pure Python (no `bpy` imported, checked): hand-made cube data, a complete sync (3 parts, a two-material body split in two), an unchanged rebuild sending nothing, a placement-only move, a delete, a stale txn refused, a camera, a wrong token. Headless Blender 4.5 and 4.2, add-on registered from the folder, a scene with a default cube with custom properties, a two-material smooth monkey parented to it, a bevelled cylinder, two collection instances and a text object: Connect, Send All (7 parts, 1520 triangles, 3 materials), Send Selected unchanged (nothing sent), Auto Sync after moving the cube and changing the bevel (4 upserts, one mesh), a duplicate given a new key (1 upsert), hiding the text (1 delete), scene camera mirrored twice, Send All at unit scale 0.01 after a geometry change made with Auto Sync off (the changed mesh resent) and back at 1.0, Disconnect, unregister; every message accepted, 0 errors, on both versions. The received OBJ read by `formshot-engine info` (base13): bounds x -3.8..3.18, y -0.5..1.99, z -1..2.2 as expected for the Blender scene turned Y up; rendered at 480x320, 16 samples, every object upright on the floor. The zip of the README's install steps was built and lists the five add-on files and LICENSE.

### (add-on) · what did not run, and a bpy module exit fault
- refers-to: formshot_link/blender.py :: ensure_timer
- kind: verification
- logged: v0.13.0 · 2026-12-05
Not run: the Blender application with its interface (the panel was registered but never drawn, the timer and the depsgraph handler were driven by hand because the bpy module has no event loop), the Viewport camera source (no 3D view without a window), installing the zip through Blender's extension installer, the real scripting channel and link-engine commands (being built in other worktrees at the same time), Windows and macOS. In the bpy module only, after a run finished and every message was answered, the process sometimes failed at exit: a segmentation fault in about 1 of 6 runs on 4.2, and once a hang on 4.5 in bpy's own exit handler (`GlobalState::~GlobalState` waiting on `delayed_close_thread_run`, gdb backtrace, no Python frame). Runs without the add-on's timer did not show it (0 of 10 each), a bare timer register and unregister did not either (0 of 12), so it is a teardown fault of the bpy module, not of the add-on's work; the scratch driver ends with `os._exit(0)` after flushing.
