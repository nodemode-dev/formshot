# Rendering and Output

Final pictures, render passes and the render queue. The full description is `docs/OUTPUT.md` in the repository; how the path tracers themselves work is on [Rendering](Rendering).

## The Final Render window

Open it from the Render menu, the top bar, or a click on the viewport's size chip. **Output Settings** holds:

- **Size and samples**, with presets (1920 by 1080 through 1080 by 1920), an aspect lock and a swap; the camera (the active one, every camera, or one by name).
- **Format**: PNG (8 or 16 bit), JPEG (quality), TIFF (8 or 16 bit, or 32-bit float), OpenEXR (half or full float; uncompressed, ZIPS, ZIP or PIZ) or PSD (8 or 16 bit). EXR and PSD put the picture and every pass in one file; the others write one file per pass.
- **File name** from a template with tokens: `{project}`, `{camera}`, `{pass}`, `{date}`, `{time}` (UTC), `{frame}`, `{job}`, `{width}`, `{height}`, `{samples}`. A preview shows the result; files that exist get `_2`, `_3` unless **Replace existing files** is on.
- **Folder**, by default `renders` beside the project (save the project first), and **Transparent background**.
- **Passes** and **Denoising** (see below and [Denoising](Denoising)).

Size, samples, passes and denoising are saved with the document; format, name and folder are remembered on this computer.

**Add to Queue** adds a job; **Render Now** adds it ahead of the waiting jobs. The **Render Queue** tab shows each job's progress, time left and a thumbnail when done, and lets you move, cancel or remove jobs, pause the queue, open the output folder and clear finished jobs. The viewport keeps refining while the queue renders (both share the processor), and editing the document does not change jobs already queued. A cancelled or failed job leaves no half-written file.

## Render passes

Passes split the picture for compositing. Choose whole groups or single passes:

- **Light**: diffuse and specular (direct and indirect), transmission, emission, environment, and the shadow catcher's shadow and reflection. Together they add up exactly to the picture.
- **Data**: depth, normal, position, albedo, roughness, uv, alpha, sample count, shadow and ambient occlusion (with its distance).
- **IDs**: object and material ids.
- **Cryptomatte**: mattes by object name and by material name, readable by compositing programs that support Cryptomatte.

In EXR and float TIFF files passes are raw values; in other formats they are previews (normals and ids as colours). Only the picture is denoised, never a pass.

## From the command line and agents

```bash
./formshot render scene.fshot out.exr --passes all --denoise         # one layered EXR
./formshot render scene.fshot out.png --passes normal,depth --depth 16
```

Agents use `render.queue_add {folder, format, passes, ...}`, follow `render.queue_list`, and cancel, move or pause with the other `render.queue_*` commands.

## Models, spin viewers and web pages

Not every export is a picture. `export.model` writes the document as a GLB, OBJ, STL, PLY, USD or USDZ model; `export.spin` renders views around the product through this same queue and writes a folder that turns it in a browser; `export.web` writes the configurator as a static web page with a 3D viewer, a picture for every configuration, or both. They are described on [Exchange](Exchange), and in `docs/EXPORT.md`, `docs/SPIN-VIEWER.md` and `docs/WEB-CONFIGURATOR.md` in the repository.

## Known limits

- The queue lives for the engine session; it is not saved with the project.
- Date and time tokens are in UTC.
- Very large films with every pass may not fit a graphics card; such a job renders on the processor with a note.
- Open Image Denoise through the queue and GPU jobs on a real graphics card have not been run.
