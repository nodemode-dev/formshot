# Agents and MCP

FormShot is driven by agents through one MCP server that exposes the engine's command catalogue, the same commands the window runs. This page covers the server, its transports and profiles, the agent dock inside the window, the agent skills, and how each supported client connects. Scripts, plugins, the console and live links are on [Agents and Scripting](Agents-and-Scripting); the user-facing description is `docs/MCP.md` and `docs/HEADLESS.md`.

## Layout

| Path | What lives there |
|---|---|
| `backend/app/routers/mcp.py` | The MCP endpoint: `POST /mcp` on the service (127.0.0.1:8300), JSON-RPC over HTTP |
| `backend/app/mcptools/curated.py` | The curated `formshot_*` tools (scene, materials, library, studio and camera, look, render, export, batch, `formshot_run`, `formshot_guide`) |
| `backend/app/mcptools/profiles.py` | The `full`, `standard` and `restricted` profiles and the tool hints |
| `backend/app/mcptools/places.py` | The folders an outside agent may read and write |
| `backend/app/agent/consent.py` | The yes or no prompt in the window for an outside agent's first change |
| `backend/app/agent/` | The dock's programs: terminals, Claude Code, Chat, providers, the external agents |
| `mcp/server.py` | The stdio bridge behind `./formshot run mcp` |
| `backend/engine_mcp.py` | The packaged service's own answers when no window is open |
| `frontend/src/dock/` | The agent dock module (shared with the family; its engine contract is `frontend/src/dock/CONTRACT.md`) |
| `setup/agents.py` | `./formshot agents sync`, `check` and `install` |
| `.claude/skills/formshot-rendering/`, `.claude/skills/formshot-harness/` | The agent skills; `.agents/skills/formshot-rendering/` is the mirror for Codex and other clients |
| `agents/manifest.json` | The family agent manifest: tools, skills, dock tabs |
| `.mcp.json`, `.codex/config.toml`, `.cursor/mcp.json`, `.claude-plugin/plugin.json` | The project-level client configurations |

## How it works

**Transports.** The service answers MCP on `POST /mcp`. Clients that start a program use `./formshot run mcp` (`formshot.bat run mcp` on Windows; `mcp` alone works too): it reads JSON-RPC on stdin and forwards it to `/mcp`. It refuses any service address that is not 127.0.0.1, localhost or ::1. When no service answers, it starts `./formshot serve --headless` for the first tool call and stops it when the client goes away; a service already running with its window is used as it is. The installed app's service, `formshot-engine-backend run mcp`, lists its tools with no window open and opens FormShot for the first tool call. `run mcp --check` prints the name, version and number of tools and ends.

**Profiles.** An outside agent gets the `standard` profile unless it asks for another with `FORMSHOT_MCP_PROFILE` (sent as the `x-formshot-mcp-profile` header) or the setting `agents.mcp_profile` says otherwise. `standard` is the curated `formshot_*` tools plus every read-only command; `full` adds every catalogue command as a tool under its dotted name; `restricted` removes the tools that let the caller choose file paths. At 0.24.0 the MCP tools/list call answered 93 tools on the default profile. Every tool carries the four MCP hints (`readOnlyHint`, `destructiveHint`, `idempotentHint`, `openWorldHint`). An agent should call `formshot_guide` first.

**Consent.** Reading runs without asking. The first change from an outside agent asks for a yes in the FormShot window. A headless service has no window, so the setting `agents.headless` decides (`allow` by default, or `refuse`), and agents are kept to the projects folder, `~/.formshot/agent-output`, the temporary folder, the library and the folders in `FORMSHOT_AGENT_PATHS`. Blocked in Preferences refuses every outside agent.

**The dock.** Cmd or Ctrl+J opens the dock with tabs for Chat, a terminal, Claude Code, Codex, OpenCode, Grok Build, Cursor, Antigravity and Ollama (the list in `setup/agents.py`, `DOCK`). Each tab runs the program installed on the computer with a token of its own that ends when the tab closes. A program that is not installed shows its install line and an Install button. Chat answers through Claude Code or a provider from Preferences > Agents > Providers (OpenCode, OpenCode Go, Anthropic, OpenAI, xAI, Google, OpenRouter, Ollama, LM Studio or an OpenAI-compatible address); keys are kept in the system's password store or an encrypted file.

## Connecting a client

Inside this repository the project files already wire FormShot: `.mcp.json` for Claude Code and Grok Build, `.codex/config.toml` for Codex and `.cursor/mcp.json` for Cursor. To use FormShot from any folder, run `./formshot agents install` (`--dry-run` first to see what changes). It registers:

| Client | Where |
|---|---|
| Claude Code | `claude mcp add --scope user formshot`, and copies the rendering skill to `~/.claude/skills/` |
| Codex | appends `[mcp_servers.formshot]` to `~/.codex/config.toml` (the old file kept as `.toml.bak`) |
| OpenCode | `~/.config/opencode/opencode.json` (under `$XDG_CONFIG_HOME` when set) |
| Cursor | `~/.cursor/mcp.json` |
| Antigravity | `~/.gemini/config/mcp_config.json` |
| Grok Build | `[mcp_servers.formshot]` in `~/.grok/config.toml` (`$GROK_HOME/config.toml` when set) |

`./formshot agents install grok` (or any other client name) registers one client only. `.claude-plugin/plugin.json` packages the server and the rendering skill as a Claude Code plugin.

## The contract

1. A new agent capability is a catalogue command or a curated tool in `backend/app/mcptools/curated.py` that calls catalogue commands; it declares all four hints, or the module refuses to load.
2. After changing commands or the guide, run `./formshot agents sync` and commit what it writes; CI runs `python3 -I setup/agents.py check` and fails on drift.
3. Never accept an agent token on the dock's own routes: the dock is the person's (clause 1 of `frontend/src/dock/CONTRACT.md`).
4. Paths an agent may touch go through `backend/app/mcptools/places.py`.

## Gotchas

- With no window open and `agents.headless` set to `refuse`, every change is refused; the agent sees the reason, not a hang.
- The stdio bridge waits up to 90 seconds for a headless service to start (`START_WAIT` in `mcp/server.py`), so clients are configured with a 90 second startup timeout.
- On Android, Claude Code, Codex, OpenCode and Grok Build run in Termux only; see [Android](Android).
- Not run here: a live Grok Build, Cursor or Antigravity session, Windows and macOS.

## Related

[Architecture](Architecture) · [Agents and Scripting](Agents-and-Scripting) · [Android](Android)
