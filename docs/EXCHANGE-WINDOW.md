# Exchange in the window

This page describes the window side of FormShot's exchange work: the Export Scene, Export Web Configurator and Export Spin Viewer dialogs, the Import Material sheet, the drops that reach it, and the service routes the browser window needs to hand files over. The engine commands are described in [`EXPORT.md`](EXPORT.md), [`USD.md`](USD.md), [`USDZ.md`](USDZ.md), [`WEB-CONFIGURATOR.md`](WEB-CONFIGURATOR.md) and [`SPIN-VIEWER.md`](SPIN-VIEWER.md). The window code is `frontend/src/ui/exchange/` (`index.ts` commands, `sheet.ts` the shared dialog frame, `files.ts` places and downloads, `model.ts`, `web.ts`, `spin.ts`, `material.ts`, `drop.ts`), the service routes are `backend/app/routers/exchange.py`. The rationale and what ran are in `frontend/HASHOUT_LOG.md` and `backend/HASHOUT_LOG.md`, both under Exchange.

## Commands

| Command | Menu | Engine commands |
| --- | --- | --- |
| `file.exportScene` | File > Export Scene... | `export.formats`, `export.model` |
| `file.exportWeb` | File > Export Web Configurator... | `export.web`, `export.web_status`, `export.web_cancel` |
| `file.exportSpin` | File > Export Spin Viewer... | `export.spin`, `export.spin_status`, `export.spin_cancel` |
| `file.importMaterial` | File > Import Material... | `material.probe_import`, `material.import_mtlx`, `material.import_maps` |

Each command is enabled while the engine's catalogue has its first engine command (or has not answered yet), and asks for an open project. `file.importMaterial {paths}` (or `{path}`) imports the given paths without a picker. Import Material is also reachable from the import button in the Library panel's head and from the Material page's New picker, next to Material Templates....

## The dialogs

The three export dialogs and the import sheet share one frame: a fixed size, a scrolling body of options, a status block (a progress row that appears only after 300 ms, then a fixed notes box where the engine's warnings are listed one per line) and a footer with what the export will do, Cancel (Stop while running, Close when finished), the result button and the action. Closing the dialog while it runs leaves the work running; it ends with a toast.

**Export Scene.** The format list comes from `export.formats`. Under it, what the format carries and the side files it writes; USDZ adds that it follows AR conventions (standing on the ground at the origin, preview surface materials, no lights) and STL that it holds triangles only. Content: selected parts only, keep hidden parts marked hidden, material variants, FormShot materials (GLB extras with each material's and light's FormShot JSON, so FormShot reopens both exactly) and text instead of binary (STL, PLY); Materials: bake what the format cannot carry into pictures, and the bake size. An option the chosen format does not read is disabled with that reason. The file name defaults to the project's title. `export.model` has no progress of its own, so the bar slides until it answers; it cannot be stopped. Its warnings stay listed in the dialog; without warnings the dialog closes.

**Export Web Configurator.** Shows: 3D viewer, Pictures or Both; the most configurations to export; the page title; for pictures the longest side, the samples (the document's unless chosen) and JPEG or PNG. After the page is written, the picture jobs are followed every 600 ms ("Rendering pictures: 3 of 12" with the mean progress); Stop cancels the jobs that have not finished, and the pictures that did not render are listed.

**Export Spin Viewer.** Columns and rows, the lowest and highest camera heights (more than one row), the start angle, the frame size and samples (the document's unless chosen), JPEG or PNG with its quality, the background (as rendered, transparent for PNG, or a colour) and inertia. More than 1296 frames is refused before export. Progress follows `export.spin_status` (rendering, then assembling); Stop cancels every frame and leaves no folder.

**Import Material.** For each source in turn (a `.mtlx` file, a ZIP archive, a folder, or maps of one set): the files are sent to the service in the browser, `material.probe_import` reads them, and the sheet lists what will be imported. A MaterialX document gives one row per material with a check box, the roles of its maps and its surface model; a texture set gives one row per set with its roles, its real-world size and the files it skipped. Notes list missing maps, skipped surfaces, images without a role word, a second normal map and MaterialX documents inside a ZIP (unpack the archive and import the `.mtlx` to use them). A texture set takes an optional material name and its placement: three planes at the set's real-world size, or the part's UVs. Import adds the materials as one undo step per source.

## Places and results

| | Desktop | Browser |
| --- | --- | --- |
| where | the save panel, starting in the last folder used; web and spin exports name the folder to create | a new folder under `<projects>/.exports/` that the service makes |
| when done | a toast with Show in Folder (also a button in the dialog) | the result downloads at once; the toast and the dialog offer Download again |
| model with side files (OBJ, USDA, USDC) | the files beside the model | one ZIP of the model and its side files |
| web configurator, spin viewer | the folder | the folder as `<name>.zip` |

The spin export is sent with `overwrite` because the save panel has already asked before replacing a folder, and a browser export always writes into a new one.

## Drops

The import drop card now says what a drop will do:

| Dragged | Card | Goes to |
| --- | --- | --- |
| models, projects or other files | Drop to import into the scene | Import Model, as before |
| images over the viewport | Drop on a part to place it as a label | the Labels section |
| images elsewhere | Drop to import the maps as a texture set | Import Material |
| `.mtlx` files | Drop to import the MaterialX materials | Import Material |
| ZIP archives | Drop to import the texture sets in it | Import Material |
| folders (desktop) | Drop to import what the folders hold | Import Model when they hold models, else Import Material |

In the browser the card can see only the types of what is dragged, so a `.mtlx` file or a folder shows the general text until it is dropped; a dropped folder keeps its layout when uploaded, so a MaterialX document finds its images beside it. Loose maps dropped together are grouped under their shared name prefix. The hooks are `claimFileDrop` and `captionDrop` in `frontend/src/ui/import/drop.ts`, beside the existing `claimNativeDrop`.

## Service routes

| Route | Guard | Does |
| --- | --- | --- |
| `POST /api/exchange/exports` | window key | makes an export folder, answers `{id, folder}`; folders older than a day are removed then |
| `GET /api/exchange/exports/{id}/download?path=&zip=&name=` | window key or one-use ticket | a file inside the folder as it is, or a folder (or the whole export) as a ZIP; paths that leave the folder, follow a link out of it, or name a dot or `.part` entry are refused |
| `DELETE /api/exchange/exports/{id}` | window key | removes a failed or cancelled export |
| `POST /api/exchange/materials` | window key | multipart `files` (nested names kept) of `.mtlx`, `.zip`, `.json` and map images into `<projects>/.imports/<id>/`, swept like model uploads; answers `{id, folder, files, bytes}` |

## Models

USD (`.usd`, `.usda`, `.usdc`, `.usdz`), Rhino (`.3dm`) and IFC (`.ifc`) open wherever models do: Import Model and its drops, Home's picker and drops, files given to the desktop app at launch, the import upload and the folder scan.

## Not covered

The desktop dialogs (save and open panels, Show in Folder) and native drops have not run in the desktop app. A ZIP holding a MaterialX document is not unpacked for it. A `.usda` or `.usdc` picked in the browser goes without the textures beside it, as only glTF and OBJ take sibling files in the browser upload.
