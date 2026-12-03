# Lighting

Lights, the environment around the product and studio presets. The full description, with every formula, is `docs/LIGHTING.md` in the repository.

## Lights

The **Lighting** page in the inspector lists the document's lights; the eye turns one on or off, **Add light** places a rectangle, disc, point, spot or sun around the product, aimed at it. The selected light shows its size, power and unit (lumen, candela, nit or lux), colour by temperature or RGB, and which rays see it (camera, diffuse, specular, shadows, two-sided). A drag on a value is one undo step.

- **Spread angle** (area lights): 180 degrees is a plain soft box; smaller angles narrow the beam like a grid on a soft box, keeping the light's total power. Very narrow spreads are noisy at low sample counts.
- **Edge softness** (area lights): fades the light toward its edges, from 0 (a hard edge) to 1.
- **IES profile** (point and spot lights): load a manufacturer's `.ies` file to give the light a measured beam. The page shows the file's name and its lumens; **Multiplier**, **Rotation** about the beam, and **Intensity** (keep the light's own power, or use the file's candela) adjust it. The file is stored inside the project.
- **Light and shadow links**: **Lights only** and **Never lights** choose which parts the light reaches; **Shadows only from** and **No shadows from** choose which parts block it. Add the selected parts, or pick parts and groups from a list; a group means everything inside it.

## The environment

The **Environment** page holds the background (environment, colour, studio backdrop or transparent) and:

- **Sky**: the simple sky, or the **physical sky** (the published Hosek-Wilkie clear-sky model with a realistic sun, from noon through sunset and twilight). The physical sky is as bright as real daylight, so it needs a low exposure (around -8 EV at a high sun); the page reminds you.
- **Studio presets**: below.
- **Pins**: lights painted into the environment, as a disc or rectangle with a direction, size, softness, brightness and colour; **Aim** moves a pin so its reflection appears where you click on the product. Pins can be hidden from the camera while still lighting and reflecting.
- **Finite dome**: places a photographed environment at a distance (radius, camera height, flat ground) instead of at infinity, so the product sits on its ground.
- **Backplate**: a picture behind the product for the camera only (fill, fit or stretch); it lights nothing.
- **Background image**: a panorama shown instead of the environment behind the product, optionally also in mirror reflections; it lights nothing.

Pins, the finite dome, the backplate and the background image are saved, undoable and available to agents, but in this build neither path tracer draws them yet; they arrive with the next lighting merge.

## Studio presets

A studio preset sets up a whole studio for the product: lights, environment, ground, cameras, the image style and render settings, scaled to the product's size. Seven ship with FormShot: **Bright catalogue**, **Dark hero**, **Flat lay**, **Single spot**, **Strip reflections**, **Turntable even** and **Warm afternoon**.

**Apply** puts the preset's lights in a group named after it (replacing the previous studio group), and can use the selected parts only, centre the product, stand it on the ground, turn the set so another side faces the camera, and keep your cameras or lights. It is one undo step. **Save as preset** captures your own lights, environment and cameras as a preset file; your presets are listed as "(yours)" and live in your FormShot library folder. **Apply a preset file...** opens one from anywhere.

## For agents

`studio.list`, `studio.apply`, `studio.capture`, `light.load_ies`, `light.set_links`, `environment.add_pin` and the other lighting commands are open through MCP like every engine command; the `formshot-rendering` skill shows how to light a product with them.
