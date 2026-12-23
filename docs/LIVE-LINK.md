# Live links: keeping a modelling tool's scene in step with FormShot

A live link lets a modelling tool (a Blender add-on, a CAD plug-in, a script) send its objects to FormShot as it edits them: first the whole scene, then only what moved or changed shape. FormShot keeps the parts in a group of their own, so the person can dress, light and render them while the model is still being made, and nothing they do in FormShot is lost when the next change arrives. This page is the protocol, for anyone writing a client. The commands are in `native/crates/fsh-commands/src/ext/link.rs` with `ext/link/` (`wire.rs` reads and checks a request, `sync.rs` applies it, `book.rs` holds what the engine remembers between calls); the rationale and what ran are in [`native/HASHOUT_LOG.md`](../native/HASHOUT_LOG.md) under "Live links".

## How a client reaches the engine

The five `link.*` commands are ordinary engine commands in the catalogue, so they travel like any other:

- through the scripting channel: the service writes `<home>/.formshot/scripting.json` with a port and a token, and a client sends newline-delimited JSON such as `{"id": 1, "token": "...", "op": "link.sync", ...arguments}` (the channel's ops `link.hello`, `link.sync`, `link.camera` and `link.status` forward the same arguments to these commands; see [`SCRIPTING.md`](SCRIPTING.md));
- through `formshot-engine dispatch`, one JSON line `{"id", "name", "args"}` per command on stdin, which is how the recorded sequences below were run;
- through the service's `/api/engine/dispatch` and the MCP tools, like every catalogue command.

## Conventions

| What | Convention |
| --- | --- |
| Units and axes | metres, Y up, right-handed, the conventions of [`EXPORT.md`](EXPORT.md). A Z-up client turns its matrices before sending (for Blender: `(x, y, z)` becomes `(x, z, -y)`) |
| `matrix` | 16 numbers, column-major (translation in elements 12, 13, 14), the object's **world** placement in the client's scene. FormShot places the object relative to the link's group, so moving or turning the group in FormShot moves the whole link. The last row must be `0, 0, 0, 1`; a singular matrix is refused. Shear is dropped (FormShot stores translation, rotation and scale) |
| Buffers | standard base64 with padding, of little-endian values: `positions` and `normals` float32 x, y, z per vertex, `uvs` float32 u, v per vertex with v pointing **down** (0 at the top of the picture, as glTF has it; FormShot flips it), `indices` uint32, three per triangle |
| Triangle soup | `indices` left out: every three vertices are one triangle |
| Colours | linear RGB, 0 to 1 (`base_color`), and linear RGB of any size for `emission`; FormShot converts them to its ACEScg working space |
| Keys | the client's stable name for each object, 1 to 512 bytes, unique within the link. A key is never reused for another object |
| `source` | the link's stable name, chosen by the client (for example `blender:/work/chair.blend`): one source, one group of parts |
| `txn` | a whole number that grows with each sync of the source |

## Commands

| Command | What it does |
| --- | --- |
| `link.hello {source, client?, protocol?, material_policy?}` | Starts a session. Names the client (shown in `link.status` and used to name a new group: "<client> link"), forgets the source's last `txn`, so a restarted client may count from 0 again, and sets the material policy (`first` by default, or `client`; see below). Answers `{protocol, material_policy, source, group}`: `protocol` is the lower of the client's (1 when absent) and FormShot's, 2; `group` the link's group node id or null before the first sync. Changes nothing in the document |
| `link.sync {source, txn, label?, complete?, upserts?, deletes?, material_policy?, time?, clips?}` | Brings the link's parts in step, as **one** undo step labelled `label` (default "Live link") and one render restart. `material_policy` sets the link's policy from this sync on; `time` and `clips` carry motion (see Motion) |
| `link.camera {source, position, target, focal_length_mm, sensor_width_mm?}` | Sets the active camera (sensor 36 mm when absent, up along +Y). Calls that follow each other within half a second merge into one undo step, as a drag in the window does; a pause, a sync, any other edit or another link's camera starts a new one |
| `link.status {source?}` | `{links: [{source, group, client, protocol, connected, parts, hidden, last_txn, syncs, seconds_since_sync, seconds_since_camera}]}`, every link of the document and session, or only one; `connected` is true once the source said `link.hello` in this engine session and stays true after the client's channel closes, until `link.forget` or a new engine |
| `link.forget {source}` | Drops the link's bookkeeping and keeps its parts as ordinary parts, as one undo step: the group and the parts lose their `link.*` metadata, so the next sync from that source starts a new group |

### One upsert

```json
{"key": "Cube.001", "name": "Lid", "parent": "Cube", "matrix": [1,0,0,0, 0,1,0,0, 0,0,1,0, 0,0.12,0, 1],
 "mesh": {"positions": "...", "normals": "...", "uvs": "...", "indices": "..."},
 "material": {"name": "Lid paint", "base_color": [0.8, 0.1, 0.05], "metallic": 0, "roughness": 0.35, "opacity": 1, "emission": [0, 0, 0]},
 "metadata": {"blender.collection": "Body"}}
```

Only `key` is required. `name` is used on first arrival (the key when absent). `parent` is the key of another object of the link, null for the top of the link, and absent to keep the current parent; a parent the link has never sent places the object at the top with a warning. `matrix` absent keeps the placement. `mesh` absent moves the object only; an object that first arrives without a mesh becomes a group, and a group keeps no shape (a later mesh for it is left out with a warning, so send meshes from the start). `material` needs `name` and `base_color`; `metallic` defaults to 0, `roughness` to 0.5, `opacity` to 1 (protocol 1; see protocol 2 below for the rest). `curves` replaces `mesh` for hair and fur (protocol 2, 0.27.0): `positions` float32 x, y, z per point, `counts` uint32 points per strand (2 to 4096), `radii` float32 per point in metres, and optionally `colours` float32 linear r, g, b per point and `uvs` float32 u, v per point (the strand's root uv, v down); the part becomes a strand part, a resend with other strands reshapes it like a mesh, and sending both `mesh` and `curves` is refused. `metadata` values are texts set on the part; an empty text removes the field; keys starting with `link.` or `source.` are FormShot's and are refused.

The two stylized female bodies of form3d-basemeshes wear a base layer that is part of their surface. Sent as form3d's document has them, in one skin colour, they arrive with the layer cut out into a part of its own: opaque grey, under the body, with the key `<body's key>#base-layer` (0.33.0). FormShot knows them by their triangles and edge lengths in any pose and at any scale; a sender that cuts, welds or reorders the triangles colours the layer itself.

### Materials in protocol 2

A protocol 2 client sends the whole look of a material, so skin, eyes and fabrics arrive as they should be rendered instead of as a base colour. A protocol 1 material is still read as it always was; the protocol 2 fields may be sent by any client and need no `link.hello`.

```json
{"name": "Skin", "preset": "skin/skin-medium",
 "surface": {"subsurface_radius": 0.0035, "coat_roughness": 0.3},
 "textures": {"base_color": {"path": "/work/head/albedo.png"},
              "subsurface_color": {"path": "/work/head/albedo.png"},
              "subsurface_weight": {"data": "<base64 PNG>", "channel": "r"},
              "normal": {"path": "/work/head/normal.png", "uv_set": 0}}}
```

| Field | Meaning |
| --- | --- |
| `type` | start from this material type's defaults (`material.types`: `skin`, `eye_cornea`, `fabric`, ...) |
| `preset` | start from this library preset (`library.list`), as `library.apply` makes it, graph included; not with `type` |
| `base_color`, `metallic`, `roughness`, `opacity`, `emission` | as in protocol 1, set over the type or preset when given; `base_color` is needed only when none of `type`, `preset`, `surface`, `textures` is sent |
| `surface` | surface parameters by their FormShot names (those `material.set_params` takes, `docs/MATERIALS.md`), set over the rest. Colours (`base_color`, `specular_color`, `transmission_color`, `subsurface_color`, `coat_color`, `fuzz_color`, `emission_color`, `fibre_color`, `transmission_scatter`) are linear RGB like every colour on the link and are converted to ACEScg; everything else is taken as FormShot stores it (`subsurface_radius_scale` is three numbers, not a colour) |
| `textures` | texture slots by input name (`material.set_slot` lists the inputs: base colour, roughness, metalness, normal, bump, the subsurface and fuzz inputs, ...), each with `path` (an image file) or `data` (the image's bytes, base64) and optionally `colour_space`, `uv_set`, `channel`, `multiply`, `strength`, `flip_y`, `scale` and `offset` with the meanings of a slot. A PNG, JPEG, HDR or EXR of at most 256 MiB is kept inside the project; a path that is missing or not a picture stays a path and the render reports it |

With no `type` or `preset` a protocol 2 material starts from the Generic type.

**Material policy.** `first` (the default) keeps the protocol 1 rule: a material is used when its part first arrives and is FormShot's afterwards. `client` lets the link keep writing the materials it made: on every sync, each material the upserts name (once per name) is written again (type, parameters, graph, slots) when the sent look differs from it, until the person changes that material in FormShot. From then on it is FormShot's and the link leaves it alone, which the reply counts under `materials_kept`. The link tells the two apart by a signature of each material as it last wrote it, kept in the group's `link.looks` field; materials made before 0.26.0, without a signature, count as FormShot's. A part keeps the material it first arrived with whichever policy is in force. Labels are FormShot's under both policies.

### Who owns what

| The client owns | FormShot owns, once the part exists |
| --- | --- |
| shape (`mesh`), placement (`matrix`, `parent`), the metadata fields it sends | name, material, labels, visibility, locks, set and variant membership, everything set in FormShot |

So, under the default policy, a material is used **only when the part first arrives**. Objects of one link that send the same material name share one FormShot material (the link remembers which material each name became, in its group's `link.materials` field), and once the person recolours it, tints it or swaps a library preset onto the part, later syncs never touch it. A new shape replaces the part's mesh in place (the part keeps its id, material and every setting). A part the person locked keeps its placement and shape, with a warning in the reply.

### Motion

Two optional fields of protocol 2 (0.31.0) let a client send characters that move; any client may send them without `link.hello` asking for more.

- **Streamed placements.** With `time` (seconds), every upsert that sends a `matrix` is also keyed at that time: translation, rotation and scale keys, linear, on the part (`anim.key`, replacing a key already at that time), and the timeline's end moves out to `time` when it is earlier. A client plays its own animation and sends one sync per frame with that frame's time; the keys build up and the result plays on FormShot's timeline after the client stops. Without `time` a sync places parts as it always did; once a part has keys its stored placement no longer shows while the timeline plays.
- **Clips.** `clips` is `{name: base64 F3CLIP}`, and an upsert's `motion {clip, joint, start?, cycles?, in_place?}` makes the object follow that joint of that clip, baked as `anim.apply_clip` bakes it ([`ANIMATION.md`](ANIMATION.md), Characters with motion) with the link's group as the clip's space and the placement the sync gives the object as its rest. Objects whose parent also has motion follow relative to it. An upsert with `motion` is not keyed by `time`. A clip that is not a valid F3CLIP, a `motion` naming a clip the sync does not carry or a joint the clip lacks, and `cycles` outside 1 to 1000 refuse the whole sync, as other refusals do.

A locked part keeps its keys; the reply warns. The reply counts `keyed` (parts keyed at `time`) and `animated` (parts bound to a clip).

### Deleting, hiding and complete syncs

FormShot never removes a linked part: a key in `deletes` hides the part, and a `complete` sync (the upserts are the client's whole scene) hides every key of the link it did not send. Parts hidden by the link carry `link.hidden`; when their key is sent again they show again. A part the person hid in FormShot stays hidden whatever the client sends.

### Transactions

The engine remembers the last `txn` applied for each source in this session. A sync whose `txn` is **older** is refused with the code `stale_txn` and changes nothing; the same `txn` again is applied (a resend). `link.hello` forgets the number, so a client that restarts says hello first.

### Replies

A sync answers the change like every document command (`change`, `reset`, `revision`, `dirty`, `created`), and:

| Field | Meaning |
| --- | --- |
| `group` | the link's group node id |
| `ids` | `{key: node id}` for every key sent |
| `added`, `moved`, `reshaped`, `reparented` | objects added, given a new placement, given a new shape, put under another parent |
| `shown`, `hidden` | parts shown again, parts hidden by `deletes` or `complete` |
| `unchanged`, `unknown_deletes` | upserts that changed nothing, deleted keys the link never sent |
| `material_policy`, `materials_updated`, `materials_kept` | the link's policy after this sync; existing materials the link wrote again; materials it left because the person changed them (client policy) |
| `keyed`, `animated` | parts whose placement was keyed at `time`; parts bound to a clip (0.31.0) |
| `warnings` | sentences: a missing parent, a locked part, a mesh for a group |
| `txn`, `source`, `ms` | echoes, and the time the engine spent |

A sync that changes nothing answers `change: "none"` and adds no undo step.

### Refusals

The whole request is read and every buffer decoded before the document is touched, so a malformed sync is refused with one sentence (code `invalid_arguments`) and **nothing changes**. Among the refusals: a character outside the base64 alphabet or a length that is not a multiple of 4, a buffer whose byte count is not a whole number of items, an index past the last vertex, a triangle soup whose vertex count is not a multiple of 3, normals or uvs whose count differs from the positions, a value that is not finite, a matrix that is singular or not 16 numbers, a colour outside 0 to 1, a key sent twice or both sent and deleted, parents that form a loop, a metadata key starting with `link.` or `source.`, and any argument the schema does not name. For protocol 2 materials: both `type` and `preset`, an unknown type or preset, a `surface` key that is not a surface parameter or a value out of its range, a texture for an input no slot drives, a texture with both or neither of `path` and `data`, data that is not a PNG, JPEG, HDR or EXR, and a material policy other than `first` or `client`.

## A client in a few lines

```python
import base64, json, socket, struct, pathlib

info = json.loads((pathlib.Path.home() / ".formshot" / "scripting.json").read_text())
sock = socket.create_connection(("127.0.0.1", info["port"]))
stream = sock.makefile("rw", encoding="utf-8")

def call(op, **args):
    stream.write(json.dumps({"id": op, "token": info["token"], "op": op, **args}) + "\n")
    stream.flush()
    return json.loads(stream.readline())

def buf(fmt, values):
    return base64.b64encode(struct.pack("<%d%s" % (len(values), fmt), *values)).decode()

call("link.hello", source="demo", client="Demo 1.0", protocol=1)
tri = {"positions": buf("f", [0, 0, 0, 1, 0, 0, 0, 1, 0])}
call("link.sync", source="demo", txn=1, complete=True, label="First sync",
     upserts=[{"key": "t", "name": "Triangle", "matrix": [1,0,0,0, 0,1,0,0, 0,0,1,0, 0,0,0,1], "mesh": tri,
               "material": {"name": "Red", "base_color": [0.8, 0.05, 0.05]}}])
call("link.sync", source="demo", txn=2, upserts=[{"key": "t", "matrix": [1,0,0,0, 0,1,0,0, 0,0,1,0, 0,0.5,0,1]}])
```

## Bookkeeping and limits

Everything the next sync needs lives in the document, so it survives saving, reopening and undo: the group carries `link.source` (and `link.materials` and `link.looks`), each part `link.of` (the source) and `link.key`. A part FormShot copies keeps those fields, but the original (the lowest id) is the one the key names, so copies are never moved or hidden by the link. What the engine keeps in memory per session (the client's name, the last `txn`, the counts and the camera timing) starts empty with each engine and after `link.hello`.

One sync of a mesh of a million triangles (999,698, indexed, with normals and uvs; 37 MB of JSON) took 0.42 s from request to reply in the debug-profile engine with 17 ms of it applying the change, and the engine's peak memory was 229 MiB; the same as a triangle soup (3 million vertices, 48 MB of JSON) took 0.56 s and 348 MiB. With the crash journal the service keeps (`dispatch --journal`), the first sync took 5.9 s and 595 MiB, about what `file.import` of the same million triangles from an STL file takes there (5.2 s, 417 MiB): the journal writes the new mesh as JSON in both cases. Moving that part took under a millisecond, and a resend of an unchanged mesh is compared and skipped. Send a mesh only when its shape changed.
