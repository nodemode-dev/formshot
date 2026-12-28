# The command line: `formshot-engine`

`formshot-engine` is FormShot's engine as a program: it renders, reads and converts files, lists devices, checks itself and answers engine commands as JSON lines, with no service and no window. It is built from `native/crates/fsh-cli` (`./formshot engine build`); every subcommand drives the same engine commands as the window, so a render here matches a render there. This page covers every subcommand, the render setups of a project (cameras, shots, configurations and studio presets by name), file names and skipping, the self-test, the guide and the render farm's `worker` and `farm` subcommands. The render queue, its formats and passes are described in [`OUTPUT.md`](OUTPUT.md), sequences and movies in [`VIDEO.md`](VIDEO.md); the rationale is in [`native/HASHOUT_LOG.md`](../native/HASHOUT_LOG.md) under fsh-cli.

## Subcommands

| Subcommand | What it does |
| --- | --- |
| `render <input> <output> [options]` | Renders a model, a `.fshot` project or the word `sample` to a picture, a frame sequence or a movie. |
| `info <file> [--json]` | What a model or project holds: counts, bounds, materials, cameras, render settings, and for a model the import report. |
| `probe <file> [--json]` | Reads a model without importing it: format, units, up axis, bounds and warnings. |
| `reimport <project.fshot> [output.fshot]` | Reads every imported model of a project again and saves the result. |
| `convert <input> <output.fshot or .glb>` | Imports a model and saves it as a project or a GLB. |
| `devices [--json]` | The CPU and every GPU adapter, with backend, ray queries and availability. |
| `bench [options]` | Times each device on the sample scene and compares its picture with the CPU's. |
| `selftest [options]` | Renders a built-in 256 by 160 scene on every device and prints a Markdown report. |
| `guide [PAGE] [--json]` | The guide for agents and scripts: its pages, or one page with its examples. |
| `catalogue` | Every engine command with its arguments as JSON. |
| `dispatch [--journal DIR]` | Engine commands as JSON lines on stdin, one reply line each. |
| `worker [--bind ADDR] [--port N] [--name NAME] [--slots N] [--threads N] [--device D] [--cache DIR] [--once]` | Renders jobs for dispatchers on other machines (the render farm). |
| `farm token status\|create\|import\|export` | The farm token every machine of one farm shares. |
| `farm workers HOST[:PORT],...` | Connects to each worker, shakes hands and prints what it answered. |
| `farm submit <project.fshot> --workers ... --out DIR (--all-shots \| --all-configs \| --frames A-B \| --current)` | Renders a project's jobs on the workers and waits for every picture. |
| `version`, `help` | The version and the usage text. |

Exit codes: 0 when the work is done, 1 when it failed (the reason on stderr), 2 for a usage mistake (the reason, then the usage text). Progress goes to stderr, results to stdout. Options without a value (`--denoise`, `--all-shots`, `--skip-existing`, ...) also take `=yes` or `=no`.

## Render options

The picture options (`--samples`, `--width`, `--height`, `--threads`, `--seed`, `--exposure`, `--tonemap`, `--denoise`, `--environment`, `--transparent`, `--device`), the queue options (`--passes`, `--format`, `--depth`, `--float`), the sequence options (`--frames`, `--turntable`, `--fps`, `--quality`, `--keep-frames`, `--motion-blur`, `--spectral`) and the import options for model files (`--units`, `--up`, `--floor`, `--center`, `--merge`) are listed by `formshot-engine help`. A picture with `.png`, `.hdr` or `.exr` and none of the queue options takes the still path; `.jpg`, `.tif`, `.psd` or a queue option goes through the render queue; `.mp4`, `.webm`, `.mov`, `.gif`, `--frames` or `--turntable` renders a sequence.

**The two kinds of EXR.** The still path (`out.exr` with no queue option, and `render.still` and `file.export_image` in the engine) writes 32-bit float linear sRGB as developed, with exposure and grade applied, RGB multiplied by alpha, and names the sRGB (Rec. 709, D65) chromaticities in the file. The queue (for example `--passes` or `--float`) writes scene-linear ACEScg before exposure, also multiplied by alpha, with the ACEScg chromaticities. A compositor that reads chromaticities places both correctly; their pixel values differ.

## Render setups

A project keeps saved cameras, shots, a configurator and can take studio presets. `render` chooses them by name:

| Option | What it applies |
| --- | --- |
| `--studio S` | A studio preset: a built-in or user preset by id or name (`studio.list`), or the path of a preset `.json` file (`studio.apply`). |
| `--shot S` | A shot by name or id (`shot.apply`). |
| `--config C` | A configuration of the configurator by its name, such as `Colour Gold`, or by its choice names, such as `Gold` (`config.list` names them, `config.apply` applies one). |
| `--camera C` | A saved camera by name (or its index), made the active camera (`camera.set_active`). |
| `--all-shots` | Every shot, one output each. |
| `--all-configs` | Every valid configuration, one output each; with `--all-shots`, every pair of a configuration and a shot. |

**Names.** A name matches a camera, shot, configuration or preset with exactly that name; else one with that id; else one whose name matches ignoring case. Two shots with the same name are never guessed between: the message gives their ids. An unknown name is refused before anything renders, and the message lists the names there are:

```text
$ formshot-engine render chair.fshot out/x.png --shot Nope
formshot-engine: no shot named "Nope": the shots are "Hero front", "Detail top", "Gold look"
```

`--shot` with `--all-shots`, or `--config` with `--all-configs`, is a usage mistake; `--all-shots` on a document without shots (or `--all-configs` without configurations) fails with a sentence saying so.

**Order.** The studio preset is applied once, first. Then, for each setup, the shot, the configuration and the camera are applied in that order, and last the command line's own overrides (`--environment`, `--motion-blur`, `--spectral`; size, samples and the rest go to the render itself). So a configuration's materials win over a shot that keeps its variants, an explicit camera wins over the shot's, and a shot that keeps its environment brings that environment back over the studio's. A studio preset replaces the document's cameras unless `--camera` is given, in which case its cameras are added after the document's so the camera can be either. Studio presets carry render settings (samples, bounces, denoise); give `--samples`, `--width` and `--height` to keep a quick render quick.

**Every setup starts from the same document.** Each setup runs inside a history group that is abandoned after its render, so the second shot is not rendered over the first one's changes and the document is never saved. `config.render_all` and `shot.render` keep the document unchanged the same way with copies.

## File names

Without `--name`, a single render writes the output as given, and `--all-shots` or `--all-configs` writes `<output stem>_<setup>.<ext>` in the output's folder (`out/shots.png` becomes `out/shots_Hero front.png`, `out/shots_Detail top.png`, ...). `--name T` gives the file name without extension for each output, in the output's folder, with these tokens:

| Token | Value |
| --- | --- |
| `{name}` | The setup: the configuration and shot names (`Colour Gold Hero front`), one of them, or the output's stem when neither is chosen. |
| `{shot}` | The shot's name. |
| `{config}` | The configuration's name. |
| `{frame}` | Four digits: the frame of a sequence, or the document's current frame (1 when no time is set) for a still. |

Values are made safe for a file name by the render queue's rule (letters, digits, spaces and `- _ . ( )` kept, anything else becomes `_`). `{shot}` without a shot or `{config}` without a configuration is a usage mistake, as is any other token or a name holding a folder. Two setups that would write the same file (two shots with the same name) get `_2`, `_3`, ... For a sequence, the frame number goes where `{frame}` is, or after `_` at the end when the name has none, as before. The extension is the output's; through the queue the file takes its format's extension (`.jpeg` is written as `.jpg`).

```text
formshot-engine render chair.fshot out/all.png --all-shots --all-configs --name "{config} - {shot}"
formshot-engine render chair.fshot out/turn.png --shot "Hero front" --turntable 36 --name "{shot}_{frame}"
formshot-engine render chair.fshot out/hero.png --config Gold --camera Front --studio dark-hero --samples 64
```

## Skipping what exists

`--skip-existing` leaves out each output whose file exists: for a picture its beauty file (with the format's extension through the queue; passes beside it are not looked at), for a movie the movie file, and for a frame sequence each frame whose beauty file exists. The frames still missing are rendered as runs (`anim.render` with `frames` for each run), so a long turntable that stopped can be finished by running the same command again. A run where everything exists renders nothing and says so:

```text
setup 1/3: Hero front
skipped out/shots_Hero front.png (the file exists)
...
3 setups: 0 rendered, 3 skipped
```

## Self-test

`formshot-engine selftest [--samples N] [--threads T] [--report FILE]` renders the built-in sample scene at 256 by 160 pixels, seed 1, no denoise (32 samples per pixel unless `--samples` says otherwise), on every device `devices` lists, the CPU first. The CPU picture is the reference: it must be finite and not black. Each GPU's picture is compared with it as the root mean square (RMS) and mean absolute (MAD) linear difference; a GPU passes when its MAD is at most 0.005, the bar the GPU tracer is held to at equal samples. A GPU that falls back to the CPU is reported as `fell back`, an unavailable one as `skipped`. The report is short Markdown with no paths, printed to stdout and written to `--report FILE` too; the exit code is 1 when a device that is there did not pass.

```text
| Device | Backend | Drew | Render s | RMS | MAD | Result |
| --- | --- | --- | ---: | ---: | ---: | --- |
| cpu | cpu | cpu | 3.29 | 0.00000 | 0.00000 | reference |
| gpu:0 | Vulkan | gpu:0 | 24.06 | 0.00020 | 0.00001 | pass |
| gpu:1 | Gl | gpu:1 | 2.28 | 0.00020 | 0.00001 | pass |
```

These numbers are from software drivers (lavapipe Vulkan and llvmpipe GL); the render time includes building the GPU pipelines on first use.

## The guide

`formshot-engine guide` lists the pages of the guide for agents and scripts with their titles and summaries, and `formshot-engine guide <page>` prints one page as Markdown with its examples, one JSON command line each (`{"name", "args"}`, ready for `dispatch`), then the name of the next page. An unknown page is refused with the list of pages. It runs the engine command `help.guide` through dispatch; `--json` prints the command's reply as it is. An engine whose catalogue has no `help.guide` says so and exits 1:

```text
formshot-engine: this engine has no guide: its catalogue has no help.guide command (formshot-engine 0.12.0). `formshot-engine catalogue` lists every command with its arguments.
```

## Dispatch

`formshot-engine dispatch` reads `{"id", "name", "args"}` lines on stdin and answers `{"id", "result", "meta"}` or `{"id", "error", "meta"}` lines, `meta` being `{revision, content_revision}` after the command. `--journal DIR` keeps a crash journal (default `FORMSHOT_JOURNAL_DIR`). The service runs the engine this way when the Python binding is not built.

## The render farm

`worker` and `farm` are the two ends of the render farm ([`FARM.md`](FARM.md) has the wire, the bundle and the engine commands). Both need the farm token of `<home>/.formshot/farm/token`, where `<home>` is `FORMSHOT_HOME`, else the user's home folder.

```text
formshot-engine farm token create
formshot-engine farm token export /media/usb/farm.token      # then, on each worker machine:
formshot-engine farm token import /media/usb/farm.token
formshot-engine worker --bind 192.168.1.20 --slots 2 --name studio-1
formshot-engine farm workers 192.168.1.20,192.168.1.21
formshot-engine farm submit chair.fshot --workers 192.168.1.20,192.168.1.21 --frames 1-48 --step 2 --out /renders/chair
```

**`worker`.** Listens for dispatchers until it is stopped. `--bind` takes an IP address (default `127.0.0.1`, this machine only; anything else prints a note that every machine that reaches it and holds the token can send jobs), `--port` 1 to 65535 (default 7740), `--slots` 1 to 64 jobs at once (default 1), `--threads` CPU threads per job (default 0, every core), `--device` `cpu` (default), `gpu` or `auto`, `--cache` the bundle cache folder, `--once` to exit when the first dispatcher leaves, `--name` the name dispatchers show (default the host name). Each job renders through the code of `render`, so a picture equals the local render of the same job. `worker --help` prints the list. Without a token it exits 1 and says to run `farm token create` or `farm token import FILE`; Ctrl-C ends it.

**`farm token`.** `status` (the default) prints whether there is a token, its path and an 8-digit fingerprint, the same on every machine of one farm; `--json` prints those as one object. `create` makes the token (`--replace` replaces an existing one), `export FILE` writes it to a new file with mode 0600 and refuses an existing file, and `import FILE` reads a file another machine exported. The token itself is never printed.

**`farm workers`.** Takes comma-separated `HOST[:PORT]` addresses (port 7740 when absent; an IPv6 address in brackets), connects to each for up to `--timeout S` seconds (default 5, 0.5 to 120), and prints its name, version, cores, slots and devices or why it did not answer: unreachable when nothing listens there, refused when it answered but the handshake failed (most often another token) or it speaks another protocol. Exit 1 when any worker did not answer.

**`farm submit`.** Needs a saved `.fshot` project, `--workers` and `--out` (an output folder, made when missing), and exactly one of `--all-shots`, `--all-configs`, `--frames A-B` (with `--step N`) and `--current`. It opens the project only to list its shots, configurations and animation, packs it into a bundle, sends the batch, prints a line each time a worker or a job changes state, and waits for the end. The options `--width`, `--height`, `--samples`, `--seed`, `--transparent`, `--format png|jpeg|exr`, `--device`, `--camera` and `--studio` apply to every job as the same `render` options do; `--name T` and `--skip-existing` name and skip pictures as in [File names](#file-names) and [Skipping what exists](#skipping-what-exists), with the project's file name as the title and the default names `<project>_<shot or configuration>`, `<project>_<frame>` and `<project>`. `--json` prints the final batch status. Exit 1 when a job failed. A worker that does not answer is tried again after 1, 2, 4 seconds and so on up to every 30, so with no worker answering the command keeps waiting until it is stopped; run `farm workers` first to check the addresses.

## Environment

| Variable | Meaning |
| --- | --- |
| `FORMSHOT_HOME` | For the farm, the folder holding `.formshot/farm/` (the token and the kept workers); the user's home folder when unset. |
| `FORMSHOT_FARM_CACHE_MB` | The size a worker's bundle cache is trimmed to (default 4096). |
| `FORMSHOT_LIBRARY` | The material library and studio presets folder (`assets/library`); found beside the program or above it otherwise. `--studio` by name needs it. |
| `FORMSHOT_JOURNAL_DIR` | Default crash journal folder of `dispatch`. |
| `FORMSHOT_FFMPEG` | The ffmpeg program for movie outputs. |
| `FORMSHOT_GPU_FEATURES=allow` | Lets the GPU engine draw scenes it lists only feature refusals for. |
| `FORMSHOT_GPU_FAULT=refuse`, `open`, `pass` | Forces a GPU refusal, a failed open or a lost device (development); `selftest` then reports `fell back`. |
| `VK_ICD_FILENAMES` | The Vulkan driver to load, for example a software one. |
