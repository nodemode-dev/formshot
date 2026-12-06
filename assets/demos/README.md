# FormShot demo projects

Five ready-made projects that Home offers under Templates, in the Demo category. Opening one copies its `project.fshot` and `thumb.webp` into your project library as a new project of your own, so the demo here is never changed.

Each project keeps two shots, **On black** (the dark hero studio with a soft floor reflection) and **On white** (the bright catalogue studio), with render settings of 1600 by 900 at 128 samples. The headphones keep a Finish variant set (Black, Silver) and the running shoe a Colourway set (Midnight, Beach, Street); each shot remembers which one it shows.

| Folder | Demo | Made by | Licence | Changes |
| --- | --- | --- | --- | --- |
| `headphones/` | Headphones | nodemode.ai, for FormShot | Apache-2.0 | none, our own model |
| `helmet/` | Racing helmet | nodemode.ai, for FormShot | Apache-2.0 | none, our own model |
| `chess/` | Chess set: "A Beautiful Game" | the MaterialX Project, ASWF (2020); conversion to glTF by Ed Mackey (2022) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/legalcode) | textures reduced from 2048 to 1024 px; set in the two FormShot studios |
| `shoe/` | Running shoe: "Materials Variants Shoe" | Shopify (2021) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/legalcode) | textures reduced from 2048 to 1024 px; its three material variants made into the Colourway set; set in the two FormShot studios |
| `toycar/` | Toy car: "Toy Car" | Guido Odendahl (model) and Eric Chadwick (extensions and scene composition), 2020 | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/legalcode) | its cloth backdrop hidden; set in the two FormShot studios |

The chess set, the shoe and the toy car come from the Khronos Group's [glTF Sample Assets](https://github.com/KhronosGroup/glTF-Sample-Assets) (`Models/ABeautifulGame`, `Models/MaterialsVariantsShoe`, `Models/ToyCar`). Their licences exclude logos and trademarks, and none of the three carries one. The headphones and the helmet are original models built in code for FormShot and carry no brand.

`index.json` lists the demos in Home's order with the name, description, search tags and credit line that Home shows. A demo folder holds `project.fshot`, the project, and `thumb.webp`, its 640 by 360 card picture rendered from the On black shot.
