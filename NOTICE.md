# Third-party notices

FormShot is licensed under the Apache License 2.0 (see `LICENSE`). Copyright 2026 NodeAgentc, Inc.

This file is the human list: what each component is and why it is there. `THIRD-PARTY-NOTICES.txt` lists every package that ships with its version and licence; `./formshot notices` replaces it with the full licence texts (copyright lines, conditions and disclaimers) from the installed Python packages, `frontend/package-lock.json`, `native/Cargo.lock`, `src-tauri/Cargo.lock` and the cargo registry, and `./formshot notices --check` checks it covers what ships. It ships in every installer beside this file, is frozen into the service, and is shown in Preferences under About.

FormShot 0.5.0 is unreleased. Licences marked "to confirm" below were not read from package metadata on the machine that wrote this file, and are confirmed when the lock files are complete and `./formshot notices` runs.

## Included in this repository

| Work | License | Where |
| --- | --- | --- |
| formvis shared agent dock 2.2.1 (nodemode-ai), copied unchanged | Apache-2.0 | `frontend/src/dock/` |
| formsurface service modules: agent bus, terminals, Claude Code, Codex, Cursor and Antigravity tabs, Chat, events, commands, external editor, local guard, window key, startup, project library, PyInstaller entry (nodemode-ai) | Apache-2.0 | `backend/app/agent/`, `backend/app/{local_guard,window_key,startup,project_library}.py`, `backend/formshot_engine.py` (adapted; `agent_lookup.py` unchanged) |
| formsculpt engine bridge pattern and HTTP MCP endpoint design (nodemode-ai) | Apache-2.0 | `backend/app/engine.py`, `backend/app/routers/mcp.py` (adapted) |
| formsculpt launcher, setup scripts, doctor and build_app; formfabric i18n check; formsurface MCP stdio bridge (nodemode-ai) | Apache-2.0 | `formshot`, `formshot.bat`, `build_app`, `setup/`, `mcp/` (adapted) |
| formsurface and formsculpt desktop shell (nodemode-ai) | Apache-2.0 | `src-tauri/src/` (adapted) |
| Form family window shell: tokens, themes, registry, menus, palette, toast, dialog, Home, Preferences, Chat pane and macOS menu (nodemode-ai) | Apache-2.0 | `frontend/src/shell/`, `frontend/src/styles/`, `frontend/index.html` (adapted) |
| NodeMode design system tokens | MIT | `frontend/src/styles/tokens.css` (values) |

## Distributed with the app

| Package | License | Notes |
| --- | --- | --- |
| Inter, JetBrains Mono (fontsource 5.3.0) | OFL-1.1 | bundled fonts |
| @tauri-apps/api 2.12.5 | Apache-2.0 OR MIT | the window's bridge to the desktop shell (menus, dialogs) |
| @xterm/xterm 6.0.0, @xterm/addon-fit 0.11.0 | MIT | the terminal in the agent dock |
| Tauri 2 crates and plugins (tauri, tauri-build, tauri-plugin-shell, -dialog, -updater, -single-instance) | MIT OR Apache-2.0 (to confirm) | desktop shell |
| regex, serde, serde_json | MIT OR Apache-2.0 (serde and serde_json read from the registry; regex to confirm) | shell and engine |
| windows-sys (Windows), objc2, objc2-app-kit, objc2-foundation (macOS) | to confirm | desktop shell platform calls |
| rayon 1.12.0 and rayon-core 1.13.0 | MIT OR Apache-2.0 | parallel BVH builds and render tiles |
| crossbeam-deque, crossbeam-epoch, crossbeam-utils, either | MIT OR Apache-2.0 | pulled in by rayon |
| itoa, zmij, memchr | MIT OR Apache-2.0; MIT; Unlicense OR MIT (used under MIT) | pulled in by serde_json |
| serde_core, serde_derive, proc-macro2, quote, syn, unicode-ident | MIT OR Apache-2.0; unicode-ident (MIT OR Apache-2.0) AND Unicode-3.0 | serde's derive, compiled at build time |
| FastAPI 0.143.0, Starlette 1.10.0, uvicorn 0.54.0, websockets 17.2 | MIT (FastAPI), BSD-3-Clause (Starlette, uvicorn, websockets) | the service |
| ptyprocess 0.7.0 (Unix), pywinpty 3.0.5 (Windows) | ISC; MIT (to confirm) | terminal sessions in the service |
| Other Python packages frozen into the service | MIT: annotated-doc, annotated-types, anyio, h11, pydantic, pydantic-core, typing-inspection; BSD-3-Clause: click, idna; Apache-2.0: opentelemetry-api; PSF-2.0: typing-extensions and the CPython runtime | read from the installed metadata of `backend/requirements.txt`, 2026-12-02 |
| PyInstaller 6.16.0 bootloader | GPL-2.0-or-later with the Bootloader Exception (to confirm) | starts the frozen service; the exception allows it in programs under any licence, and the rest of PyInstaller is a build tool |
| Rust standard library | MIT OR Apache-2.0 | compiled into the engine, its Python module, the browser engine and the desktop shell |

## Build tools, not shipped

| Package | License | Notes |
| --- | --- | --- |
| Vite 8.3.5 with rolldown, postcss and lightningcss | MIT; lightningcss MPL-2.0 | builds the window; lightningcss is used unmodified at build time and none of it is in the app |
| TypeScript 7.0.2 | Apache-2.0 | type check |
| @tauri-apps/cli 2.12.5 | Apache-2.0 OR MIT | desktop builds |

## Trademarks

glTF is a trademark of the Khronos Group Inc. Other names are the property of their owners. They are used only to describe compatibility and file formats; FormShot is not affiliated with or endorsed by them. FormShot's features carry its own names, and no other product's artwork, presets, materials or code are included.
