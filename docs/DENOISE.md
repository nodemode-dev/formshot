# Denoising

FormShot has two denoisers: its own (`fsh-denoise`, always present, in the engine and in the window's WebAssembly engine) and Intel Open Image Denoise (`fsh-oidn`, optional, downloaded only when the person asks). This page describes both, the document's settings that choose between them, and where the Open Image Denoise libraries come from. Rationale is in [`native/HASHOUT_LOG.md`](../native/HASHOUT_LOG.md) under fsh-denoise, fsh-oidn and fsh-commands, and in [`backend/HASHOUT_LOG.md`](../backend/HASHOUT_LOG.md) for the download.

Both take scene-linear light and run inside develop, before exposure and the display transform. Their output never re-enters accumulation, so the film keeps refining underneath. Only the beauty is denoised, never a render pass.

## Settings in the document

`render.denoise` (true or false) keeps meaning "run a denoiser". `render.denoising` chooses which and how, and is left out of the saved file as a whole block while it holds its defaults:

| Field | Default | Values |
| --- | --- | --- |
| `denoiser` | `own` | `own`, `oidn` |
| `quality_viewport` | `fast` | `fast`, `balanced`, `high` |
| `quality_final` | `high` | `fast`, `balanced`, `high` |
| `strength` | 1 | 0 to 1, a blend with the noisy picture |

`render.set_settings {values: {denoising: {...}}}` changes them; a block returned to its defaults is left out of the file again. The environment variables `FORMSHOT_DENOISER` (own or oidn) and `FORMSHOT_DENOISE_QUALITY` override the document for development.

Where each setting applies today: the render queue's final pictures use `denoiser`, `quality_final` and `strength`; the Open Image Denoise route uses `quality_final` and `strength` for every development it handles. The own denoiser's other callers (`render.frame` with denoise, `render.still`, `file.export_image`, library thumbnails) still pass a bare strength of 1 through `develop` and run at Balanced in this tree; the denoise-gpu work, still being merged when this page was written, makes `develop` take the quality too, so the viewport follows `quality_viewport` and stills follow `quality_final`.

## The own denoiser

An edge-avoiding a-trous wavelet filter (Dammertz, Sewtz, Hanika and Lensch, HPG 2010) with the spatial part of variance-guided filtering (Schied et al., HPG 2017), applied to light divided by albedo, guided by the film's own first-hit albedo, normal, depth and variance:

1. **Guides.** Albedo (clamped to 0..1), normal (a pixel without a usable normal is background), depth. Background pixels are returned exactly as they came in. Below 4 samples per pixel the guides count as noisy and are smoothed first within each surface.
2. **Demodulation.** Light = colour divided by `max(albedo, 0.03)`, so texture edges stay out of the filter.
3. **Firefly clamp** (Balanced, High): a pixel brighter than twice its brightest surface neighbour is scaled down to that.
4. **Variance.** The film's per-pixel variance of the mean (or a local estimate without a film).
5. **Levels.** At steps 1, 2, 4, ... the filter averages neighbours weighted by how close their light is relative to the local noise, how similar their albedo is, the normal agreement (power 128) and, for Balanced and High, a per-axis depth plane test; the variance is propagated level by level.
6. **Final pass** (Balanced, High): where the difference between the input and the filtered result is clearly not noise (a local mean 2 to 4 standard errors from zero), part of it is restored, so fine detail returns.
7. **Remodulation and strength.** The result times the albedo, blended with the input by `strength`.

| | Fast | Balanced | High |
| --- | --- | --- | --- |
| kernel | 3 by 3 | 5 by 5 | 5 by 5 |
| levels | 3 | 4 | 5 from 720 pixels on the short side, else 4 |
| depth test | no | yes | yes |
| firefly clamp, final pass | no | yes | yes |

Coverage on a transparent background is filtered separately (exact 0 and 1 pixels are kept). The exponential in the weights is a fixed polynomial, not the platform's, so the result is bit for bit the same on one thread, two threads, serially and in WebAssembly; the step-by-step specification (which the GPU port must match within 1e-3) is in the fsh-denoise entries of the native HASHOUT log.

Measured at 320 by 240 against 512-sample references on four scenes: Fast beat the previous filter's error in all eight cases, Balanced in seven, and Balanced was clearly best on a dark interior. Known weakness: detail seen through glass and in mirrors is softened at low sample counts, because the guides describe the first surface only. Speed on a loaded two-core machine (CPU time): 960 by 540 Fast 334 ms, Balanced 1.07 s; 1920 by 1080 Balanced 4.0 s, about twice as fast as the previous filter.

**On the GPU (pending).** The denoise-gpu branch ports the filter to separate WGSL compute pipelines that read the GPU film where it lives (Fast bit-identical to the CPU filter on lavapipe, Balanced and High within 8.4e-5 relative), native only. Until it merges, the GPU renderer reads its film back and denoises on the CPU, and `fsh-render-gpu`'s refusal list still says there is no GPU denoiser. [`GPU-ENGINE.md`](GPU-ENGINE.md) has a section to fill at that merge.

## Open Image Denoise

Intel Open Image Denoise 2.5.1 (Apache-2.0) is a neural denoiser with CPU, CUDA, HIP and Metal devices. FormShot does not ship it: the person downloads it once, and the engine loads it at run time from a folder. Without it nothing changes; with `denoiser: oidn` and no library, the own denoiser runs and the reason is reported.

### Where the libraries come from

The service (`POST /api/denoise/oidn/fetch`, window key) and `./formshot oidn fetch` run the same installer (`backend/app/routers/denoise.py`). It carries a pinned record of the release: for each platform the archive's name, SHA-256 and size, and each file to unpack with its own SHA-256.

| Platform | Archive | SHA-256 |
| --- | --- | --- |
| x86_64 Linux | `oidn-2.5.1.x86_64.linux.tar.gz` | `743c3e2aff8c220d5d70fe6cb970fb3d36f2702d2693c61d1d148e404cf37cd6` |
| arm64 macOS | `oidn-2.5.1.arm64.macos.tar.gz` | `98e0aca8e7ab69e9f4f0191582a500fd8b0d9085d68662f18ab6469e934a6efd` |
| x86_64 macOS | `oidn-2.5.1.x86_64.macos.tar.gz` | `a4341639005a33ce0d944bd7c771ce34de1465be7eb3189b7c3b5b0064429832` |
| x64 Windows | `oidn-2.5.1.x64.windows.zip` | `f11f91bc072a5e3a564515724cb72ab8fcfbc445c84a84c197ff9b16cc01396f` |
| source | `oidn-2.5.1.src.tar.gz` | `e71fd043a70f1cc80e301d1b90df6c1f536098c4dd94baa612742f6db3369c36` |

There is no upstream build for arm64 Linux; that platform is refused with a sentence and nothing is downloaded. Sources are tried in order: the family's binaries repository (`github.com/nodemode-dev/formai-binaries`, release tag `oidn-2.5.1`, which answers 404 until the owner publishes the upstream archives there unchanged), then RenderKit's own release on GitHub; `FORMSHOT_OIDN_RELEASE_URL` replaces both with one mirror (a `file://` folder works). Bytes that do not match the pinned hash and size are refused. Only the recorded files are unpacked: the main library, its core, the CPU device, the CUDA and HIP device modules (Linux, Windows) or the Metal module (arm64 macOS), oneTBB, and the three licence files (`LICENSE.txt`, `third-party-programs.txt`, `third-party-programs-oneTBB.txt`); the SYCL device and the programs, headers and CMake files are not. The finished folder must hold exactly the recorded files before it replaces an older install at `<user cache>/formshot/oidn/oidn-2.5.1/` (`FORMSHOT_CACHE`, else the platform's cache folder). Progress goes out as `denoise.oidn` events (record, download, unpack, verify, done). Needs: glibc 2.27 and libstdc++ from GCC 7 on Linux, macOS 11, the Visual C++ 2015-2022 runtime on Windows.

### How the engine finds and uses it

`fsh-oidn` looks, without loading anything, at `FORMSHOT_OIDN` (a library or a folder), then beside the program, then the newest version folder in the cache. The library loads at the first denoise or status probe and stays loaded; a download made while the engine runs is found at the next call. The CPU device is used by default; with `denoise.oidn_device {device: gpu}` (or `FORMSHOT_OIDN_DEVICE=gpu`) each GPU device is tried on a small picture and the first that works is used, else the CPU with a note. The filter is OIDN's RT filter in HDR mode with the film's albedo and normal (the normal only with an albedo), its recommended guide prefilter below 4 samples per pixel, quality Fast, Balanced or High mapped to OIDN's own, strength blended on the host, and coverage filtered separately on a transparent background. Any failure (no library, device, memory) falls back to the own denoiser and says why.

### Commands

| Command | What |
| --- | --- |
| `denoise.status` | read-only: denoise on or off, the denoiser, quality, strength, Open Image Denoise's status and the last route taken |
| `denoise.oidn_status {probe?}` | read-only: whether the library is found, where, its version, devices and filters; `probe` loads it and makes the device |
| `denoise.oidn_device {device: cpu or gpu}` | the device preference for the session |
| `denoise.oidn_release` | frees the device and filters (the library stays loaded) |

`render.status` carries `denoiser`: the last route `{asked, used, quality, width, height, seconds, prefiltered, device, note}`. `GET /api/denoise/oidn?probe=` combines the engine's status with what is published and installed. The window's Final Render window shows the download with its stages. The window's WebAssembly engine never uses Open Image Denoise.

## What has run

The own denoiser: the quality and speed measurements above, determinism across thread counts, and byte identity of non-denoised renders. Open Image Denoise: the Linux library downloaded through the service and the script and refused for a corrupt archive, an unknown platform, an unsafe path and a wrong file hash; denoising through the release command line at 640 by 480 (4.6 s at High, 1.9 s at Fast on the CPU device, first filter build included); the fallback with an empty cache gave the own denoiser's picture byte for byte. Not run: macOS, Windows, any GPU device of Open Image Denoise, Open Image Denoise through the render queue.
