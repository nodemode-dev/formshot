# USD crate files and USDZ packages

This page describes how FormShot writes and reads the binary form of Pixar's USD (the usdc crate file) and USDZ packages, the form AR viewers open. The code is in `native/crates/fsh-io/src/usd/`: `usdc.rs` with its helpers in `usdc/` (`lz4.rs`, `ints.rs`, `types.rs`, `write.rs`, `read.rs`) and `usdz.rs`. Both work on the neutral layer model in `stage.rs` (`Stage`, `Prim`, `Property`, `Value`), which the export builds and the import reads; the usda text form and those two steps live beside them. The rationale and what ran are in `native/HASHOUT_LOG.md` under fsh-io.

## The two forms

| Form | Written | Read | Notes |
| --- | --- | --- | --- |
| usdc (crate) | version 0.8.0 | 0.4.0 to 0.10.0, later minor versions tried | own writer and reader, no dependency |
| USDZ | stored ZIP, layer first, data on 64-byte boundaries | the same; compressed or encrypted members refused | the layer may be usdc or usda |

`usdc::write(&Stage)` and `usdc::read(&[u8])` convert a whole layer; `usdz::write(layer_name, layer, assets)` and `usdz::read(&[u8])` pack and unpack files. `usd::write_usdz` builds a stage from an export scene and packs it as `scene.usdc` with its textures.

## The crate file

A crate file starts with an 88-byte header (`PXR-USDC`, the version, the offset of the table of contents), then holds the value data, then six sections, then the table of contents:

| Section | Holds |
| --- | --- |
| TOKENS | every name and token as null-terminated text, compressed |
| STRINGS | string values as indexes into the tokens |
| FIELDS | (name, value) pairs; names as coded integers, values as compressed 8-byte reps |
| FIELDSETS | runs of field indexes, each ended by 0xFFFFFFFF |
| PATHS | the path tree: path indexes, element tokens (negative for properties) and jumps to siblings |
| SPECS | (path, field set, spec type) for the pseudo-root, prims, attributes and relationships |

Compression is USD's own: a frame around LZ4 blocks (a chunk count byte, then one block or several sized chunks), and for integers a delta coding (the most common difference stored once, 2-bit codes, then 8, 16 or 32-bit differences; 16, 32 or 64 for 64-bit integers). FormShot's writer emits LZ4 blocks of literals only, which keeps writing simple and fast; its reader decodes real LZ4 matches, since files from Pixar's library use them. Integer arrays of 16 values or more are written with the delta coding, so mesh indices shrink well; float arrays are written plain, and the reader also takes the two float codings (whole numbers as integers, a lookup table with indexes).

A value is an 8-byte rep: type number, array, inlined and compressed flags, and 48 bits that hold either the value itself or the offset of its data. Values of 4 bytes or less, exact doubles (as floats), vectors of small whole numbers and diagonal matrices of small whole numbers are inlined; strings, tokens and assets are inlined indexes.

## Values

Writing takes the crate type from the attribute's type name, roles included, and converts the value into it. The table lists the stage value each crate type reads into; writing turns it back by type name.

| USD type | Stage value |
| --- | --- |
| bool, int, uint, int64, half, float, double, string, token, asset | Bool, Int, UInt, Int64, Half, Float, Double, String, Token, Asset |
| uchar, uint64 | UInt, Int64 (the same bits) |
| timecode | Double |
| float2, half2, texCoord2f/h | Float2 |
| float3, half3, color3f/h, point3f/h, normal3f/h, vector3f/h | Float3 |
| float4, half4, color4f/h, quatf, quath | Float4 (quaternions as i, j, k, real) |
| double3, point3d, normal3d, vector3d, color3d | Double3 |
| matrix4d, frame4d | Matrix4d |
| double2, double4, quatd, matrix2d, matrix3d | DoubleArray |
| int2, int3, int4 | IntArray |
| int[], uint[], uchar[], bool[] | IntArray |
| float[], half[]; double[], timecode[], int64[], uint64[] | FloatArray; DoubleArray |
| float2[] to float4[] and their roles, half and quat arrays | Float2Array, Float3Array, Float4Array |
| double2[] to double4[], quatd[], matrix2d[], matrix3d[] | DoubleArray, flattened |
| int2[] to int4[] | IntArray, flattened |
| matrix4d[] | Matrix4dArray |
| token[], string[], asset[] | TokenArray, StringArray, AssetArray |
| dictionary, variant selections | Dictionary |
| list edits of tokens, strings, ints | TokenArray, StringArray, IntArray |
| references, payloads, path list edits | References (path lists with empty assets) |

Metadata names follow the usda keywords: `doc`, `inherits`, `variantSets` and `variants` are stored in the crate as `documentation`, `inheritPaths`, `variantSetNames` and `variantSelection`. Known fields get their crate type back on writing (`apiSchemas` a token list edit, `references` and `payload` reference and payload list edits, `inherits` and `specializes` path list edits, `subLayers` a string vector); every other metadata value is written in the type its stage value implies, and reads back as the same variant. Connections and relationship targets are written as explicit lists.

What the stage cannot hold is lost when a file goes through it: value blocks (`= None`), the kind of a list edit (explicit, append and delete come back as a prepend; deletions are dropped), layer offsets and custom data on references, the contents of variant sets (the names and selections are kept), and relational attributes.

## Packages

A USDZ package is a ZIP archive whose files are stored, never compressed, whose first file is the layer, and whose file data each start on a 64-byte boundary so a viewer can map them straight from the archive. The writer pads with a local extra field (id 0x1986) before each file's data, writes a fixed date so equal input gives equal bytes, checks that names are relative and unique, and refuses more than 4 GB or 65535 files. The reader takes the file nearest the archive's start as the layer, checks every checksum, and refuses compressed or encrypted members with a sentence that names the file.

## Errors

Damaged files never panic: every count and offset is checked against the bytes present before anything is allocated, decompression stops at the size the frame declares, nesting stops at 64 levels for values and 1000 for prims, and a damaged path tree cannot loop. A crate older than 0.4.0 and a value type the reader does not know are `unsupported` with the field and type number named; everything else wrong is `malformed`.

## Verification

Checked against Pixar's own library (usd-core 26.11, and the ARKit rules of usd-core 25.8) outside the repository:

- usda files covering every USD value type, converted by Pixar's library to crate versions 0.4.0 to 0.10.0, read by FormShot, written back and compared as text: equal except for the losses listed above.
- A stage with every stage value written by FormShot opens with the right values and survives a rewrite by Pixar's library.
- A USDZ with a mesh, a UsdPreviewSurface material and a PNG texture: 0 findings from all 30 validators, 0 errors from the ARKit rules, both files stored and aligned.
- Eleven published USD crate layers from the usd-wg assets repository (CC0, CC BY, CC BY-SA, Apache-2.0) read and rewrite with no value difference.
- 14,000 truncated or bit-flipped copies: errors, no panics.
- A 1,000,000-point mesh with 4 million indices and uvs: written in 0.3 s and read in under 0.1 s in the dev build, 25 MB.
