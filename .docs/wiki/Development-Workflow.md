# Development Workflow

How changes to FormShot are made, checked and merged. The branch model, commit format and release tagging are in `.docs/BRANCHING.md`; the release steps are on [Releasing](Releasing).

## Before a change

1. Read `CLAUDE.md` (the repository's layout laws) and route through `.claude/skills/formshot-harness/SKILL.md`, which maps the subsystems and loads the right specialist sub-skill.
2. Read the HASHOUT log of the side you will touch: `native/HASHOUT_LOG.md`, `backend/HASHOUT_LOG.md`, `frontend/HASHOUT_LOG.md`, `setup/HASHOUT_LOG.md`, `src-tauri/HASHOUT_LOG.md`, `android/HASHOUT_LOG.md`, `plugins/HASHOUT_LOG.md` or `integrations/blender/HASHOUT_LOG.md`. Each opens with an org-navi-map of its files.
3. Read the subsystem's page on this wiki and its `docs/` page.

Planning documents (DEV_PLAN, BUILD_NOTES, TEST_PLAN, REFERENCE_STUDY and the root HASHOUT_LOG) ship in the planning sidecar zip, not in this tree.

## Conventions

- **Surgical edits.** Change one named region at a time, by hand. No regenerating working files, no patches, no unrelated formatting sweeps. Files that a script owns (`python/formshot/commands.md`, the rendering skill's tool reference and guide pages, `agents/manifest.json`) are written only by `./formshot agents sync`.
- **No comments in code.** Keep code comments to a minimum; the reasons go in the side's HASHOUT_LOG.md, anchored by file and symbol, with removed code quoted in full.
- **One command catalogue.** A new engine command is declared only in `native/crates/fsh-commands`. The CPU tracer is the specification; the GPU must match it within 0.005 mean absolute difference at equal samples.
- **The shared dock.** `frontend/src/dock/` is copied byte for byte from the family; adapt in `frontend/src/shell/dock-adapter.ts`, never edit the module.
- **Strings.** A new interface string lands in every table under `frontend/src/i18n/` in the same change (`./formshot i18n extract`, then `./formshot i18n check`).
- **Versions** are written `vX.Y.Z` with dots, in tags, archive names and prose.
- **Commits** are in Conventional Commits form with the version in the summary, and carry no attribution trailers. nodemode-ai's own work is authored and committed by `nodemode-ai <mackin@nodemode.ai>`; a contributor, and any chat or agent working for one, commits under the contributor's own name and GitHub email, and nobody else's commits are re-authored, re-signed, squashed or rebased.
- **Characters.** No emoji and no em dash in any tracked text; CI fails on either.
- **Tests** exist only where the owner asked for them: `backend/tests/` and the three engine integration tests `native/crates/fsh-accel/tests/bvh.rs`, `native/crates/fsh-farm/tests/wire.rs` and `native/crates/fsh-commands/tests/engine_contract.rs`. Do not add a test suite without the owner asking. A change to MCP tools, consent, agent folders, the farm wire, the BVH, undo or the catalogue's hints runs these tests before hand-back.

## The checks CI runs

`.github/workflows/ci.yml` runs on pushes to `main` and `compile_v*`, on pull requests and by hand. Its jobs:

| Job | What it runs |
|---|---|
| `frontend` | `npm ci`, `npm audit --audit-level=low`, `npm run typecheck`, `npm run build` in `frontend/` |
| `engine` | `./formshot engine check` (cargo check and clippy over `native/`) |
| `tests` | builds `fsh-cli`, `cargo test --release --locked --tests -p fsh-accel -p fsh-farm -p fsh-commands`, `formshot-engine selftest` on software Vulkan and GL, `python3 -I setup/agents.py check`, then `pytest` in `backend/tests` against the built engine |
| `backend` | installs `backend/requirements.txt`, compiles `backend/app` and imports `app.main` |
| `desktop-shell` | builds the window, then `cargo check --locked` and `cargo clippy --locked -- -D warnings` in `src-tauri/` |
| `scripts` | `bash -n` over the launcher and every shell script, `py_compile` over `setup/*.py`, `python3 -I setup/i18n.py check`, and the em dash and emoji scan over every tracked file |

`.github/workflows/wiki.yml` publishes `.docs/wiki/` to the GitHub wiki after a merge to `main` that touches it.

## Local equivalents

```bash
./formshot doctor            # toolchain, installs and ports
./formshot engine check      # cargo check and clippy
./formshot i18n check        # every language table against its string list
./formshot agents check      # generated agent files, skills and MCP configs in step
./formshot notices --check   # THIRD-PARTY-NOTICES.txt is current
(cd frontend && npm run build)
```

## Pull requests

Branch from `main` (feat/, fix/, docs/ or chore/ and a topic), push, and open the pull request with `fpush`, which signs the commits and merges with a merge commit once the checks pass. Never squash. The owner does all pushing.

## Related

[Releasing](Releasing) · [Troubleshooting](Troubleshooting) · [Architecture](Architecture)
