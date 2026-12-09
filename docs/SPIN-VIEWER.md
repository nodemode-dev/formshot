# Spin viewer

A spin viewer is a folder that turns the product in any web browser: a grid of renders from cameras placed around the product, a sprite sheet holding every one of them, and a small page that shows the right frame as the viewer drags. FormShot makes it with `export.spin`. This page covers the command, how its frames run in the render queue, the folder it writes, the manifest and the page. Rationale is in [`native/HASHOUT_LOG.md`](../native/HASHOUT_LOG.md) (fsh-commands, the spin viewer export); the render queue is described in [`OUTPUT.md`](OUTPUT.md).

## `export.spin`

| Argument | Meaning |
| --- | --- |
| `folder` | absolute folder the viewer is written to (required); an existing folder that is not empty is refused unless `overwrite` is true |
| `columns` | views around the product per row, 1 to 360 (default 36, one every 10 degrees) |
| `rows` | rows of views at different heights, 1 to 36 (default 1); at most 1296 frames in all |
| `elevation` | `[lowest, highest]` camera elevation in degrees (each within -89 to 89) for rows above 1; the camera's own elevation plus and minus 20 (kept within -80 to 80) when absent; refused with one row |
| `start` | degrees added to the camera's direction for the first column (default 0) |
| `width`, `height`, `samples`, `seed`, `denoise`, `device` | as `render.queue_add`; the document's when absent |
| `format` | `jpg` (default) or `png`, for the frames and the sprite sheet |
| `quality` | jpg quality 1 to 100 (default 85) |
| `background` | `document` (default: as the document renders it), `transparent` (png only) or a colour `#rrggbb` (or `#rgb`): the product is rendered on a transparent background and laid over the colour, which the page also uses around the frames |
| `sprite_max` | longest side of the sprite sheet, 256 to 16384 (default 16384) |
| `title` | page title; the project's title when absent |
| `inertia` | the page keeps turning briefly after a quick drag is let go (default true) |
| `video` | also write `spin.mp4`, one turn as a movie (default true) |
| `gif` | also write `spin.gif`, the same turn as a looping GIF (default true) |
| `fps` | frames per second of both movies, above 0 to 60 (default 12: 36 views turn once in 3 seconds) |
| `gif_width` | widest the GIF is, 64 to 16384 (default 1280); frames are scaled down to it with a Lanczos filter, never up |
| `overwrite` | replace an existing folder |
| `label` | label of the frame jobs in the render queue (default `Spin`, then the frame's `<row>_<column>`) |

It answers the export's status (below) with `ok`, `change: "none"` and the queue. `export.spin_status {id?}` answers one export or, without `id`, `{exports: [...]}` for every export of the session; `export.spin_cancel {id}` stops one. The WebAssembly engine answers `export.spin` with code `unsupported`.

**The cameras.** The active camera gives the centre and the ring: the views turn about the camera's target, at the camera's distance from it, about world up (+Y). Column `c` is the camera's own direction turned by `start + 360 c / columns` degrees, counterclockwise seen from above as `c` grows, which is the direction the orbit rig turns. With one row every view keeps the camera's elevation, so column 0 is exactly the camera's view. With more rows, row `r` sits at `lowest + (highest - lowest) r / (rows - 1)` degrees, row 0 the lowest; the row nearest the camera's own elevation is the page's starting row. Every view looks at the target with world up as its up direction; the lens, projection, depth of field and every other camera setting are the camera's.

**How the frames run.** Each view is one ordinary render job, queued through the same path as `config.render_all` and `anim.render` (`queue_documents`): a copy of the document with the active camera moved to the view. The open document, its undo history and its dirty flag never change, and no undo step is added. The jobs render one after another while the viewport keeps working; each has its own progress, device, cancel and file in `render.queue_list`, and writes a png (8 bits, the beauty only) into the export's hidden staging folder `.<folder name>.spin-<id>.part` beside the folder asked for.

**Assembly.** A thread of the export waits until every frame file is there, then, in the staging folder, writes each frame under its final name through `fsh_io::write` (FormShot's own JPEG and PNG encoders), builds the sprite sheet, writes the manifest and the page, deletes the png frames, and renames the staging folder to the folder asked for. The folder therefore appears only when it is complete. With `overwrite` an existing folder is moved aside, the new one renamed into place, and the old one deleted.

**Status.** `state` is `rendering`, `assembling`, `done`, `failed`, `stopping` or `cancelled`; `progress` runs to 0.9 while frames render (the mean progress of the frame jobs) and to 1 while they are assembled; `rendered` and `assembled` count frames; `jobs` lists the frame job ids; `error` gives a failure's reason; when done, `files` lists what was written (relative to the folder), `sprite` the sheet's size and scale, `movies` the row, frame count and rate of the movies with, for `mp4` and `gif`, the file, bytes, encoder and codec or the reason it was skipped, and `index` the page's path. A frame job that fails fails the export with that frame's reason; a frame job cancelled or removed from the queue cancels it; either way the other frames are cancelled and the staging folder deleted. The export notices this when its status is read (the window polls it), and finishes on its own when every frame is written.

**Cancel.** `export.spin_cancel` cancels the queued frames, asks a running frame to stop between passes, waits for it (at most 10 seconds), and deletes the staging folder, so neither the folder asked for nor the staging folder is left. A done export cannot be cancelled; its folder stays.

## The folder

```text
<folder>/
  index.html       the page
  spin.js          the page's code
  spin.css         its style
  manifest.json    the description below
  manifest.js      the same object as window.FORMSHOT_SPIN
  sprite.jpg       every frame in one sheet (sprite.png with format png)
  spin.mp4         one turn as a movie (unless video is false)
  spin.gif         one turn as a looping GIF (unless gif is false)
  frames/
    0_00.jpg       row 0, column 0, at full size
    ...
```

Frame names are `<row>_<column>` with both numbers padded to the digits of the largest (`0_00` to `0_35` for 36 by 1, `2_11` for 12 by 3). The sheet holds the frames in the same grid: column `c` of row `r` at `(c * cell_width, r * cell_height)`, row 0 at the top. Each frame is scaled by the same factor so that no side of the sheet passes `sprite_max` and the sheet holds at most 16 777 216 pixels (4096 squared), which keeps it within what browsers decode comfortably; cells are whole pixels, so the manifest gives the cell size and the horizontal and vertical scale (`scale`, `scale_y`). Scaling averages the covered pixels (an area filter) with premultiplied alpha. Frames with a transparent background are png with alpha; a document background that renders transparent keeps its alpha in png and is laid over white in jpg.

**The movies.** After the frames, the sheet and the page are written, and before the folder is renamed into place, the export encodes `spin.mp4` and `spin.gif` from the frames of the page's starting row (the camera's own height), every view once in column order, so the movie is one turn and loops without a repeated frame: 36 views at 12 frames a second last 3 seconds. Both go through the same ffmpeg path as `video.encode` (the program found through `FORMSHOT_FFMPEG`, the Form family's build or the PATH): the MP4 is H.264 in yuv420p with the fast-start flag (a hardware encoder, then libx264, then MPEG-4 Part 2, whichever this ffmpeg has), at the frames' size with an odd row or column cropped; the GIF has a palette made from the frames and loops forever. A spin whose frames are transparent writes no movies, since neither format keeps the alpha well. A missing ffmpeg or a failed encode does not fail the export: the viewer and the frames are still written, and `movies` says why each movie is missing. A cancel during encoding stops the export like any other cancel.

## The manifest

`manifest.json` and `manifest.js` hold the same object:

| Field | Meaning |
| --- | --- |
| `kind`, `version`, `generator` | `formshot-spin`, 1, `FormShot <version>` |
| `title` | the page title |
| `columns`, `rows` | the grid |
| `start` | `{row, column}` the page shows first |
| `frame` | `{width, height, format}` of the full frames |
| `sprite` | `{file, width, height, cell_width, cell_height, scale, scale_y, fit, bytes}`; `fit` is the factor asked of the cells before rounding |
| `background` | `{mode, colour}`: `document`, `transparent` or `colour` with `#rrggbb` |
| `inertia` | whether the page keeps turning after a quick drag |
| `camera` | `{target, distance, up, turn}`: the centre and radius of the ring |
| `elevations` | `[{row, elevation}]` in degrees |
| `views` | one per frame: `{row, column, file, azimuth, elevation, position, target}`; `azimuth` is degrees from the first column (`start` included), `position` and `target` in metres |

The page reads `manifest.js` through a script element because browsers refuse `fetch` of local files; `manifest.json` is for other tools.

## The page

The page is FormShot's own code with no library: one canvas showing a cell of the sprite sheet, a bar with the title, the angle (and elevation with several rows), a hint and a full resolution button.

- **Drag** with a mouse, pen or finger (pointer events): sideways turns the product with the pointer, one column per `stage width / columns` pixels, wrapping around; with several rows, dragging down tilts the view up a row (a higher camera), dragging up tilts it down. A quick drag keeps turning and slows to a stop when `inertia` is on.
- **Keys** (the view takes focus when clicked or tabbed to): Left and Right turn one column, Up and Down change row, Home returns to the starting view, Z opens or closes the full frame, Escape closes it.
- **Full resolution** loads the full frame of the current view from `frames/` as an image element, only when asked, and shows it once it has decoded (the sheet stays on screen until then); while it is open, dragging pans a frame larger than the view, and turning with the keys loads the next frame.
- **Loading.** The first frame's full file is shown while the sheet loads; once the sheet is in, every turn is a draw from memory. The page's size is set from the manifest before the first paint, so nothing moves as it loads.

It opens from the file system (`file://`) in Chrome, Firefox and Safari, or from any static web server: it uses script elements and image elements only, which local pages are allowed, never `fetch`, modules or workers. The style is FormShot's dark one, with a colour background showing around the frames when one was asked for.

## Checked

The 0.12.0 work ran the engine through `formshot-engine dispatch` on the turntable template: a 36 by 1 export at 320 by 240 (8 samples, 36 jobs, 501 seconds on two loaded cores; every pair of neighbouring views 10.0000 degrees apart about the target at one distance, the sheet 11520 by 240, a frame identical to its sheet cell), a 12 by 3 export with `sprite_max` 2048 (columns 30 degrees apart, rows at -5.32, 14.68 and 34.68 degrees, row 1 column 0 equal to the camera, the sheet 2040 by 384 with cells of 170 by 128), a png export over `#202024` replacing an existing folder, and an export cancelled after three of 36 frames (33 jobs cancelled, no folder and no staging folder left). Each time `scene.summary`'s history, dirty flag and content revision and the hash of `file.snapshot` were the same before and after. The pages were opened from `file://` in headless Chrome (Playwright, no file access flags, the processor slowed 4 times): drag, tilt, keys, touch, inertia and the full frame did what is written above, with no console errors and no layout shift. Firefox and Safari were not run.
