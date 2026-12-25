# Output: render passes, file formats and the render queue

This page describes how FormShot makes final pictures: the render passes both tracers can write beside the beauty, Cryptomatte, the image formats, and the render queue with its commands and file name templates. Rationale is in [`native/HASHOUT_LOG.md`](../native/HASHOUT_LOG.md) (fsh-scene, fsh-io, fsh-render-cpu, fsh-render-gpu and fsh-commands) and [`backend/HASHOUT_LOG.md`](../backend/HASHOUT_LOG.md); how the beauty is developed is in [`IMAGE.md`](IMAGE.md), how it is denoised in [`DENOISE.md`](DENOISE.md).

## Render passes

The document's `render.passes` is a list of pass names (left out of the file when empty); the groups `all`, `light`, `data`, `id` and `cryptomatte` stand for every pass of that class. `render.ao_distance` (metres, above 0 and at most 1000, default 1) is the reach of the ambient occlusion pass. An empty list means the beauty alone: no pass memory, no pass work, and pictures identical to an engine without passes.

| Pass | Channels | Class | Value |
| --- | --- | --- | --- |
| `diffuse_direct`, `diffuse_indirect` | R G B | light | mean ACEScg radiance, premultiplied like the beauty |
| `specular_direct`, `specular_indirect` | R G B | light | " |
| `transmission` | R G B | light | " (direct and indirect together) |
| `emission` | R G B | light | lamps and emissive surfaces seen directly |
| `environment` | R G B | light | the environment seen directly |
| `catcher_shadow`, `catcher_reflection` | R G B | light | the shadow catcher's shadowed background and its mirror |
| `depth` | Z | data | distance from the camera to the first hit along the ray, metres; 0 where nothing was hit |
| `normal` | R G B | data | world normal facing the camera (x, y, z), mean over hits |
| `position` | R G B | data | world position of the first hit, metres; 0 where nothing was hit |
| `albedo` | R G B | data | mean directional albedo (the catcher counts as white) |
| `roughness` | Y | data | specular roughness at the first hit, after textures |
| `uv` | U V | data | uv set 0 at the first hit (v up) |
| `object_id` | id | id | the first part hit's node id as a float (exact below 2^24); 0 for none |
| `material_id` | id | id | that part's material key; 0 for none or the default material |
| `alpha` | A | data | coverage, the beauty's alpha |
| `sample_count` | Y | data | samples the pixel took |
| `shadow` | Y | data | share of the sampled light blocked at the first hit (0 lit, 1 shadowed) |
| `ambient_occlusion` | Y | data | unoccluded share of one cosine ray of `ao_distance` per sample; 1 where nothing was hit |
| `crypto_object`, `crypto_material` | 00.R .. 02.A | cryptomatte | six (id, coverage) ranks by part name and by material name |

**How light is split.** Every contribution the beauty receives goes to exactly one light pass, so the nine light passes sum to the beauty (within float rounding: 4.8e-7 relative measured, on both tracers). Before the first scattering the contribution is emission, environment or catcher shadow. At the first surface the lobe the material's sample draws there decides the class for the rest of the path (diffuse, transmission, other reflection is specular; the catcher's mirror bounce is catcher reflection); direct is light arriving at that first surface, indirect everything later. Because the material model exposes no per-lobe evaluation, light sampled at that surface follows the lobe drawn there: the split is right on average but noisier per pass than an exact per-lobe split.

**Sampling.** Light passes, normal, albedo, alpha, shadow and ambient occlusion are means over the pixel's samples and follow adaptive sampling. Depth, position, roughness, uv and the two ids come from the pixel's first sample and are not filtered.

**Cryptomatte.** Each sample adds 1 to the first part (and its material) it sees; coverage is hits over samples. Ids are `MurmurHash3_32` of the part's name (parts with the same name share a matte) or the material's name (the default material is named "Default"), stored as floats in the Cryptomatte way (exponent clamped to 1..254). Up to 8 distinct ids per pixel are counted (a ninth's coverage is lost) and six ranks are written as three RGBA layers, `CryptoObject00..02` or `CryptoMaterial00..02`, with the attributes `cryptomatte/<key>/name`, `hash` (`MurmurHash3_32`), `conversion` (`uint32_to_float32`) and `manifest` (JSON of name to 8-hex hash), `key` being 7 hex digits of the hash of the layer name.

**Cost.** On the CPU, all 23 passes cost 11 to 25 percent more time (mostly the ambient occlusion ray). On the GPU a pixel's accumulation record grows from 64 bytes to 384 with every pass; a film whose pass records would pass the device's buffer limit is refused with the code `pass_memory` and the job renders on the CPU.

`render.passes` lists every pass with its channels, class and description and the groups.

## File formats

`fsh_io::write` writes every format in-house, with no image library.

| Format | Extension | Holds | Values | Options (queue names) |
| --- | --- | --- | --- | --- |
| OpenEXR | `.exr` | the beauty and every pass in one file (single part, `layer.channel` names) | scene-linear, the film's mean ACEScg radiance before exposure, premultiplied; chromaticities ACEScg | `precision` half (default) or float (depth, position, uv, ids, sample count and Cryptomatte are always float); `compression` none, zips, zip (default), piz |
| PSD | `.psd` | the beauty as a visible layer and each pass as a hidden layer | display-referred | `depth` 8 or 16; `compression` raw, rle, zip (default) |
| PNG | `.png` | one file per pass | display-referred | `depth` 8 or 16 |
| JPEG | `.jpg` | one file per pass, no alpha (composited over white) | display-referred | `quality` 1 to 100 (90) |
| TIFF | `.tif` | one file per pass | display-referred, or scene-linear with `float` | `depth` 8 or 16, `float` (32-bit), `compression` none or deflate (default) |

Display-referred files carry the beauty developed with the document's image style (exposure, grade, effects, display transform) with straight alpha; 16-bit files take the full-precision display value, except with an OpenColorIO transform, which keeps the 8-bit codes. Passes in display-referred files are developed previews (light passes like the beauty, data and ids by a fixed mapping: normals as `0.5 n + 0.5`, depth and sample count scaled by their maximum, ids as hashed colours); in EXR and float TIFF they are the raw values. Only the beauty is denoised, never a pass. EXR files also carry `formshot/project`, `formshot/exposure`, `formshot/size`, `formshot/colourSpace`, `formshot/displayTransform`, `formshot/camera`, `formshot/samples` and `formshot/alpha`.

Readers checked: OpenEXR 3.5.2 (every channel bit for bit), psd-tools and ag-psd, tifffile, Pillow, OpenCV and FormVis's own readers. Three-channel passes are named R G B so OpenEXR viewers open each as one layer. Limits: classic TIFF under 4 GiB, scanline EXR (no tiles or deep data), RGB PSD only, baseline JPEG without EXIF or ICC.

## The render queue

The queue renders one job at a time on its own thread with its own renderer, beside the viewport, which keeps refining (both share the processor cores, so each is slower). A job never changes the document or the viewport's renderer. The document is captured when a job is added, so later edits do not change it; a job for a saved project reads the file when it starts. The engine writes only into the job's folder (created when missing). The queue lives for the engine session and is not saved with the project; the WebAssembly engine answers `render.queue_add` with code `unsupported`.

### Adding a job

`render.queue_add` (every argument optional except `folder`):

| Argument | Default | Meaning |
| --- | --- | --- |
| `folder` | required | absolute output folder |
| `project` | the current document | a saved `.fshot` to render instead |
| `camera` | `"active"` | an index, a name, `"active"` or `"all"` (one job per camera, `{frame}` counting up) |
| `width`, `height` | the document's | 1 to 16384 |
| `samples`, `seed` | the document's | |
| `passes`, `ao_distance` | the document's | pass names or groups |
| `denoise` | the document's | denoise the beauty with the document's denoiser, final quality and strength |
| `transparent` | the document's background | |
| `alpha` | `transparent` | write an alpha channel with the beauty |
| `device` | the session's | `cpu`, `gpu` or `gpu:<n>`; a GPU that refuses or fails falls back to the CPU with a note |
| `format` | `"png"` | `exr`, `psd`, `png`, `jpeg`, `tiff` |
| `name` | `"{project}_{camera}_{pass}"` | file name template without extension |
| `depth`, `float`, `quality`, `compression`, `precision` | per format | see the table above |
| `overwrite` | false | replace files; otherwise `_2`, `_3`, ... are added |
| `frame` | 1 | the `{frame}` value |
| `label` | "" | free text shown in the list |
| `measurements` | false | draw the document's visible measurements into the beauty (see [`MEASURE.md`](MEASURE.md)) |

Answer: `{ok, change: "none", ids, jobs, queue}`. Refused with `invalid_arguments`: an unknown camera, pass, format or token, an option out of range, a relative folder.

### Name templates

Tokens: `{project}` (the document's title or the project file's name), `{camera}`, `{pass}` (`beauty` or the pass name; `beauty` for a single EXR or PSD file), `{date}` (YYYY-MM-DD) and `{time}` (HHMMSS), both in UTC when the job starts, `{frame}` (four digits), `{job}`, `{width}`, `{height}`, `{samples}`. Unknown tokens, `/`, `\`, `..` and empty names are refused; token values are made safe for file names (anything other than letters, digits, space, `-`, `_`, `.`, `(` and `)` becomes `_`). With a one-file-per-pass format and no `{pass}` in the template, `_<pass>` is added for every pass but the beauty.

Commands that queue several documents add tokens: `{shot}` (the shot's name, for `shot.render`, see [`SHOTS.md`](SHOTS.md)), `{config}` and `{variant}` (the configuration's name and the names of the active variants joined with " - ", for `config.render_all`, see [`CONFIGURATOR.md`](CONFIGURATOR.md)). Frame sequences use `{frame}` (see [`VIDEO.md`](VIDEO.md)).

### Jobs queued from a document prepared by a command

`shot.render`, `config.render_all`, `anim.render` and `measure.render` take `render.queue_add`'s arguments (without `project`) and queue one job per prepared document through one shared function. Each job renders a copy of the open document with a shot or a configuration applied, or evaluated at a frame's time, so the open document and its history never change. All of them accept `measurements: true`, and a frame is drawn from the document evaluated at the frame's time.

**The time shown.** Every render of the open document follows the time set by `anim.seek`: `render.queue_add`, `shot.render`, `config.render_all`, `measure.render`, `lightgroup.render` and the pictures of `export.web` evaluate the document there, with motion blur when its render settings turn it on. `export.spin` starts its turn from the pose shown and draws every view still. With no time shown they draw the stored values. `anim.render` sets the time of each frame itself, and a project given by path is rendered as stored.

### Following and changing the queue

`render.queue_list` (read-only) answers `{jobs, running, paused, revision, counts: {queued, running, done, failed, cancelled}}`, jobs in the order they run. A job reports its `state` (`queued`, `running`, `writing`, `done`, `failed`, `cancelled`), `cancelling`, `progress` (0 to 0.95 while rendering, 0.95 to 1 while writing), samples done of samples, size, source, camera, the device asked and the one that drew with a note, format, folder, name, passes, the denoiser route, the files written (only once done), an error, times, an estimate of the time left, and warnings. There are no push events: poll every 250 to 500 ms while something runs and skip redraws while `revision` stands still.

| Command | What |
| --- | --- |
| `render.queue_cancel {id}` | a queued job is cancelled at once; a running one stops between passes (a GPU pass in flight finishes first) |
| `render.queue_remove {id}` | removes a queued or finished job; a running one is cancelled, then removed |
| `render.queue_move {id, index}` | moves a queued job |
| `render.queue_clear` | removes every finished, failed and cancelled job |
| `render.queue_pause {paused}` | no new job starts while paused; a running one finishes |
| `render.output_formats` | read-only: formats with their options and defaults, tokens, the default name, passes and groups |
| `render.output_thumbnail {path, size?}` | read-only: a PNG thumbnail (16 to 1024 px, default 256) of a finished output file, as base64 |

Files are encoded in memory and written as `<name>.<ext>.part`, then renamed only when every file of the job is written, so a cancelled or failed job leaves nothing under a final name and its part files are removed.

### The service and the window

`GET /api/output/files?folder=` lists finished outputs in a folder, newest first; `GET /api/output/thumbnail?path=&size=` answers a PNG thumbnail made by the engine and cached in `<user cache>/formshot/output/thumbs/`; `POST /api/output/open {folder}` (window key) opens the folder in the system's file browser. The Final Render window (Render menu, top bar, or a click on the viewport's size chip) holds Output Settings (size, samples, camera, format and options, name template with a preview, folder, passes, denoising) and the Render Queue (progress, thumbnails, move, cancel, remove, pause, clear). Size, samples, passes and denoising are document settings; format, name, folder and camera are remembered per computer. Add to Queue adds a job; Render Now also moves it ahead of the waiting jobs.

**The render source hook.** The window has one place where renders are queued, and other parts of the window reach it through the command `render.source` instead of queueing on their own. Its argument `source` holds a `kind`, a `label`, the engine `command` to send (`shot.render`, `config.render_all` or `anim.render`) with its own `args`, and optionally how the source adapts the file name template and what it says when queued. By default the window opens on Output Settings with the source named in its footer ("Rendering 2 valid configurations as {project}_{config}_{pass}: 160 x 120, 4 samples, PNG, ..."). Add to Queue and Render Now then send the source's command with the window's options under the source's own arguments: format and its options, transparent background, replace files, camera, file name template, folder, and the document's width, height, samples, passes and denoising passed explicitly. The source is dropped after queueing or when the window closes. With `open: false` the command queues at once and answers the engine's reply (Render Animation uses this, keeping its own dialog). Because the window's options are sent, a shot that kept its own render settings is rendered at the window's size, samples and passes.

**Draw measurements.** Beside Transparent background and Replace files the window has a Draw measurements check. It is greyed and invisible, with its space kept, while the document has no visible measurement; ticked, it sends `measurements: true` with the window's own renders, shots, configurations and animations. The choice is remembered per computer.

**Sequences and movies in the queue.** The frame jobs of one animation (labelled `<label> frame NNNN` in one folder) show as a single sequence row with the latest frame as its picture, the count, progress over all frames, frames rendered, failed and cancelled, time spent and left, and buttons to open the frames, cancel the rest, remove all and open the folder. The movie job that follows is its own row: waiting, encoding with the encoder named and the percent, "MP4: name.mp4, encoded with libx264", or ffmpeg's error; its folder button shows the movie in its folder. One toast says when a whole sequence has finished ("Animation finished: <label>, 6 frames") or what failed, instead of one per frame; a sequence that was only cancelled raises none. A movie job reports its encoder in `backend`. The commands are in [`VIDEO.md`](VIDEO.md).

### From the command line

`formshot-engine render <scene> <out> --passes <list> --format <name> --depth 16 --float` renders through the queue (also for `.jpg`, `.tif` and `.psd` outputs) and prints the device, the denoiser route and every file written; without these options `render` takes the still path as before.

## Beyond pictures: models, spin viewers and web pages

Three exports leave FormShot as something other than a render file, and two of them run through this queue.

- **Model export.** `export.model {path, ...}` writes the document as GLB, OBJ, STL, PLY, usda, usdc or USDZ, with the materials, lights, cameras and variants each format can carry. It renders nothing and uses no queue. See [`EXPORT.md`](EXPORT.md).
- **The spin viewer.** `export.spin {folder, ...}` queues one ordinary render job per camera placed around the product (each through `queue_documents`, so the open document never changes), then writes the frames, a sprite sheet and a page that turns the product as the viewer drags. `export.spin_status` and `export.spin_cancel` follow and stop it. See [`SPIN-VIEWER.md`](SPIN-VIEWER.md).
- **The web configurator.** `export.web {folder, ...}` writes a static folder: FormShot's own small 3D viewer, a path-traced picture for every valid configuration (queued like `config.render_all`'s jobs), or both. See [`WEB-CONFIGURATOR.md`](WEB-CONFIGURATOR.md).

## What has run

Both tracers: every pass on a lit spheres scene and the sample at 320 by 240, light passes summing to the beauty, Cryptomatte ids and coverage bit-identical between CPU and GPU (lavapipe), beauty-only renders byte-identical to the previous engine. The queue: an EXR with all 23 passes (73 channels), PSD, PNG, TIFF and JPEG jobs, cancel while rendering and while writing, a project job, `camera: all`, a GPU job on lavapipe, while the viewport kept rendering. Not run: a hardware GPU, Windows and macOS (the open-folder route's branches there), Open Image Denoise through the queue.
