# Library

The Library panel on the left holds 311 material presets in twelve categories: Metal, Plastic, Glass, Paint, Rubber, Fabric, Wood, Stone, Ceramic, Liquid, Gem and Emissive. The full description is `docs/LIBRARY.md` in the repository.

## Where the numbers come from

Every preset is FormShot's own, made from public physical data: metal colours and edge tints computed from measured optical constants (the refractiveindex.info database, CC0), refractive indices and dispersion of glasses, plastics, liquids and gems from measurements and published tables, and lamp colours from their spectra. Finish roughness and dye colours are chosen by hand, and each preset says which of its numbers were chosen and why (the details popover shows its sources).

## Using it

- **Find.** Search by name, tag, category or type (accents and case do not matter). Shelves: All, Favorites, Recent, In project (the document's own materials) and User (your saved presets). Category counts follow the shelf and the search.
- **Apply.** Double-click a tile or press Enter to put it on the selected parts. The tile menu also applies it to the whole group or to every part with the same material. Or drag the tile onto a part in the viewport: Alt takes the whole group, Shift every part with the same material. One undo step either way, and applying the same preset twice reuses the material.
- **Favourites and your own presets.** Star a preset from its tile menu. **Save Selected Material to Library** (the plus button) keeps a material of yours on the User shelf.
- **Thumbnails** are rendered by FormShot's own path tracer on its material ball the first time a tile is seen, and kept.

## Limits

Wood, stone and metallic paint presets get their procedural graph when applied, and thin-film presets (anodised titanium, pearl paints) their film, in both path tracers; Material preview shows only an approximation of the patterns. A saved preset keeps parameters only, not textures or a graph.
