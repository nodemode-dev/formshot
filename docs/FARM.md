## Bundles

A bundle carries one project to a worker: the saved `.fshot` with everything it embeds, plus every file the project names from outside, packed into one file with deterministic bytes and named by its SHA-256. The dispatcher packs the open document once per batch (`fsh_farm::bundle::pack`), sends it once per connection and hash, and the worker unpacks it into its cache (`Cache::unpack`), where every job of that bundle opens the same project.

### What travels

The project member is the saved project with its embedded textures, IES profiles, environment pictures and kept CAD sources inside it, as [`FILE-FORMAT.md`](FILE-FORMAT.md) describes. Packing also reads every reference to a file on disk and copies the file into the bundle:

| Reference in `scene.json` | Where it is | How the packer finds the file |
| --- | --- | --- |
| texture path | `textures.<key>.path`: material maps, labels, IES profiles, backplates and background pictures | absolute, else from the document's folder |
| environment picture | every `{"kind": "hdri", "path"}`: the document's environment and each shot's | absolute, else from the working folder, then the document's folder |
| OpenColorIO config | every `{"ocio": {"config"}}`: the document's image style and each shot's | as the environment picture |
| LUT files of a config | each `FileTransform` `src` of a carried config | absolute, else each `search_path` entry under the config's folder, then the folder itself, with the config's `environment` variables expanded |
| CAD source kept by path | node metadata `source.cad` (sources above 64 MiB) | as the environment picture |

References that start with `fshot:` (members of the project), `builtin:` or another scheme are left alone. The document's folder is the project file's folder for `pack`; `pack_from(project, base, out_dir)` names it for a project saved to a temporary file. A reference whose file cannot be found keeps its text and is listed in `Bundle::missing` as the project named it (a LUT as `<config>: <src>`); the job renders with the fallback, as it would locally. Import origins (`source.path` and the other `source.*` metadata) are not carried: rendering never reads them.

Each file is copied once, as `files/<first 32 lowercase hex digits of its SHA-256>.<ext>`, where the extension is the original's in lowercase (`bin` when it is not one to eight letters or digits). The same file named twice, or two files with the same bytes, become one member. Each reference becomes `files/<name>`. A carried OpenColorIO config is rewritten so that each `src` it resolves names the flat file instead (the evaluator finds it in the config's own folder), and the rewritten text is stored as `files/<sha>.ocio`. When anything was rewritten, `scene.json` is written again in canonical form and the project is put back together with the same members in the same order; the result must load before the bundle is written.

### The container

| Offset | Size | Field |
| --- | --- | --- |
| 0 | 8 | `FSHBNDL1` |
| 8 | 4 | member count N, little endian, 1 to 65,535 |
| 12 | per member | the index: kind (1 byte, 0 for a plain file; nothing else is accepted), name length (2 bytes LE, 1 to 1024), name (UTF-8), size (8 bytes LE), SHA-256 of the data (32 bytes) |
| after the index | sizes | the members' data in index order, without padding |

The first member is `project.fshot`; the others are `files/<sha>.<ext>` in ascending byte order, each name matching the SHA-256 the index gives. The file ends after the last member. The same project and outside files always give the same bytes, so packing twice gives the same hash; the bundle is written to a part file, synced and renamed to `<out_dir>/<hash>.fshbundle`. A bundle holds at most 4 GiB. Files are streamed in and out in 1 MiB pieces, so a large texture is never held in memory (a 300 MiB file packed and unpacked at 13 MiB peak); the project member itself is read whole, as the engine reads it.

### The worker's cache

The cache is `--cache DIR`, else `<user cache>/formshot/farm` (`FORMSHOT_CACHE`, else `$XDG_CACHE_HOME` or `~/.cache` on Linux, `~/Library/Caches` on macOS, `%LOCALAPPDATA%` on Windows), created 0700. Each bundle unpacks to `<cache>/<hash>/` holding `project.fshot`, `files/` and a `.used` stamp.

`Cache::unpack(hash, file)` refuses, before or while writing into a temporary folder `<cache>/.unpack-...` that is removed on any refusal:

| Refusal | Check |
| --- | --- |
| a hash that is not 64 lowercase hex digits | before anything (the hash names a folder) |
| a bundle file that is a link or not a plain file, or above 4 GiB | before reading |
| a wrong signature, member count or name length | the index |
| a member that is a link or any other kind of entry | the index |
| an absolute name, a backslash, a colon, an empty, `.` or `..` part | the index |
| a name outside `project.fshot` and `files/<sha>.<ext>`, a name not matching its SHA-256, a first member that is not the project, names out of order or repeated | the index |
| a member above 4 GiB, or members above the cache's limit together | the index, before any member is written |
| a file length other than the index's sum | the index |
| a member whose bytes do not match its SHA-256 | each member, as it is written |
| a whole file whose SHA-256 differs from the hash | after the last member |
| a project that does not load | after unpacking |
| `<cache>/<hash>` already present as a link, a file or a folder without a project | before writing |

Every member is created new, never through an existing path. The engine opens environment pictures, OpenColorIO configs and CAD sources as written, not from the project's folder, so after the checks the unpacked project's `files/...` references are rewritten to the files' absolute paths in the cache; the folder is then renamed into place. A bundle already in the cache is reused without reading the file again (`Cache::project`, which also marks it used). `Cache::trim(keep)` adds up the bundles' sizes and removes the least recently used ones, never those in `keep` (the bundles of running jobs), until the cache fits `FORMSHOT_FARM_CACHE_MB` (default 4096); temporary folders older than an hour go too. Links found in the cache are skipped, never followed or removed.

An unpacked project renders the same picture as the original: at the same samples and seed, `formshot-engine render` wrote byte-identical PNGs for a project embedding its textures, HDRI and IES profile, and for one naming three textures, an IES profile, an HDRI, an OpenColorIO config with a LUT, a shot and a CAD source from outside, with the original files moved away.
