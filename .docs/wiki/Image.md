# Image

How the rendered light becomes the picture: exposure, colour grading, lens effects and the display transform. The full description is `docs/IMAGE.md` in the repository.

Every setting on the **Image** page is a display change: the picture updates without losing a single sample, in the viewport and in final renders alike. Each section folds away, and its reset button returns it to the defaults; a drag on a value is one undo step.

## Grading

- **Exposure** in stops.
- **White balance**: the temperature of the light that should look neutral (6000 K changes nothing; 3200 K makes a daylight scene blue, as a tungsten setting on a camera would) and a green to magenta tint.
- **Highlight tones, shadow tones, whites and blacks**: lift or lower each band of brightness by up to about one and a quarter stops, leaving mid grey alone.
- **Saturation** and **contrast** (about mid grey).

## Effects

- **Bloom**: a glow around the brightest light (threshold, softness, size); the glow is light moved from the source, so the picture does not get brighter.
- **Sharpening** with a radius in pixels.
- **Chromatic aberration**: red and blue fringes toward the edges, as a real lens shows.
- **Vignette**: darker corners, following the frame or round.

## Display transform

| Choice | Look |
| --- | --- |
| PBR Neutral (default) | keeps product colours true, rolling highlights off gently |
| AgX | a filmic curve that keeps saturated highlights from turning harsh |
| ACES | the Academy's ACES 1.3 film look for an sRGB display |
| sRGB | a plain clamp: no curve |
| Raw | the linear values, no encoding |
| OpenColorIO config | a display and view from any OpenColorIO configuration on disk |

For OpenColorIO, choose a `config.ocio` file (on the desktop) or type its path (in the browser), then the display, view and looks it offers. FormShot reads the configuration itself; ACES 2.0 views are not supported yet and show PBR Neutral, and so does a configuration without an ACEScg colour space (the page warns). In the window's own WebGPU viewport an OpenColorIO choice shows PBR Neutral for now; streamed frames and final renders show it.

## For agents

`image.set` changes any of these at once (`{exposure: 1, temperature: 4500, tone_map: "agx"}`), `image.display_transforms` reads the whole style, and `image.ocio_info {path}` lists a configuration's displays and views.
