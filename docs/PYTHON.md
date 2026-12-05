# Python scripting

FormShot ships a Python client for its local scripting channel (described in [`SCRIPTING.md`](SCRIPTING.md)): the package `formshot` in `python/formshot/`. It uses the Python standard library only (Python 3.10 or later), so a script needs nothing installed. Scripts, plugins ([`PLUGINS.md`](PLUGINS.md)) and live links ([`LIVE-LINK.md`](LIVE-LINK.md)) all talk to FormShot through it.

```python
import formshot

fs = formshot.connect()
summary = fs.scene.summary()
for camera in summary["cameras"]:
    fs.camera.set_active(index=camera["index"])
    fs.render.still(path=f"/tmp/{camera['name']}.png", width=1280, height=720, samples=64)
```

## Running a script

`./formshot script FILE [args ...]` runs a file with `python/` on its import path, so `import formshot` works without installing anything. The script runs in the folder the command was typed in, sees its own arguments in `sys.argv`, and can import modules that sit beside it. `./formshot script -c CODE` runs a line of code, and `./formshot script -` reads the script from standard input. It runs with the `python3` on your path, so packages you installed for that Python (with `pip install --user` or in an active virtual environment) and `PYTHONPATH` are available to the script.

Before the script starts, the command checks that a FormShot service answers on the channel. When none does, it stops with a sentence saying why; with `--service` it starts one without a window (`./formshot serve --headless`), waits for it to answer, and leaves it running for the next script. The service's log goes to `formshot-service.log` in the system temporary folder.

A script can also be run by any Python 3.10 or later with `python/` on its path (`PYTHONPATH=python python3 my_script.py`), or by copying the `formshot` folder next to it.

## Connecting

`formshot.connect(name="my script")` finds the running FormShot and returns a `Client`. It looks in this order:

1. a port and token given to `connect(port=..., token=...)`;
2. the environment variables `FORMSHOT_SCRIPTING_PORT` and `FORMSHOT_SCRIPTING_TOKEN`, which FormShot sets for the plugins it runs;
3. the discovery file `<home>/.formshot/scripting.json`, where `<home>` is `FORMSHOT_HOME` when set and the user's home folder otherwise.

When nothing answers, `connect` raises `formshot.NotRunning` with the reason (no discovery file, a discovery file left by a service that has stopped, a port that refuses). The name is shown with each command in the window's console. The client says hello first, and keeps what the service answered in `fs.info`; `fs.version`, `fs.headless` and `fs.capabilities` read from it.

A client is also a context manager (`with formshot.connect() as fs:`), and `fs.close()` ends the connection. One client may be used from several threads at once: each request waits for its own answer, so a quick query answers while a long render on another thread is still running. `formshot.connect(timeout=30)` gives every request a time limit; without one, a request waits as long as the command takes.

## Commands

Every engine command is a method of the client, made at run time from the engine's catalogue, so new commands appear without a new client:

```python
fs.material.assign(ids=[5, 7], material=3)
fs.library.apply(id="metal/gold-satin", nodes=["5"])
fs.camera.set(index=0, position=[2, 1.2, 3], target=[0, 0.3, 0])
fs.undo()
```

Arguments are keywords, named and typed as in the command's JSON schema; a dict as the one positional argument works too (`fs.scene.rename({"id": 5, "name": "Lid"})`). A name that is a Python keyword takes a trailing underscore: the argument `from` is `from_=`, the group `import` is `fs.import_`. `help(fs.render.still)` shows the command's description and arguments, and `dir(fs)` and `dir(fs.material)` list the groups and commands.

The same call by name: `fs.call("material.assign", {"ids": [5]}, 60)`, where the optional third value is a time limit in seconds. `fs.catalogue()` returns the whole catalogue (cached; `refresh=True` reads it again), `fs.command_names()` the names, and `fs.describe(name)` one command's entry. `python/formshot/commands.md` lists every command with its Python call and arguments; `./formshot agents sync` regenerates it from the engine and `./formshot agents check` reports when it has drifted.

The client does not check arguments itself: the engine checks them, and a wrong name or value comes back as an error. A path is read by the service, not by the script, so give paths as absolute paths (`str(Path("out.png").resolve())`). `formshot.agent_output(make=True)` returns `<home>/.formshot/agent-output`, the folder a service without a window writes into, making it with private permissions when it is missing.

## Errors

| Exception | Raised when |
| --- | --- |
| `formshot.FormShotError` | the base of the others; carries `code` and `message` |
| `formshot.NotRunning` | no FormShot answers, or the discovery file is missing or stale |
| `formshot.ConnectionLost` | the connection closed or failed while the client was in use |
| `formshot.CommandError` | the service or the engine refused a request: `code` is the engine's code (`unknown_command`, `invalid_arguments`, `unknown_node`, `bad_token` and so on), `message` its sentence, `name` the command, and for a batch `index` the position of the command that failed |

A request that runs out of its time limit raises `FormShotError` with the code `timeout`; its late answer is dropped.

## Batches

A batch runs several commands as one undo step: FormShot opens a history group with the label, runs them in order, and closes the group. When one fails, the commands before it are undone, nothing is left half done, and `CommandError.index` says which one failed.

```python
with fs.batch("Dress the bottle") as batch:
    batch.library.apply(id="glass/window-glass-clear", nodes=["9"])
    batch.library.apply(id="metal/gold-satin", nodes=["5", "7"])
    batch.add("scene.rename", id=5, name="Cap")
print(batch.results)
```

Inside the `with` block, commands are collected rather than run (each returns its index in the batch), and the batch is sent when the block ends without an exception. `fs.batch(label, [(name, args), ...])` sends a list at once and returns the results.

## Events

```python
@fs.on("render_finished")
def done(event):
    print("rendered", event.get("path"))

event = fs.wait_for("saved", timeout=60)
```

`fs.on(name, callback)` subscribes to an event and calls the callback with an `Event` (a dict of the event's data with its `name`). The events are `selection`, `saved`, `opened`, `imported`, `render_finished` and `document_changed`; `"*"` subscribes to all of them. Callbacks run one at a time on a thread of their own, so a callback may call commands; an exception in a callback is printed and does not stop the others. `fs.off(name, callback)` removes one, and `fs.wait_for(name, timeout, where)` waits for the next matching event and returns it.

## The guide

`fs.guide()` lists the pages of FormShot's guide for agents and scripts, and `fs.guide(page)` returns one page's markdown and its examples (the engine's `help.guide`). The same pages are in `.claude/skills/formshot-rendering/references/guide/`.

## Live links

A live link mirrors objects from another program into FormShot ([`LIVE-LINK.md`](LIVE-LINK.md)). The client has helpers for it:

```python
link = fs.link("my-app")
link.hello()
part = formshot.upsert("body", "Body", positions=[[0, 0, 0], [1, 0, 0], [0, 1, 0]], indices=[0, 1, 2],
                       material={"name": "Body", "base_color": [0.8, 0.1, 0.1], "metallic": 0.0, "roughness": 0.4})
link.sync([part], label="Send body", complete=True)
link.camera(position=[2, 1, 3], target=[0, 0, 0], focal_length_mm=50)
print(link.status())
```

`formshot.upsert` builds one object of a sync, packing positions, normals, uvs and indices as base64 little-endian numbers (`formshot.pack_f32` and `formshot.pack_u32` do it alone); without positions the sync moves the object only. `link.sync` numbers each sync with a rising `txn` unless one is given. `link.forget()` drops the link's bookkeeping and keeps its parts. `fs.link.<command>` reaches the engine's `link.*` commands directly.

## Examples

`python/examples/` holds three scripts to start from:

| Script | What it does |
| --- | --- |
| `render_every_camera.py` | renders one picture per saved camera (`--width`, `--height`, `--samples`, `--format`, `--out`) and puts the active camera back |
| `dress_by_part_name.py` | matches words in part names to library search words or preset ids (built-in rules, or `--rules rules.json`) and applies the presets as one undo step; `--dry-run` shows the plan |
| `batch_export.py` | exports the open document, or every model in the files and folders given, to several formats (`--formats glb,usdz,obj`), with `--picture` for a preview render of each |

Without `--out`, they write into the agent output folder.

```sh
./formshot script python/examples/render_every_camera.py --width 1920 --height 1080 --samples 128
./formshot script python/examples/dress_by_part_name.py --dry-run
./formshot script --service python/examples/batch_export.py models/ --formats glb,usdz
```
