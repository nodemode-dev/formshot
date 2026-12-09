# Branching and releases

- `main` is always releasable. Work happens on `feat/[topic]`, `fix/[topic]`, `docs/[topic]` or `chore/[topic]` and merges back with a merge commit.
- Commits follow Conventional Commits with the version in the summary, for example `feat(engine): cpu path tracer (0.2.0)`, authored as `nodemode-ai <mackin@nodemode.ai>`, with no attribution lines.
- Versions are `v*.*.*` with dots and follow real commits and phases (the plan's turns: 0.1.0 and 0.2.0, then 0.3.0 and 0.4.0, up to 0.13.0 and 0.14.0). They are bumped together in: `VERSION`, `frontend/package.json`, `frontend/package-lock.json` (two fields), `frontend/src/version.ts`, `backend/app/__init__.py`, every `native/crates/*/Cargo.toml` and `native/Cargo.lock`, `src-tauri/Cargo.toml`, `src-tauri/Cargo.lock`, `src-tauri/tauri.conf.json`, the README version badge, and a new `CHANGELOG.md` section. The bump commit is the last commit of a release.
- The repository is private until the owner releases it, and the owner does all pushing.
- Releases are built by FormCompiler (`nodemode-dev/formcompiler`), not here. After the version bump lands on `main`, a maintainer pushes a branch `compile_vX.Y.Z` cut from that commit, and FormCompiler builds the macOS, Windows and Linux bundles, drafts `formshot-vX.Y.Z` on its own release page and publishes the update feed the app reads at `https://dl.formai.studio/formshot/updates/latest.json`. Releases so far: 0.15.1, 0.15.2, 0.16.0 and 0.16.1, each tagged `vX.Y.Z` here.
- The wiki is edited only in `.docs/wiki`.
