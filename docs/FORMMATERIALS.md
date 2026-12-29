# FormMaterials

FormMaterials is the material maker of the Form apps: 3,000 seamless material presets on 25 shelves, a maker for presets of your own, and four detailed models. Scene > FormMaterials... opens it, Scene > My Presets... opens the shelf of the presets you saved, and Scene > FormMaterials Shapes... opens the models.

2,978 of the presets are the Form apps' own (`backend/app/form_presets/`, Apache-2.0). They, and the 22 on the shelf Classics, are short text recipes drawn by [Patina](https://github.com/Kim2091/patina-toolset), a separate program by Kim2091 under the Apache License 2.0. It is the only place that name appears: here, in `NOTICE.md` and in the small credit at the bottom of the window.

## Getting it

The presets come with FormShot; the program that draws them does not. The first time, press **Download FormMaterials** in the window (about 170 MB, about 330 MB on disk). FormShot fetches the program's source, uv and Python packages from their publishers, checks each against a pinned SHA-256, and ends with a small drawing, so an install that cannot draw says so at once. Every Form app on the computer shares the one copy. **Remove FormMaterials** at the bottom of the window deletes it and leaves your presets.

It runs on your graphics card as a separate program: Metal on macOS, Vulkan on Windows and Linux. The project behind it says that it does not support macOS; FormShot asks for Metal there, and that has not been tried on a Mac yet. It is not on Android.

## Materials

1. Choose a shelf or search, then choose a preset and a size (512 to 4096 pixels).
2. **Put on the selected parts** adds the material to the project and puts it on them, as one undo step. **Add to the project** only adds it.

The maps go through FormShot's own texture set import (`material.import_maps`), so the result is an ordinary material with its pictures kept in the project: base colour, roughness, metalness, normal, height and ambient occlusion. It is projected from three sides at its real size, so parts need no UVs. A project opens without FormMaterials.

## Making and saving your own presets

1. Choose any preset. Its controls stand under the picture: the sliders the recipe has (rust, moss, depth of the joints), a swatch for every colour, hue, colour strength, lighter or darker, depth, width in metres, and **Shuffle the pattern**. The picture is drawn again when you let a control go.
2. Give it a name and press **Save as my preset**. It goes on the shelf **My presets**, which every Form app on the computer shares.
3. A preset of your own can be changed and saved again, renamed, deleted, and shared: **Share** saves it as one `.formpreset` file, and **Add a file** takes such a file, or the plain text of a recipe, from someone else.

**Edit recipe** opens the text: Check finds mistakes with their line and Preview draws it. **From a picture** measures the colours and the layout of a photo or an old texture and writes a recipe that starts from them; the picture itself is not used in the material.

## Shapes

Each of the four models is built when you use it, new or worn, which can take a minute or more, and stands on the floor at its real size with its own material.

## For agents

| Tool | What it does | Hints |
| --- | --- | --- |
| `formshot_formmaterials_info` | whether FormMaterials is here, its presets by shelf or by words, guide, nodes and shapes | read-only |
| `formshot_formmaterials_preview` | draws a preset, by id or as text, and answers the picture | read-only |
| `formshot_formmaterials_apply` | adds a material, and puts it on `nodes` when they are given; one undo step; `name` saves the recipe among the person's presets | |
| `formshot_formmaterials_shape` | builds a shape and adds it to the scene | |

An agent can write a recipe but cannot download FormMaterials: the tools say that the person has to press the button.

## Where the code is

`backend/app/form_patina.py`, `backend/app/form_patina_routes.py`, `backend/app/form_presets/` and `frontend/src/patina/` are family files, the same bytes in FormSurface, FormSculpt, FormShot and FormCraft; they keep the name of the program they run. FormShot's own side is `backend/app/routers/patina.py`, `backend/app/mcptools/patina.py` and `frontend/src/ui/patina/index.ts`. Two environment variables move the folders: `FORM_PATINA_HOME` (the program) and `FORM_PATINA_LIBRARY` (your presets).
