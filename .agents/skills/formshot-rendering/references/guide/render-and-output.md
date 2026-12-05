# Render and output

Look at the picture while working, then render finished stills and files.

- **A look while working.** With MCP, use the look tool (`formshot_look` in the standard profile): it renders the current view small and returns the picture. Otherwise `render.still {path, width, height, samples}` renders to a PNG and waits; open the file. 256 to 512 pixels and 16 to 64 samples are enough to judge materials, light and framing. The folder must exist.
- **Render settings** are document data: `render.set_settings {values}` with `width`, `height`, `samples`, `max_bounces`, `denoise`, `passes`.
- **The look of the picture:** `image.set` with top-level fields `exposure` (stops), `temperature`, `tint`, `contrast`, `saturation`, `highlights`, `shadows`, `bloom`, `vignette`, `tone_map` (`neutral`, `agx`, `aces`, `srgb`, `raw`). It keeps the samples already rendered.
- **Final files:** `render.queue_add {folder, format, name, ...}` queues a render that writes files (`png`, `jpeg`, `tiff`, one layered `exr` or `psd`); `camera: "all"` renders every camera. Poll `render.queue_list` about every half second until the job's `state` is `done`, then report its `files`; `error` says why one failed. `render.queue_cancel {id}` stops one.
- **Devices:** `render.devices` lists `cpu` and each `gpu:<n>`. When the GPU cannot render a scene the CPU does, and the job or `render.status` carries a `note`: tell the person.
- The window's progressive render: `render.start`, `render.status` (samples done of the target), `render.stop`.

```json
{"name": "view.frame", "args": {"nodes": [7], "width": 320, "height": 400}}
{"name": "render.still", "args": {"path": "/tmp/formshot-look.png", "width": 320, "height": 400, "samples": 32}}
{"name": "render.set_settings", "args": {"values": {"width": 1600, "height": 2000, "samples": 256, "denoise": true}}}
{"name": "image.set", "args": {"exposure": 0.3, "tone_map": "agx"}}
{"name": "render.output_formats", "args": {}}
{"name": "render.queue_add", "args": {"folder": "/tmp/formshot-out", "format": "png", "name": "{project}_{camera}", "width": 400, "height": 500, "samples": 32}}
{"name": "render.queue_list", "args": {}}
{"name": "render.devices", "args": {}}
```

Check: open the written file and look at it before telling the person it is done; mention any `note` or `warnings`.
