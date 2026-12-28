# Patina materials and shapes

Scene > Patina Materials... and Scene > Patina Shapes... open [Patina](https://github.com/Kim2091/patina-toolset), a material maker by Kim2091 under the Apache License 2.0. It draws seamless materials from short text recipes (bricks, boards, cloth, stone, rust and more), and it can build a few detailed models.

## Getting it

Patina is not in FormShot. The first time, press **Download Patina** in its window (about 170 MB, about 330 MB on disk). FormShot fetches Patina's source, uv and Patina's own Python packages from their publishers, checks each against a pinned SHA-256, and ends with a small drawing, so an install that cannot draw says so at once. Every Form app on the computer shares the one copy. **Remove Patina** at the bottom of the window deletes it and leaves your recipes.

It runs on your graphics card as a separate program: Metal on macOS, Vulkan on Windows and Linux. Patina's own project says that it does not support macOS; FormShot asks for Metal there, and that has not been tried on a Mac yet. It is not on Android.

## Materials

1. Choose a material and a size (512 to 4096 pixels).
2. **Put on the selected parts** adds the material to the project and puts it on them, as one undo step. **Add to the project** only adds it.

The maps go through FormShot's own texture set import (`material.import_maps`), so the result is an ordinary material with its pictures kept in the project: base colour, roughness, metalness, normal, height and ambient occlusion. It is projected from three sides at its real size, so parts need no UVs. A project opens without Patina.

**Edit recipe** opens the text: Check finds mistakes with their line, Preview draws it, and Save keeps it among your own. **From a picture** measures the colours and the layout of a photo or an old texture and writes a recipe that starts from them; the picture itself is not used in the material.

## Shapes

Four models come with Patina. Each is built when you use it, new or worn, which can take a minute or more, and stands on the floor at its real size with its own material.

## For agents

| Tool | What it does | Hints |
| --- | --- | --- |
| `formshot_patina_info` | whether Patina is here, its recipes, guide, nodes and shapes | read-only |
| `formshot_patina_preview` | draws a recipe, by id or as text, and answers the picture | read-only |
| `formshot_patina_apply` | adds a material, and puts it on `nodes` when they are given; one undo step | |
| `formshot_patina_shape` | builds a shape and adds it to the scene | |

An agent can write a recipe but cannot download Patina: the tools say that the person has to press the button.

## Where the code is

`backend/app/form_patina.py`, `backend/app/form_patina_routes.py` and `frontend/src/patina/` are family files, the same bytes in FormSurface, FormSculpt, FormShot and FormCraft. FormShot's own side is `backend/app/routers/patina.py`, `backend/app/mcptools/patina.py` and `frontend/src/ui/patina/index.ts`. Two environment variables move the folders: `FORM_PATINA_HOME` (the program) and `FORM_PATINA_LIBRARY` (your recipes).
