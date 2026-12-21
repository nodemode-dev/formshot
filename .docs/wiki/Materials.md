# Materials

Every FormShot material is the same layered surface model (base, specular, transmission, coat, fuzz, emission and the rest, after OpenPBR Surface) with a type that gives it sensible starting values and decides which settings its page shows. The full description is `docs/MATERIALS.md` in the repository.

## Types

Generic, Plastic, Clear plastic, Metal, Brushed metal, Paint, Metallic paint, Glass, Thin glass, Liquid, Gem, Rubber, Fabric, Ceramic, Diffuse, Emissive, Wood and Stone. Metal offers ten measured metal colours. Wood, Stone and Metallic paint start with a procedural graph (rings, veins, flakes). Changing the type keeps the current values or resets them to the new type, as you choose.

## The Material page

In the inspector: the list of the document's materials with a swatch each (new, assign to selection, duplicate, rename, delete), the parameters of the selected material's type (All parameters shows every field), Textures, Graph and Save to library. A drag on a value is one undo step.

## Texture slots

A texture can drive a material's base colour, roughness, metalness, specular weight, coat, coat roughness, emission, opacity, normal, bump or displacement. Each slot sets how the image is placed (uv set, box, planar, cylindrical or spherical projection; offset, scale, rotation), repeated (repeat, clamp, mirror), filtered, read (colour space, channel, range, invert, multiply) and how strong a normal or bump map is. Choose an image from disk; imported models bring their maps as slots already. A part whose texture coordinates are missing or poor can be unwrapped and packed in the UV editor (see [Editors](Editors)).

## The node graph

**Edit graph** opens the node editor: images, mapping, mix, maths, colour ramps, normal maps, bump, and ten procedural patterns (noise, fractal noise, Voronoi, checker, gradient, wave, brushed lines, flakes, wood and marble). Connect node outputs to the material's inputs on the output node; links that cannot work are refused with the reason. Tab adds a node at the pointer, L connects, ? lists the keys. A node browser with search, six node setups, a live preview of the material on a ball and Tidy are in the same window (see [Editors](Editors)). Every change is undoable, and a drag on a value is one step. Procedural patterns fade fine detail to its average when it gets smaller than a pixel, so they do not shimmer.

## Where you see it

Both path tracers (processor and graphics card) render slots, graphs and labels, with PNG, JPEG, HDR and EXR images filtered to the pixel's size, and they agree with each other. An image that is missing or cannot be read shows the slot's fallback colour, and the render status says which. The viewport's **Material preview** mode shows slots and graphs from small maps the engine bakes, on parts with texture coordinates; projected and procedural materials are approximated there, image slots and labels show their images. Images you choose (for slots, labels or the environment) are stored inside the project, so it can be moved.

## Labels

The **Labels** section of the Material page prints images onto the parts that wear the material, like stickers or printed logos: add one from an image, then **Place on Surface** and click where it goes on the part. Set its width and height (in millimetres, linked to the image's proportions), rotation, depth (how far through the part it reaches), opacity, one- or two-sided, and optionally its own roughness and metalness. Drag rows to change which label prints on top. Once a label is selected you can also place it in the viewport by dragging its footprint, and an image dropped on a part becomes a label (see [Editors](Editors)). Every change is undoable.

## Skin, eyes and makeup for characters

Characters from FormCharacter, FormSculpt and FormFabric can be dressed from the form family's look model. `material.skin_from_pigment` turns a pigment state (melanin, its eumelanin share, epidermis thickness, blood volume and oxygenation) into a skin material with its colour, scattering, oily sheen and fine fuzz. `material.eye_from_look` bakes an eye map (sclera with vessels, a procedural iris, the pupil) for the eyeball and makes the cornea clear. `material.makeup` bakes foundation, blush, contour, eyeshadow, eyeliner, lipstick, gloss and the other kinds over a face part from its eye positions. Each is one undo step, reachable from agents and scripts; see `docs/MATERIALS.md` in the repository.

For drawn characters, `toon.head` adds a stylised head with a painted mouth and flat toon colours that ignore the scene's light, and `toon.outlines` draws ink outlines (silhouettes, creases, open edges) on any part as seen from the camera; run it again after moving the camera.

## Thin film and dispersion

A thin film on a surface gives soap-bubble and anodised-metal colours that shift with the angle (thickness in micrometres, the film's refractive index, and a weight). Dispersion splits light by colour in glass and gems (the Abbe number and a scale): a prism shows separate red, green and blue images, a diamond coloured fire. Both work in both path tracers.
