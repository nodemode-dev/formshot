# The image: develop, grade, effects and display transforms

A path tracer accumulates scene-linear light. This page describes how FormShot turns that light into a picture: the develop step, the grade and spatial effects of the document's image style, the built-in display transforms and OpenColorIO. Rationale is in [`native/HASHOUT_LOG.md`](../native/HASHOUT_LOG.md) (fsh-scene, fsh-render-cpu, fsh-ocio and fsh-wasm); stored forms are in [`FILE-FORMAT.md`](FILE-FORMAT.md); the denoiser that runs before develop is in [`DENOISE.md`](DENOISE.md).

## One develop step for every picture

`fsh_render_cpu::develop` is the one implementation. The CPU renderer and the GPU renderer (after its readback, through `develop_means`) call it for the streamed viewport, `render.still`, `file.export_image` and the render queue, so every picture made by the engine is graded the same way. The window's own WebGPU viewport runs a port of the same steps in WGSL (see [In the window](#in-the-window)).

Input: each pixel's mean radiance (ACEScg) and coverage. Order:

1. Unpremultiply when the background is transparent, replace non-finite colours by black, multiply by `2^exposure`.
2. Grade: white balance, tones, saturation, contrast. Skipped entirely when every grade field is at its default.
3. Spatial effects: chromatic aberration, vignette, bloom, sharpening. Skipped entirely when all are off.
4. The `linear` output: ACEScg to linear Rec.709 (D65), negatives to 0, with alpha. EXR and HDR files and float outputs see this graded scene-linear picture.
5. The display transform, then 8-bit codes.

With the default style the arithmetic is exactly that of earlier versions: a default style develops byte-identically (checked by SHA-256 on six styles).

Change level: `image.set` and `image.set_style` report `display`, so the engine re-develops the film it already has and keeps every sample. The streamed viewport fetches a new frame when `render.status`'s `revision` moves, so a display change shows even on a settled render.

## The image style

`ImageStyle` holds `exposure` (stops, -20 to 20), `tone_map` (the display transform) and seventeen grade and effect fields, each left out of the saved JSON at its default.

| Field | Default | Range | What it does |
| --- | --- | --- | --- |
| `temperature` | 6000 | 1667 to 25000 K | white balance: the colour temperature of the light that should turn neutral |
| `tint` | 0 | -100 to 100 | positive takes a greener white as neutral (the picture turns magenta) |
| `highlights` | 0 | -1 to 1 | up to 1.25 stops on tones 2.5 to 3 stops over mid grey, fading out to mid grey and to 7 over |
| `shadows` | 0 | -1 to 1 | up to 1.25 stops on tones 2.5 to 4 stops under mid grey |
| `whites` | 0 | -1 to 1 | from 3 stops over mid grey, full from 7 over |
| `blacks` | 0 | -1 to 1 | under 4 stops below mid grey, full from 8 under |
| `saturation` | 1 | 0 to 4 | about ACEScg luminance |
| `contrast` | 1 | 0.25 to 4 | a power about mid grey 0.18 |
| `bloom` | 0 | 0 to 1 | share of the light above the threshold spread by the glow |
| `bloom_threshold` | 3 | -4 to 16 stops over mid grey | |
| `bloom_knee` | 0.5 | 0 to 1 | soft knee as a fraction of the threshold |
| `bloom_size` | 0.03 | 0.001 to 0.25 | Gaussian deviation as a fraction of the short side |
| `sharpen` | 0 | 0 to 4 | unsharp mask on log luminance |
| `sharpen_radius` | 1 | 0.3 to 10 output pixels | |
| `chromatic_aberration` | 0 | -0.05 to 0.05 | red scales outward and blue inward by this fraction |
| `vignette` | 0 | 0 to 0.95 | light lost in the corners |
| `vignette_roundness` | 1 | 0 (follows the frame) to 1 (circular) | |

### Grade

- **White balance.** Bradford adaptation (as the ACES CTL's default) from a chosen white `W(T, tint)` to the ACES white (D60). The white is the Planckian locus translated in CIE 1960 uv to pass through the ACES white at 6000 K, so 6000 K and tint 0 is exactly the identity and the curve is continuous; tint moves along the locus's normal by `tint * 3e-4`. Photographer convention: 3200 K names tungsten light as neutral, so a daylight scene turns blue.
- **Tones.** With `ev = log2(Y / 0.18)` (Y the ACEScg luminance, weights 0.2722, 0.6741, 0.0537), four smoothstep masks over stops sum to 1 with the midtones, so mid grey is untouched; the gain is `1.25 * (blacks m_b + shadows m_s + highlights m_h + whites m_w)` stops applied to the colour (chromaticity kept). Monotone by construction for any combination.
- **Saturation** `Y + s (c - Y)`; **contrast** `0.18 (c / 0.18)^gamma` per channel.

### Effects

- **Chromatic aberration** (lateral): red is sampled at `centre + d / (1 + k)` and blue at `centre + d / (1 - k)`, bilinearly, green untouched.
- **Vignette**: the cos^4 law over an elliptical radius whose roundness blends the frame's aspect and a circle, scaled so the corners keep `1 - vignette`.
- **Bloom**: a soft-knee threshold on luminance picks the bright light, a Gaussian (direct below a deviation of 4 pixels, through a box pyramid above) spreads it, and the glow is light moved from its source, not added: the picture's total light is unchanged (measured ratio 1.000000).
- **Sharpening**: an unsharp mask on log luminance, the gain clamped to 1/4 to 4, so a bright edge cannot ring to negative light.

Effects are measured in output pixels in the engine; the window's viewport measures them in film pixels, so the sharpening radius and the moving half-resolution film see fewer pixels there. Glare streaks are not built.

## Display transforms

| `tone_map` | Transform |
| --- | --- |
| `neutral` (default) | Khronos PBR Neutral (unchanged from earlier versions) |
| `agx` | AgX: Rec.2020 inset, log2 encoding of -10 to +6.5 stops about mid grey, the tunable sigmoid (pivot at mid grey, slope 2.4, toe and shoulder powers 1.5), 40 percent hue restoration, outset, sRGB encoding. Constants of T. Sobotka's AgX as built for Blender by E. Chow, as published in Filament's ToneMapper.cpp. The low-side luminance compensation is left out |
| `aces` | ACES 1.3: the reference rendering transform and the sRGB 100 nit dim-surround output transform, ported operation for operation from the Academy's CTL; the two tone curves are tabulated as one curve at 1/128 stop (within 2.1e-6 of the literal port) |
| `srgb` | clamp and the sRGB encoding |
| `raw` | clamp, no encoding |
| `{"ocio": {"config", "display", "view", "looks"}}` | an OpenColorIO display and view, below |

AgX's old minimal polynomial is gone, and the old fitted ACES curve remains only as the exported `aces_fitted`. One deliberate difference from the CTL: the dim-surround step is computed as `lin * Y^(0.9811 - 1)`, which equals the CTL's xyY round trip for Y above 0 but does not jump near black.

Every built-in transform's 8-bit code comes from an exact quantizer: for each code the smallest f32 that reaches it is found by bisection on the bit pattern, and a pixel's code by an 8-step search. Checked on all 1,065,353,217 f32 values between 0 and 1 for the sRGB curve and the ACES encoding, with no mismatch.

## OpenColorIO

`fsh-ocio` is FormShot's own evaluator of OpenColorIO version 2 configs (no OpenColorIO library is linked). The engine installs it at start (`install_ocio`), so a document can name any config file on disk:

```json
"tone_map": {"ocio": {"config": "/path/to/config.ocio", "display": "sRGB - Display", "view": "ACES 1.0 - SDR Video", "looks": []}}
```

An empty display or view means the config's defaults. The graded, effected ACEScg picture goes from the config's ACEScg colour space (found by name or alias, or by the `scene_linear` role, or by checking that a scene-referred space converts to the `aces_interchange` role as AP1) through the view's looks and the given ones, the view transform and the display's colour space; the output is taken as display-encoded and clamped. A config without an ACEScg space, a missing LUT file or a transform fsh-ocio does not support makes develop show PBR Neutral instead, silently: `image.ocio_info` lists what a config holds but not which views will be refused.

Supported: matrices, exponents with and without a linear segment, log, log affine and log camera, CDL, range, exposure and contrast (linear and log), allocation, groups, colour space, display and view, and look transforms with their inverses, named transforms, LUT files (`.cube`, `.spi1d`, `.spi3d`, `.spimtx`, `.3dl`, `.cc`, `.ccc`, `.cdl`; 3D LUTs nearest, trilinear or tetrahedral, and inverted), and the ACES 1.x, camera log, display and curve built-in transforms. Refused when a view needs them: every ACES 2.0 output transform (so the default views of the ACES v3 and v4 configs show PBR Neutral, while their un-tone-mapped and colorimetric views work), the grading transforms, LUTs written inline in YAML, other LUT formats, YAML anchors. Against PyOpenColorIO 2.6.0 on nine configs: listings equal, every ACES 1.x display and view within 2.2e-4 relative (most within 5e-5).

Commands:

| Command | What |
| --- | --- |
| `image.set {fields}` | change any style field, given at the top level or under `values`; unknown fields refused; merges while dragging; keeps every sample |
| `image.set_style {values}` | the earlier form, now accepting every field |
| `image.display_transforms` | read-only: the built-in transforms with labels and descriptions, the default, whether OpenColorIO is available, the current choice and the whole style |
| `image.ocio_info {path?}` | read-only: a config's displays with their views and default view, the default display, looks, colour spaces and its ACEScg space; without `path` the current style's config |

`render.still`'s `tone_map` option and the command line's `--tonemap` take only the five built-in names; an OpenColorIO choice comes from the document.

## In the window

The Image page edits every field with one undo step per drag, chooses the display transform, and for OpenColorIO takes a config path (Choose... on the desktop; in a browser the path is typed, since the service has no upload for configs and their LUT folders), then the display, view and looks the config offers.

The window's WebGPU viewport develops on the GPU in exactly the engine's order (fsh-wasm `present.rs`, `develop.wgsl`, `effects.wgsl`): the matrices come from the same double-precision code, the 8-bit codes from the same quantizer thresholds, and the effects from the same algorithms and tap orders. On lavapipe it matched the CPU develop of the same film within one code level on every built-in transform, grade and effect (99.98 percent or more of codes exact). OpenColorIO in the window is a 65 by 65 by 65 table baked from the CPU's processor over a log shaper (mean 0.11 and worst 2 code levels on the ACES 1.0 SDR Video view); the session takes the config as text (`ocio_config`, `ocio_file`), but the window does not yet hand the config over, so an OpenColorIO choice shows PBR Neutral in the WebGPU viewport for now. The streamed viewport shows it right.

## Performance

Timings at 1920 by 1080 on a shared two-core machine under load (CPU time): defaults 62 ms, sRGB 44 ms, AgX about 330 ms, ACES about 545 ms, every effect with PBR Neutral about 260 ms, with ACES about 680 ms. The work is split over rows, so an idle two-core machine takes about half that in wall time. A 3D LUT would make AgX and ACES cheap at the cost of exactness; it was not done.
