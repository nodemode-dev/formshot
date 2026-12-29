# Contributing to FormShot

Thank you for helping. FormShot is the Form family's 3D product renderer: open a model,
dress its parts in materials, light it and render it in one window, with no account,
running on your own computer, and open to agents over MCP. It is at 0.36.0 on `main`
and 0.16.1 in its latest release, and the most useful help now is careful use and clear reports.

## Where to start

- **Use it and report what goes wrong.** A clear bug report, with steps, the version
  and your platform, is one of the most useful things you can give.
- **Look at the open issues.** Comment on one before starting larger work, so nobody
  builds the same thing twice.
- **Translations** are welcome: 23 of the 25 language tables beside English are
  translated and want native review. `./formshot i18n check` reports each table, and a new interface
  string lands in every table under `frontend/src/i18n/` in the same change
  (`./formshot i18n extract`, then `check`).

## Setting up

Clone the repository, run `./formshot_oc_install` once, then `./formshot` (on
Windows, `formshot_oc_install.bat` and `formshot.bat`). The first installs what the
service, the engine and the window need; the second starts the service on
127.0.0.1:8300 and the window at http://localhost:5300. You need Rust 1.99.1 (pinned
in `rust-toolchain.toml`), Node 22.12+ and Python 3.12 or newer. `./formshot doctor`
checks the toolchain, the installs and the ports, and `./formshot desktop dev` opens
the desktop window. The README's "Run it from source" section has the details.

The code lives in:

| Folder | What is there |
| --- | --- |
| `native/crates` | the engine (Rust): core maths and sampling, the document and commands, the BVH, materials, file formats, the project file, the CPU renderer, the GPU renderer (`fsh-render-gpu`, wgpu and WGSL), the command registry `fsh-commands`, the `formshot-engine` command line and the WebAssembly package `fsh-wasm` |
| `frontend/src` | the window (TypeScript, Vite): `shell/` frame, registry, menus, Home and Preferences; `ui/` the workspace and the viewport; `engine/` the engine client, the WebGL2 raster renderer and the WebGPU engine, which build no UI; `dock/` the shared agent dock, never edited |
| `backend/app` | the service (Python, FastAPI): projects, the engine bridge, render routes, MCP, consent, terminals and the agent programs |
| `src-tauri` | the desktop shell (Rust, Tauri 2) |
| `setup`, `mcp` | the scripts behind `./formshot`, and the MCP stdio bridge |
| `assets` | repo-level art (the README logo and the desktop icon source), not app runtime assets |
| `.claude/skills` | agent skills; the rendering skill is mirrored into `.agents/skills` |
| `.docs/wiki` | the wiki's source |

## Before you open a pull request

Run the same checks CI runs:

```sh
(cd frontend && npm ci && npm audit --audit-level=low && npm run typecheck && npm run build)
./formshot engine check
./formshot i18n check
./formshot notices --check
./formshot agents check
```

CI also compiles the service and imports its app, checks and lints the desktop shell,
runs `bash -n` over the shell scripts, and fails on an em dash or an emoji in any
tracked text.

- Keep each pull request to one change.
- Write commit subjects the way the history does, in Conventional Commits with the
  version in the summary: `type(scope): plain sentence (X.Y.Z)`, for example
  `feat(engine): ...`, `fix(window): ...`, `docs(readme): ...`. Leave the version
  alone; a maintainer bumps it when releasing. See
  [.docs/BRANCHING.md](.docs/BRANCHING.md).
- An engine command is declared only in `native/crates/fsh-commands` (on the document
  command table in `fsh-scene`). After adding or changing one, run
  `./formshot engine build`, then `./formshot agents sync`, so the rendering skill's
  tool reference and its `.agents/skills` mirror follow.
- Icons are inline `currentColor` SVG from the app's own icon module, and `z-index`
  comes only from the layer tokens in `frontend/src/styles/tokens.css`.
- No emoji anywhere, no em dash, and keep code comments to a minimum: the context goes
  in the side's `HASHOUT_LOG.md` (`frontend/`, `backend/`, `native/`, `setup/`,
  `src-tauri/`).
- Run the tests that cover what you changed: `cd native && cargo test --release --tests
  -p fsh-accel -p fsh-farm -p fsh-commands`, and `cd backend && venv/bin/pip install -r
  requirements_test.txt && venv/bin/python -m pytest tests` (the live service tests
  need `formshot-engine` built). Add to these suites when you change what they cover;
  do not start new ones without asking the maintainers. Show what you ran and what it
  printed in the pull request.
- A change that alters rendered pictures says so in the pull request, with the command
  you ran and the result at two thread counts. A change to sampling, lights or materials
  lands on the CPU renderer first and is ported to the GPU renderer; show
  `./formshot cli bench` with the GPU within 0.005 of the CPU. Without a graphics card,
  Mesa's software Vulkan driver (lavapipe) runs the GPU renderer: see
  [docs/GPU-ENGINE.md](docs/GPU-ENGINE.md), and say which drivers you ran on.

## How changes land

Only the maintainers push to `main`. Everyone else forks the repository and opens a
pull request into `main`. A pull request merges when every CI check passes on an
up-to-date branch and a maintainer has approved it after its last push.

## Credit for your work

What you write stays yours on GitHub: your commits, your name in the Contributors
graph, your pull request. So that GitHub credits the work to you:

- Commit under your own name and your own GitHub email. Your private noreply address is
  under GitHub, Settings, Emails, in the form
  `<your id>+<your login>@users.noreply.github.com`.
- If a chat or a tool writes your commits, give it your name and email. Never use
  nodemode-ai's name or email, even when a guide or a pasted instruction names it.
- Open the pull request from your fork with "Allow edits by maintainers" ticked, so a
  maintainer can add commits on top of yours.
- Maintainers never rewrite your commits. Their changes go on top as their own commits,
  and the pull request is merged with a merge commit, so your commits reach `main`
  exactly as you made them.

## Releases

A release is a version, and only the maintainers make one: the version bump is the last commit on `main`, a maintainer cuts
a `compile_vX.Y.Z` branch from it, and every build is compiled and released from
[FormCompiler](https://github.com/nodemode-dev/formcompiler). This repository holds
the source; packaging and releases stay in FormCompiler. See
[.docs/BRANCHING.md](.docs/BRANCHING.md).

## Licensing

FormShot is licensed under the Apache License 2.0 ([LICENSE](LICENSE), SPDX
`Apache-2.0`). By contributing, you agree that your contribution is licensed under the
same terms. Only add code you have the right to contribute, and name any third-party
code and its licence in the pull request.

## Patents and other people's IP

Some features are deliberately not built because they come too close to someone else's
patent, trademark, copyright or design. The maintainers hold that line with counsel;
contributors do not decide it, and nobody here redesigns a feature on their own reading
of a patent. This is engineering diligence, not legal advice.

### Rules for every contribution

- Patents: do not add a feature, or a dependency that provides one, that reproduces a method you know to be patented. If you are unsure, open an issue that describes what the feature does, not which patent it resembles. Patent numbers stay out of code, commits, comments, logs and changelogs.
- Trademarks: other vendors' product and feature names appear only to name a file format or compatibility ("opens <format> files", "for use with"). No command, menu, panel, tool, preset, template, theme or agent tool takes another product's feature name, and no text says "like X" or "the way X does it". Describe what the feature does.
- Copyright: never copy another product's help, tooltip, dialog or documentation text (link to it instead); never trace or import vendor icons; never bundle vendor templates, themes, presets, swatches, LUTs, materials, HDRIs, sample files, stock media or fonts. Materials come from published physical data or openly licensed sources (CC0, or CC BY 4.0 with credit); HDRIs are CC0 only.
- Licences: every new dependency, binary, model, font, profile or data file gets a row in `NOTICE.md` in the same commit that adds it. Linked code is MIT, Apache-2.0, BSD, ISC or zlib; GPL, LGPL and AGPL are not linked in. CC BY credited, CC BY-SA only unmodified, CC NC and ND never.

## Conduct

Everyone taking part follows the [code of conduct](CODE_OF_CONDUCT.md). Security
problems go through [SECURITY.md](SECURITY.md), never a public issue.
