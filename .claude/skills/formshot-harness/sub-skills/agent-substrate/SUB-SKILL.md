---
name: agent-substrate
description: "Changes how agents, scripts and plugins reach formshot: the /mcp JSON-RPC endpoint and its profiles (full, standard, restricted) with the curated formshot_* tools in backend/app/mcptools, the stdio bridge (mcp/server.py, setup/mcp_stdio.py, ./formshot mcp), consent (ask, allowed, blocked, agents.headless) and agent/paths.py for a headless service, tab tokens, /api/agent, the scripting channel (backend/app/scripting), the Python client (python/formshot, ./formshot script), plugins as processes (backend/app/plugins, plugins/), live links and the Blender add-on, the agent guide sync, the project MCP configs, agents sync, and the shared agent dock. Load for any agent-facing change."
---

# Agent Substrate

## Purpose

Own every path by which an agent, a script, a plugin or another program reads or changes a FormShot scene. Hands back a change that keeps the person in charge: no outside agent changes the scene without a yes in the window (or, in a headless service, without the person's `agents.headless` setting and the allowed folders), and no plugin with code runs without a yes.

## Preconditions

State at 0.13.0, all in the tree and documented in `docs/HEADLESS.md`, `MCP.md`, `SCRIPTING.md`, `PYTHON.md`, `PLUGINS.md`, `LIVE-LINK.md` and `CLI.md`:

- `/mcp` (`backend/app/routers/mcp.py`) serves three profiles from `backend/app/mcptools/` (`profiles.py`): `full` (every catalogue command as a dotted tool, plus the curated tools), `standard` (the default for outside agents: the 29 curated `formshot_*` tools of `curated.py` and `patina.py` and every read-only command; changing commands go through `formshot_run`, `formshot_batch` and the specific tools) and `restricted` (no caller-chosen paths). The profile comes from the header `x-formshot-mcp-profile`, `?profile=`, an agent tab (full) or the setting `agents.mcp_profile`; an unknown name is a 400.
- A headless service (`./formshot serve --headless`, started by `./formshot mcp` when none answers) has no window to ask. `backend/app/agent/consent.py` applies `blocked` first, then `agents.headless` (`allow` by default, or `refuse` for read-only), and `backend/app/agent/paths.py` keeps every path inside the projects folder, `~/.formshot/agent-output`, the temporary folder, the library and `FORMSHOT_AGENT_PATHS`, filling a missing target with a file in the agent output folder. A service with a window keeps the old rules exactly.
- The scripting channel (`backend/app/scripting/`) listens on a free 127.0.0.1 port and writes `~/.formshot/scripting.json` (0700 folder, 0600 file, token; `FORMSHOT_HOME` replaces the home folder). Ops: hello, catalogue, command, batch, guide, events and `link.*`. Holding the token is consent; `blocked` still refuses; `scripting.enabled` and `FORMSHOT_SCRIPTING=0` turn it off. Changes publish `agent.traffic`.
- The Python client and `./formshot script` (`python/formshot/client.py`, `setup/script.py`) use the standard library only. `python/formshot/commands.md` is generated.
- Plugins (`backend/app/plugins/`, `python/formshot/plugin.py` and `plugin_host.py`) are folders with `plugin.json`, start disabled, ask in the window before code runs, run one process each with the channel's port and token in the environment, and keep their data in `~/.formshot/plugin-data/` under their id. Five examples and a template are in `plugins/`.
- Live links: the `link.*` engine commands (`ext/link.rs`), the Blender add-on (`integrations/blender/formshot_link/`) and Keep in sync (`backend/app/handoff_watch.py`).
- The guide: `help.guide` with pages in `native/crates/fsh-commands/src/ext/guide/`, copied by `setup/agents_guide.py` into `.claude/skills/formshot-rendering/references/guide/`.
- The dock is the family's shared module 2.4.2 (the family's agent list, Install buttons, Claude Code as the first tab), copied whole with its manifest; 2.4.2 was made in FormPDF and FormVis still has to take it.

The render farm (0.14.0) reaches agents as the `farm.*` commands: `farm.workers` and `farm.status` are read only, the rest ask like any change, `folder` and `path` follow the folder rule, and no reply carries the farm token (see `sub-skills/render-farm/SUB-SKILL.md`). Not built: any plugin sandbox beyond the process. Not run: Windows and macOS, the desktop app, the Blender add-on in Blender's window or against the finished service.

## Procedure

1. Read `backend/HASHOUT_LOG.md` § consent, § MCP, § headless, § scripting, § plugins and § hand-off sync, `setup/HASHOUT_LOG.md`, `integrations/blender/HASHOUT_LOG.md`, and `frontend/HASHOUT_LOG.md` § the dock, § the console and § the Plugins window.
2. Consent: read-only tools run without asking; a valid tab token skips the prompt; otherwise, in a service with a window, the window must be live (polled in the last 4 s or an event stream open) and the person answers deny, once or always. `blocked` refuses everyone, the scripting channel included. A headless service follows `agents.headless` and the folder rule instead. Keep these rules in `backend/app/agent/consent.py`, `backend/app/agent/paths.py` and `backend/app/routers/mcp.py` only, and send every outside command through `consent.outside`.
3. A new MCP tool goes in `backend/app/mcptools/curated.py` with a closed schema, annotations and a description written for agents; a new command is declared in fsh-commands (`sub-skills/command-registry/SUB-SKILL.md`), never as a tool name elsewhere. A profile change goes in `profiles.py`, and `restricted` must stay free of caller-chosen paths.
4. The stdio bridge talks only to local hosts and forwards the tab, agent and profile headers. It must never take a remote service address. It autostarts a headless service only for its own default address.
5. Tokens and the MCP address reach agent programs through env or 0600 files, never the command line. The discovery file and `plugin-state.json` are 0600 in 0700 folders; a plugin's allowance is bound to a hash of its code.
6. The scripting channel wire is newline-delimited JSON with a token on every request and at most 64 MiB a line; change its ops, errors or events only together with `docs/SCRIPTING.md`, `python/formshot/client.py` and the plugin host. A batch is one history group and is undone whole on failure.
7. Plugin and link code shipped by FormShot uses the standard library only, and a plugin path must stay inside its folder. Link clients own shape, placement and metadata; FormShot owns material, name, labels and visibility once a part exists.
8. `frontend/src/dock/` is never edited. A new dock version arrives as a whole copy with its `MANIFEST.json`, and `setup/agents.py` `DOCK_VERSION` changes with it.
9. After any catalogue change or change to a guide page, run `./formshot agents sync`; it writes the tool reference, the guide copies and `python/formshot/commands.md`, and `.claude/skills/formshot-rendering` and `.agents/skills/formshot-rendering` must stay byte-identical. Guide pages are edited only in the engine's `ext/guide/`, and every example must name a catalogue command with arguments its schema allows.

## Gate

Done when each of these ran and its output was read:

- an outside call with no window, in a service with a window, was refused; the same call with the window's event stream open raised a request that `once` released; a read-only tool ran without asking;
- a headless service (`./formshot serve --headless`) let an MCP client open a model, apply a library material, apply a studio preset and a camera view and render a picture into the agent output folder, and refused a path outside the allowed folders; with `agents.headless` set to `refuse` a change was refused with a sentence; `blocked` refused a read;
- `tools/list` for each profile showed the expected tools, and an unknown profile name was a 400;
- a script connected through the discovery file ran a command and a batch, a failing batch left the document as it was, a wrong token closed the connection, and `agent.traffic` reached the window's stream;
- for a plugin, enabling code asked first, a crash left the other plugins and the service running, and a manifest path that leaves its folder was refused;
- for a link, one `link.sync` was one undo step and a later sync did not touch a material the person had changed;
- `./formshot agents check` is clean.

## Hands back

The calls made and their replies, the profile and setting each was run under, and what did not run.

## Owned resources

None bundled. Related: `sub-skills/engine-service/SUB-SKILL.md`, `sub-skills/command-registry/SUB-SKILL.md`, `sub-skills/cad-and-handoffs/SUB-SKILL.md` and `sub-skills/ui-shell/SUB-SKILL.md`.
