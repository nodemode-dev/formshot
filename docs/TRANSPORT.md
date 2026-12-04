# Light transport

This page describes the ways FormShot can follow light beyond plain RGB path tracing: spectral rendering, photon caustics and cutaways, where motion blur runs, and which renderer, CPU or GPU, draws each feature and what happens when the GPU cannot. Media (absorption, volumes, nesting and subsurface), rounded edges and fibres are material settings and are described in [`MATERIALS.md`](MATERIALS.md); motion blur's settings are in [`ANIMATION.md`](ANIMATION.md). The GPU layout is in [`GPU-ENGINE.md`](GPU-ENGINE.md). The CPU tracer is the specification: the GPU either matches it or declines the scene, and a declined scene renders on the CPU with a note saying why.

## Spectral rendering

Turn spectral rendering on with `render.set_settings` and the values `{"transport": {"spectral": {"enabled": true}}}`, with the Spectral switch in the Light transport section of Final Render, or with `--spectral` on the command line. FormShot then traces three wavelengths per camera path (a hero wavelength between 360 and 830 nm and two more spread evenly from it) instead of the working colour space's red, green and blue, and converts what each path sees back to ACEScg through the CIE 1931 colour-matching functions.

Pictures of ordinary scenes look the same as in RGB mode: a grey or a coloured diffuse surface, a white furnace and the physical sky agree within a fraction of a percent. The difference shows where light depends on wavelength. Dispersive glass and gems (a dispersion scale and Abbe number on the material) bend every wavelength by its own index of refraction, so their fire is a continuous spectrum rather than three separated colour images. Kelvin lights emit a true blackbody spectrum, between 1667 and 25000 K.

Colours stay what you set: every colour (base, specular, transmission, coat and fuzz colours, textures and material graphs, emission, lights, the environment, the background and the backplate) is turned into a smooth spectrum that has that colour under the ACES white. Very saturated ACEScg colours beyond what a real surface can reflect come out at the nearest colour a surface can reach; every colour inside the sRGB gamut is reproduced. Media work in spectral mode too: the transmission colour becomes an absorption at each wavelength, so white light through the transmission depth still arrives as the transmission colour. Thin-film iridescence is still computed per colour channel in spectral mode, so soap bubbles and anodised metals are approximate.

Spectral mode is somewhat noisier in colour than RGB mode at the same sample count, and the GPU keeps about 1.2 MB of tables for it while it is on. Both renderers draw it. Documents that never turn it on save exactly as before.

## Caustics

Caustics are the bright patterns light makes after glass, water or polished metal focuses it onto a matt surface: the spot of light under a glass of water, the curved line inside a metal cup in sunlight, the rainbow a prism throws. Ordinary path tracing finds these only by chance, and FormShot softens them so they do not turn into speckles, so caustics from small lights look blurred, faint or missing.

Turn photon caustics on with `render.set_settings` and the values `{"transport": {"caustics": {"mode": "photons"}}}`. Before every sample pass the CPU engine then sends photons from the lights toward the glass and polished parts, follows them through glass, liquids and mirror-like metal, and records where they land on matt surfaces; each sample then adds the light of the photons near the point it sees. The caustic sharpens as the render goes on: every pass gathers over a slightly smaller disc. Parts count as glass or polished metal when they have no matt or fuzzy layer and a specular and coat roughness of 0.1 or less.

| Setting | Range | Default | Meaning |
| --- | --- | --- | --- |
| `mode` | `off`, `photons` | `off` | `photons` turns the photon pass on. |
| `photons` | 1,000 to 2,000,000 | 200,000 | Photons per pass. More give a smoother caustic per pass and take longer. At small image sizes the photons dominate the render time; about a tenth of the pixel count is a good start. |
| `radius` | metres, 0 to 100 | 0 | The first pass's gather radius; 0 picks one from the size of the glass and metal parts and the photon count. A larger radius is smoother and blurrier at the start. |
| `shrink` | 0.1 to 1 | 0.7 | How fast the radius shrinks; 1 keeps it fixed. |

Caustics work in spectral mode, where dispersive glass splits light into a continuous spectrum on the floor (in RGB mode it splits into three coloured images). The same caustic is seen directly, in reflections and through other glass. Light focused inside fog or a murky liquid, caustics on the shadow catcher, and caustics on fibres are still rendered by path tracing alone. While the camera moves in the viewport the picture is path traced; photons resume once it settles. Documents that never turn caustics on save exactly as before.

The window has no caustics control yet; use the command. The GPU engine does not trace photons: it declines a scene with photon caustics (refusal code `caustics`) and the render runs on the CPU, saying why.

## Cutaways

A cutaway is a node that cuts parts open so you can show what is inside. Its shape is a plane (it removes everything in front of the plane, along the node's local +Z), a box, a sphere or a cylinder (along local Y); move, turn and scale the node to place it. Turn on Invert to remove the outside of the shape instead (a plane then removes the side behind it), which keeps only what lies inside the box, sphere or cylinder.

A cutaway cuts the parts listed as its targets, with everything under them; with no targets it cuts every part. Turn it off to see the whole product again without losing its placement. Removing a part drops it from the targets, and a cutaway left with no targets is switched off.

Where the cut passes through a closed part, FormShot draws the cut face, the cap, so the part looks solid: in the part's own material (Part material, the default), in one flat colour (Colour), or not at all (None, which shows the inside of the part). Parts nested in other parts show their own section. Open surfaces, such as a single sheet or a model with holes, and parts with a thin-walled material get no cap.

Light passes through the opening as the camera sees it: shadows, reflections and the ground shadow follow the cut part. Render passes count a cap as the part it belongs to (object and material ids, Cryptomatte, alpha).

| Command | Arguments | What it does |
| --- | --- | --- |
| `scene.add_cutaway` | `cutaway` (shape, cap, enabled, targets, invert) and a placement | Adds a cutaway node. |
| `scene.set_cutaway` | the node and only the fields to change | Changes shape, cap, enabled, targets or invert. |
| `cutaway.set_enabled` | `ids`, `enabled` | Turns several cutaways on or off. |
| `cutaway.set_targets` | the cutaways and `set`, `add`, `remove` or `clear` | Changes what they cut; an empty list cuts every part. |
| `scene.remove` | the node | Removes a cutaway. |

**In the window.** The Scene page has a Cutaways section. Add (four buttons: plane, box, sphere and cylinder cut) places the cutaway at the centre of the selected parts, or of the scene, sizes it from their bounds, targets the selected parts (or every part), names it "Cutaway n" and selects it so the gizmo moves it. The editor beside the list has the shape with its sizes (width, height and depth; radius; cylinder height; a plane shows a line about its blue axis), Cut face (No cap, Part material or Flat colour with a colour input), the switch Cut is on and Invert.

Both renderers draw cutaways with the same picture. The GPU engine tracks at most 32 cutaways in a scene and declines a flat-colour cap on a part whose material has a thin film (refusal code `cutaways`); a rounded-edge material next to a cap is declined as `rounded_edges`. Those scenes render on the CPU with a note.
