# FormShot material library

Material presets for the Library window. Every preset here is our own work, written from public physical data, and is licensed with the rest of FormShot under Apache-2.0 (each file says so in its `licence` field). No preset, name or description comes from another renderer's library.

## Layout

- `materials/<category>/<slug>.json`: one preset per file. Categories, in the window's order: Metal, Plastic, Glass, Paint, Rubber, Fabric, Wood, Stone, Ceramic, Liquid, Gem, Emissive, Skin, Eye. The folder is the category in lower case.
- `materials/index.json`: every preset with its id, name, category, type, tags, file and the SHA-256 of the file.
- `studios/<id>.json`: the built-in studio presets (lights, environment, ground, cameras, views, image style and render settings around a product), described below.

## Studio presets

Each file in `studios/` is one studio preset in the `formshot.studio` version 1 format (fsh-scene `lighting::studio::StudioPreset`, whose code documents every field and the apply rules). The file is named by the preset's `id`, which never changes once released. `studio.list` lists these files (found through the same locator as the materials), then the user's own presets in `<user data>/formshot/library/studios/`; a file that does not validate is listed with its error. `studio.apply` takes a listed `path`.

| id | Name | Lights | Look |
| --- | --- | --- | --- |
| `bright-catalogue` | Bright catalogue | 3 area | Near-white seamless, soft open shadows, square frame |
| `dark-hero` | Dark hero | 3 area, 1 disc | Black set, low key, rim strips behind, glossy floor, wide frame |
| `flat-lay` | Flat lay | 2 area | Straight-down camera, window softbox past the top edge |
| `single-spot` | Single spot | 1 spot | One warm focused spot on black, long shadow, portrait frame |
| `strip-reflections` | Strip reflections | 3 area | Side strips and an overhead scrim for chrome, glass and gloss |
| `turntable-even` | Turntable even | 1 disc, 3 area | Symmetric light that stays even as the product turns |
| `warm-afternoon` | Warm afternoon | 1 sun, 1 area | Low warm sun, long crisp shadow, sand backdrop |

Every studio preset is our own work, designed from common product-photography practice (key, fill, rim, strip and bounce placement) and tuned by rendering it on the CPU tracer; no preset, name or description comes from another renderer. Studio space puts the product's centre at the origin, Y up and the front toward +Z, sized for a product of `framing.reference_radius` (0.5 m in every built-in); lights, cameras and lumen powers scale with the real product. Presets use only light shapes, environments and ground settings every engine renders: no IES profiles, links, pins or dome.

## Preset format (version 1)

```
{format: "formshot-material-preset", version: 1, id, name, category, type, params, tags, source, licence}
```

- `id` is `<folder>/<slug>`, stable for good: favourites, thumbnails and documents refer to it.
- `type` is a material type id (`metal`, `metal_brushed`, `plastic`, `plastic_clear`, `paint`, `paint_metallic`, `glass`, `glass_thin`, `liquid`, `gem`, `rubber`, `fabric`, `ceramic`, `diffuse`, `emissive`, `wood`, `stone`, `generic`, `skin`, `eye_cornea`, `eye_sclera`, `eye_iris`, `tear`).
- `params` uses the field names of the engine's surface model (`SurfaceParams` in fsh-scene, which follows the OpenPBR Surface parameter names). Applying a preset starts from the type's defaults and sets every key in `params`. Version 1 presets store the full value of every field that defines their look.
- Colours are scene-linear ACEScg, the engine's working space. Lengths are metres, except `thin_film_thickness` in micrometres. `emission_luminance` is in nits (cd/m2) and `emission_color` is normalised to luminance 1, so the number is the surface's luminance.
- `source` says where each number came from: `kind` is `measured`, `published` or `authored`; `reference` and `urls` cite the data; `notes` explains derivations and the reasoning behind authored values; `authored` lists the parameters we chose ourselves (roughness of a finish, the colour of a dyed plastic) when the rest of the preset is measured or published.

## Sources and licences

| Source | Used for | Licence |
| --- | --- | --- |
| refractiveindex.info database, M. N. Polyanskiy, Sci. Data 11, 94 (2024), https://github.com/polyanskiy/refractiveindex.info-database (commit e6d15e364f70de1cad8a96a20f75689f2fba8b21) | Complex refractive index n and k of metals and alloys; refractive index and dispersion of glasses, polymers, liquids and crystals; absorption of water and window glasses | CC0 1.0 |
| CIE 1931 2 degree colour matching functions and CIE illuminant D65, as tabulated in the colour-science Python package (BSD-3-Clause), https://github.com/colour-science/colour | Turning spectra into colours (used only by the conversion, not stored) | CIE standard data; package BSD-3-Clause |
| USDA AMS, Sucrose Conversion Table, Technical Procedures Manual Appendix XV, https://www.ams.usda.gov/sites/default/files/media/SucroseConversionTableXV.pdf | Refractive index of sugar solutions (juices, syrups, soft drinks) | US federal government work |
| Museum of Fine Arts Boston, CAMEO, Gemstone properties table, https://cameo.mfa.org/wiki/Gemstone | Refractive index and dispersion of gems without n data in the database | Facts cited, nothing copied |
| GIA Gem Encyclopedia, emerald facts, https://www.gia.edu/emerald/gem-overview | Emerald refractive index | Facts cited, nothing copied |
| LibreTexts Geosciences, Gemology, Emerald, https://geo.libretexts.org/Bookshelves/Geology/Gemology/16%3A_Gemstones/16.04%3A_Beryl/16.4.03%3A_Emerald | Beryl dispersion (emerald, aquamarine) | Facts cited, nothing copied |
| Orders of magnitude (luminance), https://en.wikipedia.org/wiki/Orders_of_magnitude_(illuminance)#Luminance | Luminance of displays and lamps | Facts cited, nothing copied |

Only numbers are taken from these sources; the presets, names and notes are ours.

## How the numbers were made

- Metals: the base colour is the normal-incidence Fresnel reflectance of the measured n and k, and the edge tint (`specular_color`) is the F82 tint of the OpenPBR metal model: the ratio of the true reflectance at 82 degrees (cosine 1/7) to the Schlick curve through the base colour. Each reflectance spectrum (380 to 780 nm, 5 nm steps) is integrated against the CIE 1931 colour matching functions under D65, normalised so a perfect reflector is white, converted to linear sRGB and then to ACEScg with the engine's matrix. The fitted F0 and tint reproduce the true reflectance at every angle to within 0.043 (27 of the 32 measured metals within 0.03); each preset's notes give its own figure.
- Dielectrics: `specular_ior` is n at 587.6 nm; the Abbe number is (nd - 1) / (nF - nC) at 587.6, 486.1 and 656.3 nm. For gems quoted with a B-G dispersion (nG - nB), the Abbe number uses nF - nC = 0.5845 (nG - nB), which follows from Cauchy's two-term formula.
- Absorbing transparent materials (water, window glasses): `transmission_color` is the Beer-Lambert transmittance exp(-4 pi k d / lambda) at `transmission_depth` d, integrated to a colour like the metals.
- Emitters: `emission_color` is the colour of a blackbody at the lamp's colour temperature, or of the emission line, normalised to luminance 1.
- Authored values (finish roughness, dye and pigment colours, coat settings) are recorded in each preset's `source.authored` and explained in `source.notes`; authored colours give the 8-bit sRGB value they were picked as.
- Skin and eyes: authored by FormShot and tuned on its own CPU renders of a head-sized sphere under the built-in studios, not measured. Six skin tones share one recipe (a full subsurface walk whose red travels about five times as far as blue, the broad specular lobe as the skin, the coat as its thin oily layer and a little fuzz), with shorter walks and a stronger coat as the tone deepens. The eye presets are the clear cornea (index 1.376, the textbook value of the Gullstrand schematic eye) and tear film (1.336), the sclera and five iris colours; iris patterns and sclera vessels belong in maps. No value comes from another application's presets.

## Adding a preset

Write the file by hand in the format above, add its entry to `materials/index.json` (keep the order: category, then name) with the file's SHA-256, and keep the whole library under 2 MB. Cite every measured or published number; list every chosen one in `authored`.
