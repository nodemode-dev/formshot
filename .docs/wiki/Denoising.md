# Denoising

A denoiser removes the grain of a picture taken with few samples. FormShot has its own denoiser, always available, and can use Intel Open Image Denoise after a one-time download. The full description is `docs/DENOISE.md` in the repository.

## Choosing

In the Final Render window's **Denoising** section: turn denoising on, choose the **FormShot denoiser** or **Open Image Denoise**, the **Final quality** (Fast, Balanced or High) and the **Strength** (how much of the denoised picture is used; 1 is all of it). These settings are saved with the document and used by the render queue. The document also keeps a viewport quality (Fast by default); in this build the viewport, stills and exports still denoise at Balanced until the GPU denoiser work is merged.

## The FormShot denoiser

It uses what the renderer knows about each pixel (the surface's colour, its direction, its distance, and how noisy the pixel is) to smooth noise without blurring edges or textures. **Fast** suits the moving viewport, **Balanced** and **High** final pictures; High looks further on large images. Detail seen through glass or in mirrors can soften at very low sample counts. It gives the same result on every computer.

## Open Image Denoise

Intel's neural denoiser often cleans low-sample pictures better, especially shadows and glass. FormShot does not ship it: the Final Render window offers **Download Open Image Denoise** (the archive is about 67 MB for Linux and 51 to 57 MB for macOS and Windows) with its progress, and `./formshot oidn fetch` does the same from a terminal. Every file is checked against a fingerprint FormShot carries before it is installed in your cache folder; nothing else is downloaded, and nothing is installed if a check fails. Linux on ARM has no build.

If Open Image Denoise is chosen but missing or failing, FormShot uses its own denoiser and the render status says why. It runs on the processor by default; graphics card devices are tried when asked for (`denoise.oidn_device`) but have not been tested.

## For agents

`denoise.status` reports the choice and the last denoise; `denoise.oidn_status {probe: true}` checks the library; the choice itself is `render.set_settings {values: {denoise: true, denoising: {denoiser: "oidn", quality_final: "high"}}}`.
