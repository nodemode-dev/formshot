# Third-party notices

FormShot is licensed under the Apache License 2.0 (see `LICENSE`). Copyright 2026 NodeAgentc, Inc.

This file is the human list: what each component is and why it is there. `THIRD-PARTY-NOTICES.txt` lists every package that ships with its version and licence; `./formshot notices` replaces it with the full licence texts (copyright lines, conditions and disclaimers) from the installed Python packages, `frontend/package-lock.json`, `native/Cargo.lock`, `src-tauri/Cargo.lock` and the cargo registry, and `./formshot notices --check` checks it covers what ships. It ships in every installer beside this file, is frozen into the service, and is shown in Preferences under About.

FormShot 0.37.0 is not released yet; the latest release is 0.16.1. Licences marked "to confirm" below were not read from package metadata on the machine that wrote this file, and are confirmed when the lock files are complete and `./formshot notices` runs.

## Included in this repository

| Work | License | Where |
| --- | --- | --- |
| formvis shared agent dock 2.4.2 (nodemode-ai), made in formPDF, copied unchanged | Apache-2.0 | `frontend/src/dock/` |
| formsurface service modules: agent bus, terminals, Claude Code, Codex, Cursor and Antigravity tabs, Chat, events, commands, external editor, local guard, window key, startup, project library, PyInstaller entry (nodemode-ai) | Apache-2.0 | `backend/app/agent/`, `backend/app/{local_guard,window_key,startup,project_library}.py`, `backend/formshot_engine.py` (adapted; `agent_lookup.py` unchanged) |
| formsculpt engine bridge pattern and HTTP MCP endpoint design (nodemode-ai) | Apache-2.0 | `backend/app/engine.py`, `backend/app/routers/mcp.py` (adapted) |
| formsculpt launcher, setup scripts, doctor and build_app; formfabric i18n check; formsurface MCP stdio bridge (nodemode-ai) | Apache-2.0 | `formshot`, `formshot.bat`, `build_app`, `setup/`, `mcp/` (adapted) |
| formsurface and formsculpt desktop shell (nodemode-ai) | Apache-2.0 | `src-tauri/src/` (adapted) |
| Form family window shell: tokens, themes, registry, menus, palette, toast, dialog, Home, Preferences, Chat pane and macOS menu (nodemode-ai) | Apache-2.0 | `frontend/src/shell/`, `frontend/src/styles/`, `frontend/index.html` (adapted) |
| NodeMode design system tokens | MIT | `frontend/src/styles/tokens.css` (values) |
| FormShot Link, the Blender add-on (nodemode-ai), our own code; it imports Blender's Python API only when Blender runs it, and nothing of Blender is included or linked | Apache-2.0 | `integrations/blender/formshot_link/` || Hosek-Wilkie sky model 1.4a coefficient tables (`ArHosekSkyModelData_Spectral.h`: sky, radiance, solar radiance and limb darkening datasets), Copyright (c) 2012 - 2013 Lukas Hosek and Alexander Wilkie, converted to f32 | BSD-3-Clause (the notice is reproduced at the top of the file and in `THIRD-PARTY-NOTICES.txt`) | `native/crates/fsh-render-cpu/src/hosek_data.rs`; the evaluation in `hosek.rs` is our own code written from the papers (Hosek and Wilkie, ACM TOG 31(4) 2012 and IEEE CG&A 33(3) 2013) |
| Academy Color Encoding System (ACES) 1.3 CTL transforms (RRT, the sRGB 100 nit dim ODT, ACESlib tone scales and colour utilities; the ACES 1.x output transforms and built-ins), Copyright 2015 Academy of Motion Picture Arts and Sciences, ported operation for operation with their constants | the A.M.P.A.S. ACES licence (permissive; copies must keep the copyright notice, conditions and disclaimer, reproduced in `THIRD-PARTY-NOTICES.txt`) | `native/crates/fsh-render-cpu/src/develop/aces.rs`, `native/crates/fsh-ocio/src/aces.rs`, `native/crates/fsh-wasm/src/develop.wgsl` |
| AgX inset and outset matrices and sigmoid parameters (T. Sobotka's AgX as built for Blender by E. Chow, AgX_LUT_Gen), as published in Filament's `ToneMapper.cpp`, Copyright (C) 2021 The Android Open Source Project | Apache-2.0 (Filament's file header); the licence of the AgX_LUT_Gen repository itself was not read when this list was written and is to confirm | `native/crates/fsh-render-cpu/src/develop/agx.rs`, `native/crates/fsh-wasm/src/develop.wgsl` |
| Studio presets (seven built-in studios) | Apache-2.0, our own work | `assets/library/studios/` |
| form3d 0.17.0 pack record (nodemode-ai, from formai-binaries) | Apache-2.0 | `native/form3d.json`, copied unchanged; `setup/form3d.py` fetches the archive it names |
| Character pack records (nodemode-ai, from formai-binaries) | Apache-2.0 | `backend/app/characterpacks/`, copied unchanged; the packs themselves are in "Character packs" below |
| FormCraft's character building (nodemode-ai), our own code: face marks, the head hair grows on, eyes, mouth, skin and hair looks | Apache-2.0 | `native/crates/fsh-character/src/` (adapted from FormCraft 0.19.0's `fcb-core`) |

## Built from the form3d pack

The look, toon, motion and character crates come from form3d 0.17.2 (Apache-2.0, Copyright 2026 NodeAgentc, Inc., published from nodemode-dev/formai-binaries). The archive is downloaded by `setup/form3d.py`, checked against the SHA-256 in `native/form3d.json` and unpacked to `vendor/form3d-0.17.2/`, which git ignores; its `LICENSE`, `NOTICE.md` and `THIRD-PARTY-NOTICES.txt` travel inside it. The engine links them unedited through Cargo path dependencies:

| Crate | License | Why it is there |
| --- | --- | --- |
| frg-look 0.16.0 | Apache-2.0 | the spectral skin pigment model and its diffusion profile (`material.skin_from_pigment`), the eye material schema with the procedural iris and sclera (`material.eye_from_look`) and makeup masks and layers (`material.makeup`). Its spectral values come from published equations; the Prahl hemoglobin table is not used (form3d's own notice) |
| frg-toon 0.16.0 | Apache-2.0 | the stylised head generator (`toon.head`) and outline extraction for any mesh (`toon.outlines`), after Hertzmann and Zorin's smooth silhouettes as cited in form3d's notice |
| frg-motion 0.17.2 | Apache-2.0 | the F3CLIP skeletal clip format and its sampling (`anim.clip_info`, `anim.apply_clip`, and clips sent over `link.sync`). It holds no third-party data; FormShot ships no clips, so the Microsoft Rocketbox clips of the separate form3d-motion pack are neither built nor shipped |
| frg-basemesh 0.17.0, frg-body 0.17.0, frg-pose 0.17.0, frg-groom 0.16.0, frg-mouth 0.16.0, frg-facesolve 0.17.0, form3d-export 0.16.0 | Apache-2.0 | the characters of `character.*` (native builds only): bodies, poses, hair, brows, lashes, teeth and eyes. They hold no third-party data; what they read is in the character packs below. MHR's pose correctives are off unless a person turns them on, since the patents US 10,395,411 B2 and US 11,017,577 B2 may cover them |
| frg-measure 0.17.1, frg-face 0.17.1, frg-rig 0.17.1, frg-skin 0.17.1, frg-weights 0.17.1, frg-analyze 0.17.1, frg-drive 0.17.1, frg-anim 0.17.1, frg-core 0.17.1 | Apache-2.0 | linked because the crates above need them |
| Momentum Human Rig v1.2.2 joint limits and twist shares, Copyright (c) Meta Platforms, Inc. and affiliates, https://github.com/facebookresearch/MHR | Apache-2.0 (the same text as FormShot's `LICENSE`) | `crates/frg-pose/data/mhr.json` in the form3d pack, compiled into the engine with frg-pose. Changes, as form3d's notice states them: the per-model-parameter limits (`limit_min`, `limit_max`, `limit_parameter_index`) and the `parameter_transform` of the release's `rig.npz` were converted to per-joint Euler ranges in degrees and to twist shares for the `*_proc` joints; nothing else of the rig is included |

No other crate of the pack is linked, so the ICT-FaceKit Light face template in it is neither built nor shipped. The crates.io dependencies of the linked form3d crates are glam (below), serde and serde_json; none is new with frg-motion or the character crates.

## Character packs

Not in the repository, the app or its installer. The app downloads one when the person asks, checks it against the SHA-256 in `backend/app/characterpacks/` and unpacks it to the user cache, where it can be removed. Each pack carries its own `NOTICE.md` and licences. The About panel shows these credits.

| Pack | Licence | What it holds and asks |
| --- | --- | --- |
| form3d-basemeshes 0.1.1 | CC0 1.0 | Human Base Meshes 1.4.1 by Blender Studio; authors Julien Kaspar, Dan Ulrich, Paul Kotelevets, Tonatiuh de San Julián. The pack gives the two stylized female bodies a plain fitted base layer in place of the surface the bundle has there |
| form3d-ellie 0.1.0 | CC-BY (the source names no version; licence: https://creativecommons.org/licenses/by/4.0/) | Ellie from Sprite Fright, (c) Blender Foundation / Blender Studio, CC-BY; converted to glTF and given a bodysuit by NodeAgentc, Inc. |
| form3d-poses 0.1.0 | CC-BY (the source names no version; licence: https://creativecommons.org/licenses/by/4.0/) | Poses: Ellie Pose Library v2.0.0 by Blender Studio (https://studio.blender.org/projects/sprite-fright/ellie/), copyright Blender Foundation; retargeted onto our bodies by NodeAgentc, Inc. |
| form3d-bodies 0.3.0 | Apache-2.0 (Momentum Human Rig, Copyright (c) Meta Platforms, Inc. and affiliates) and CC0 1.0 (MPFB2, the MakeHuman community) | the slider bodies; the change list is in the pack |
| form3d-groom 0.2.1, form3d-looks 0.2.0 | Apache-2.0 | our own hair, brow and lash styles and skin detail; no scans or photographs of people |

Two things about characters do come with the app. The garments in `assets/library/garments/` were sewn and draped in FormFabric (Copyright 2026 NodeAgentc, Inc., Apache-2.0; nothing is taken from another app or a scan), and `crates/fsh-character/src/settle.rs` is FormFabric's collision step under the same licence. The small pictures in `frontend/src/ui/character/pictures/` were rendered in FormRig (`stylized-female.webp` in FormShot) by NodeAgentc, Inc. with its own hair and eyes: the four Blender bodies from the Human Base Meshes (CC0 1.0), `mpfb2.webp` from the MPFB2 body (MakeHuman community, CC0 1.0), `mhr.webp` from the Momentum Human Rig (Copyright (c) Meta Platforms, Inc. and affiliates, Apache-2.0), and `ellie.webp` and `ellie-short-hair.webp` from Ellie from Sprite Fright, (c) Blender Foundation / Blender Studio, CC-BY (https://creativecommons.org/licenses/by/4.0/; the source names no version), converted to glTF and rendered by NodeAgentc, Inc. from https://studio.blender.org/projects/sprite-fright/ellie/.

## Distributed with the app

| Package | License | Notes |
| --- | --- | --- |
| Inter, JetBrains Mono (fontsource 5.3.0) | OFL-1.1 | bundled fonts |
| @tauri-apps/api 2.13.0 | Apache-2.0 OR MIT | the window's bridge to the desktop shell (menus, dialogs) |
| @xterm/xterm 6.0.0, @xterm/addon-fit 0.11.0 | MIT | the terminal in the agent dock |
| Tauri 2 crates and plugins (tauri, tauri-build, tauri-plugin-shell, -dialog, -updater, -single-instance) | MIT OR Apache-2.0 (to confirm) | desktop shell |
| regex, serde, serde_json | MIT OR Apache-2.0 (serde and serde_json read from the registry; regex to confirm) | shell and engine |
| windows-sys (Windows), objc2, objc2-app-kit, objc2-foundation (macOS) | to confirm | desktop shell platform calls |
| rayon 1.12.0 and rayon-core 1.13.0 | MIT OR Apache-2.0 | parallel BVH builds and render tiles |
| glam 0.34.3 | MIT OR Apache-2.0 | the vector types of frg-look's face chart and makeup masks (fsh-commands, through frg-look) |
| roxmltree 0.21.2 | MIT OR Apache-2.0 | reads the XML inside 3MF files (fsh-io) |
| bevy_mikktspace 1.0.0 | Zlib AND (MIT OR Apache-2.0) | MikkTSpace tangents for imported meshes (fsh-io); the package carries the MIT and Apache texts, its README names the Zlib licence of the original MikkTSpace code |
| libloading 0.8.9 | ISC (read from the package's LICENSE and Cargo.toml in the cargo registry) | loads Intel Open Image Denoise at run time in native builds (fsh-oidn); it was already in the lock file through wgpu |
| zune-jpeg 0.5.15 and zune-core 0.5.4 | MIT OR Apache-2.0 OR Zlib | decodes JPEG textures, baseline and progressive (fsh-io), in the engine and in the window's WebAssembly engine |
| ufbx 0.11.5 (with the ufbx C library it compiles) | MIT OR Unlicense (used under MIT) | reads FBX files in native builds (fsh-io); the crate package carries no licence file: its Cargo.toml declares the licence and the upstream ufbx repository's LICENSE gives MIT or public domain |
| ogawa-rs 0.4.0 (Traverse Research) | MIT OR Apache-2.0 | reads curves from Alembic (Ogawa) files in native builds (fsh-io) |
| memmap2 0.5.10, half 2.7.1, anyhow 1.0.105, thiserror 1.0.69 and thiserror-impl 1.0.69 | MIT OR Apache-2.0 | used by ogawa-rs (fsh-io, native builds) |
| byteorder 1.5.1 | Unlicense OR MIT (used under MIT) | used by ogawa-rs (fsh-io, native builds) |
| crossbeam-deque, crossbeam-epoch, crossbeam-utils, either | MIT OR Apache-2.0 | pulled in by rayon |
| itoa, zmij, memchr | MIT OR Apache-2.0; MIT; Unlicense OR MIT (used under MIT) | pulled in by serde_json |
| serde_core, serde_derive, proc-macro2, quote, syn, unicode-ident | MIT OR Apache-2.0; unicode-ident (MIT OR Apache-2.0) AND Unicode-3.0 | serde's derive, compiled at build time |
| chacha20poly1305 0.11.0, x25519-dalek 3.0.0, hkdf 0.13.0, hmac 0.13.0, sha2 0.11.3, getrandom 0.4.3, zeroize 1.9.2 | MIT OR Apache-2.0; x25519-dalek BSD-3-Clause (read from the cargo registry) | the render farm's sealed connections and its token (fsh-farm, native builds only) |
| aead 0.6.1, chacha20 0.10.2, poly1305 0.9.1, cipher 0.5.2, universal-hash 0.6.1, inout 0.2.6, crypto-common 0.2.2, digest 0.11.3, block-buffer 0.12.1, hybrid-array 0.4.15, typenum 1.20.1, cpufeatures 0.3.1, const-oid 0.10.3, cmov 0.5.4, ctutils 0.4.8, rand_core 0.10.1, curve25519-dalek 5.1.0, subtle 2.6.1 | MIT OR Apache-2.0; curve25519-dalek and subtle BSD-3-Clause (read from the cargo registry) | pulled in by the farm's crypto crates |
| FastAPI 0.143.0, Starlette 1.10.0, uvicorn 0.54.0, websockets 17.2 | MIT (FastAPI), BSD-3-Clause (Starlette, uvicorn, websockets) | the service |
| ptyprocess 0.7.0 (Unix), pywinpty 3.0.5 (Windows) | ISC; MIT (to confirm) | terminal sessions in the service |
| keyring 25.7.0, cryptography 51.0.1 | MIT; Apache-2.0 OR BSD-3-Clause | provider keys: the system's password store first, otherwise an AES-GCM sealed file (`backend/app/form_secrets.py`) |
| jaraco.classes, jaraco.context, jaraco.functools, more-itertools, jeepney, SecretStorage (Linux), pywin32-ctypes (Windows), cffi, pycparser | MIT; jeepney MIT; SecretStorage BSD-3-Clause; pywin32-ctypes BSD-3-Clause; cffi MIT; pycparser BSD-3-Clause | pulled in by keyring and cryptography |
| Other Python packages frozen into the service | MIT: annotated-doc, annotated-types, anyio, h11, pydantic, pydantic-core, typing-inspection; BSD-3-Clause: click, idna; Apache-2.0: opentelemetry-api; PSF-2.0: typing-extensions and the CPython runtime | read from the installed metadata of `backend/requirements.txt`, 2026-12-02 |
| PyInstaller 6.16.0 bootloader | GPL-2.0-or-later with the Bootloader Exception (to confirm) | starts the frozen service; the exception allows it in programs under any licence, and the rest of PyInstaller is a build tool |
| Rust standard library | MIT OR Apache-2.0 | compiled into the engine, its Python module, the browser engine and the desktop shell |

## Build tools, not shipped

| Package | License | Notes |
| --- | --- | --- |
| Vite 8.3.8 with rolldown, postcss and lightningcss | MIT; lightningcss MPL-2.0 | builds the window; lightningcss is used unmodified at build time and none of it is in the app |
| TypeScript 7.0.2 | Apache-2.0 | type check |
| @tauri-apps/cli 2.13.0 | Apache-2.0 OR MIT | desktop builds |
| cc 1.12.0, find-msvc-tools 0.1.16, shlex 2.0.1 | MIT OR Apache-2.0 | compile ufbx's C source when the engine is built; none of it is in the app |
| curve25519-dalek-derive 0.1.1, rustc_version 0.4.1, semver 1.0.28 | MIT OR Apache-2.0 | curve25519-dalek's derive macro and build script, run when the engine is built; none of it is in the app |

## Downloaded on request, not shipped

| Program | License | Notes |
| --- | --- | --- |
| FormCAD kernel worker `formcad-kernel` (release occt-8.0.1, built on OpenCascade by nodemode-ai) | as listed in its release record `occt-licence.json`, which is pinned by SHA-256 and checked before install | opens STEP and IGES files; downloaded into the user cache folder only when the person asks (`./formshot cad fetch` or Preferences > CAD Import), run as a separate process and never linked into FormShot |
| Patina 1.1.0 by Kim2091 (https://github.com/Kim2091/patina-toolset, commit 57d4a62) | Apache-2.0, with shape formulas by Inigo Quilez under MIT; its `LICENSE`, `NOTICE` and `THIRD_PARTY_NOTICES.md` are kept in the install | draws the materials and shapes of FormMaterials; its source is downloaded from GitHub into the Form apps' shared cache folder only when the person presses Download FormMaterials, compared with a pinned SHA-256 over the files kept, and run as a separate process. Its Blender worker (GPL-3.0-or-later) and its game-engine asset files are left out and never written to disk. FormShot's own code for it, and the 2,978 presets in `backend/app/form_presets/`, copy nothing from Patina: the presets are recipes written for the Form apps (Apache-2.0) in Patina's recipe language. A preset a person makes from one of Patina's own 22 names it and its licence in its first lines |
| uv 0.11.32 by Astral, with the CPython 3.13 it sets up for Patina (python-build-standalone) | uv: Apache-2.0 OR MIT; CPython: PSF-2.0 | part of the same download; uv is compared with a pinned SHA-256 and checks CPython itself |
| Patina's Python packages: numpy, scipy, pillow, wgpu (with wgpu-native), rendercanvas, xatlas, pydantic, pydantic-core, annotated-types, typing-extensions, typing-inspection, cffi, pycparser | BSD-3-Clause (numpy, scipy, pycparser), MIT-CMU (pillow), BSD-2-Clause (wgpu, rendercanvas), PSF-2.0 (typing-extensions), MIT-0 (cffi), MIT (the others); each package's licence file is installed with it | part of the same download, from PyPI, checked by uv against the hashes in Patina's `uv.lock`; Remove FormMaterials deletes all of it |
| Intel Open Image Denoise 2.5.1 (the upstream release archives of RenderKit/oidn, unchanged) with oneTBB | Apache-2.0 (OIDN and oneTBB); its third-party notices list PyTorch (BSD-3-Clause), pytorch-msssim (MIT), CUTLASS (BSD-3-Clause), Catch2 (BSL-1.0, tests only) and oneTBB's own BSD and MIT notices | the optional denoiser; downloaded into the user cache only when the person asks (the Final Render window or `./formshot oidn fetch`), every archive and unpacked file checked against SHA-256 pins carried in `backend/app/routers/denoise.py`; the three licence files (`LICENSE.txt`, `third-party-programs.txt`, `third-party-programs-oneTBB.txt`) are unpacked beside the libraries; loaded at run time, never linked or shipped |

## ffmpeg

FormShot encodes movies (MP4, WebM, MOV, GIF) from rendered frames by running ffmpeg as a separate program. ffmpeg is never linked into FormShot and is not shipped in its installer. The engine runs the program named by `FORMSHOT_FFMPEG`, else the Form family's build in the shared install folder (`formcut-binaries/ffmpeg-<release>` in the user data folder), else `ffmpeg` on the PATH; it never downloads anything.

| Program | License | Notes |
| --- | --- | --- |
| FFmpeg 7.1.5, the Form family's build (release `ffmpeg-7.1.5-2` of nodemode-dev/formai-binaries), with libvpx 1.17.0 and libopus 1.6.1 built in, and libva and libdrm (Linux) beside it | FFmpeg: LGPL-2.1-or-later (configured with `--disable-gpl --disable-nonfree`, no libx264 or libx265); libvpx and libopus: BSD-3-Clause; libva, libdrm, nv-codec-headers and AMF: MIT | downloaded by the service only when the person asks (`POST /api/video/ffmpeg/fetch`), every file checked against the SHA-256 pins carried in `backend/app/ffmpeg_fetch.py` before anything is installed; the shared libraries sit beside the program and can be replaced, as the LGPL requires. The exact source (`ffmpeg-7.1.5.tar.xz`, libvpx and libopus) is published with that release, and `LGPL-2.1.txt` and `THIRD-PARTY-NOTICES.txt` are installed beside the program |
| an ffmpeg the person installed | the licence it was built under (an ffmpeg built with `--enable-gpl` is GPL) | used when found; `video.ffmpeg` reports whether it is a GPL build. FormShot only runs it and never redistributes it |

## Data in the material library

The presets in `assets/library/` are our own work under Apache-2.0. Their numbers come from these sources, cited in each preset's `source` field and in `assets/library/README.md`:

| Source | License | Used for |
| --- | --- | --- |
| refractiveindex.info database, M. N. Polyanskiy, Sci. Data 11, 94 (2024), commit e6d15e364f70de1cad8a96a20f75689f2fba8b21 | CC0 1.0 | optical constants of metals, alloys, glasses, polymers, liquids and crystals; each preset also cites the original measurement paper (for example K. M. McPeak et al., ACS Photonics 2, 326 (2015) for gold, silver, copper and aluminium) |
| CIE 1931 colour matching functions and illuminant D65, as tabulated in colour-science | CIE standard data; colour-science is BSD-3-Clause | spectra to colours at build time; nothing stored |
| USDA AMS Sucrose Conversion Table (Appendix XV) | US government work | refractive index of sugar solutions |
| MFA Boston CAMEO gemstone table, GIA Gem Encyclopedia, LibreTexts Gemology, orders of magnitude of luminance | facts cited, no text or tables copied | gem indices and dispersion, lamp and display luminance |

## Demo projects

The five projects in `assets/demos/` ship with the app and open from Home. Three are made from models in the Khronos Group's glTF Sample Assets; `assets/demos/README.md` says what was changed in each.

| Work | License | Where |
| --- | --- | --- |
| "A Beautiful Game", the MaterialX Project, ASWF (2020), converted to glTF by Ed Mackey (2022); textures reduced to 1024 px | CC BY 4.0 | `assets/demos/chess/` |
| "Materials Variants Shoe", Shopify (2021); textures reduced to 1024 px | CC BY 4.0 | `assets/demos/shoe/` |
| "Toy Car", Guido Odendahl and Eric Chadwick (2020) | CC0 1.0 | `assets/demos/toycar/` |
| Headphones and racing helmet, original models (nodemode-ai) | Apache-2.0, our own work | `assets/demos/headphones/`, `assets/demos/helmet/` |

## Published data and specifications used by the engine

| Source | License or status | Used for |
| --- | --- | --- |
| Hosek-Wilkie sky model 1.4a (`HosekWilkie_SkylightModel_C_Source.1.4a.zip`, SHA-256 743e81a7fcbed06408490a303dcf1315083d7988a11fc69608e66f6e5417f9de) | BSD-3-Clause, see above | the physical sky's coefficient tables, solar radiance and the Neckel and Labs limb darkening coefficients shipped with it |
| CIE 1931 2 degree observer as the multi-lobe Gaussian fit of Wyman, Sloan and Shirley (JCGT 2(2), 2013) | formulas from a paper; no CIE table is in the repository | integrating the sky's spectrum to colour |
| IUPAC 2004 ozone absorption cross sections (Atkinson et al., ACP 4, 1461), from the MPI-Mainz UV/VIS Spectral Atlas file `O3_IUPAC(2004)_298K_410-700nm(rec).txt` | ten measured constants typed into `hosek.rs`; facts cited | the blue twilight sky |
| AMS Glossary of Meteorology (civil and nautical twilight illuminance) | facts cited | the twilight fade's anchors |
| ACES specification S-2014-004 (the AP1 primaries and the XYZ to AP1 matrix) and the ACES 1.3 CTL | A.M.P.A.S. licence for the CTL, see above | the working colour space and the ACES display transform |
| Khronos PBR Neutral tone mapper specification (KhronosGroup/ToneMapping) | specification followed, unchanged from earlier versions; licence not re-read for this list | the default display transform |
| OpenColorIO configuration format version 2 (the Academy Software Foundation's OpenColorIO) | format implemented from its documentation and published configs; no OpenColorIO code or configs are in the repository | `fsh-ocio` |
| MurmurHash3 x86_32 (Austin Appleby) and the Cryptomatte specification (Psyop) | algorithm and format followed; no code copied | Cryptomatte ids and EXR attributes |
| IES LM-63 photometric file format (1986 to 2019 editions) | format followed; the luminaire files used to check the reader (three.js examples) stay outside the repository | `fsh_io::ies` |

## Spectral rendering data: colour-science

The CIE 1931 2 degree colour-matching functions (360 to 830 nm at 1 nm) and the CIE daylight basis S0, S1 and S2 (360 to 830 nm at 5 nm) that spectral rendering ships in `native/crates/fsh-render-cpu/src/spectral/cie.rs` were converted, values unchanged, from colour-science (`colour/colorimetry/datasets/cmfs.py`, "CIE 1931 2 Degree Standard Observer", and `colour/colorimetry/datasets/illuminants/sds_d_illuminant_series.py`, github.com/colour-science/colour, branch develop). They were compared with the CIE's own table (CIE 018:2019 table 6), which was not copied. colour-science is distributed under the BSD-3-Clause licence, reproduced here from the package's `LICENSE` file:

```text
Copyright 2013 Colour Developers

Redistribution and use in source and binary forms, with or without modification, are permitted provided that the following conditions are met:

1. Redistributions of source code must retain the above copyright notice, this list of conditions and the following disclaimer.

2. Redistributions in binary form must reproduce the above copyright notice, this list of conditions and the following disclaimer in the documentation and/or other materials provided with the distribution.

3. Neither the name of the copyright holder nor the names of its contributors may be used to endorse or promote products derived from this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS “AS IS” AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE
```

## Trademarks

glTF is a trademark of the Khronos Group Inc. FBX is a trademark of Autodesk, Inc. Other names are the property of their owners. They are used only to describe compatibility and file formats; FormShot is not affiliated with or endorsed by them. FormShot's features carry its own names, and no other product's artwork, presets, materials or code are included.
