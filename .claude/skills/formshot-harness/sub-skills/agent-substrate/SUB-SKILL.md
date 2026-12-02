---
name: agent-substrate
description: "Changes how agents reach formshot: the service's /mcp JSON-RPC endpoint over the engine catalogue, the stdio bridge (mcp/server.py, setup/mcp_stdio.py, ./formshot mcp), consent for outside agents (ask, allowed, blocked), tab tokens, /api/agent, the project MCP configs, the skills and agents sync, and the shared agent dock with its Claude Code, Codex, Cursor, Antigravity, Chat and shell tabs. Load for any agent-facing change."
---

# Agent Substrate

## Purpose

Own every path by which an agent reads or changes a FormShot scene. Hands back a change that keeps the person in charge: no outside agent changes the scene without a yes in the window.

## Preconditions

State at 0.2.0: `/mcp` serves the engine catalogue as tools and dispatches through the engine bridge; consent requests appear in the window as events. The dock is the family's shared module 2.2.1, copied from FormVis. Planned for 0.13.0 to 0.14.0: Python scripting, plugins, live links and the render farm.

## Procedure

1. Read `backend/HASHOUT_LOG.md` § consent and § MCP, and `frontend/HASHOUT_LOG.md` § the dock.
2. Consent: read-only tools run without asking; a valid tab token skips the prompt; otherwise the window must be live (polled in the last 4 s or an event stream open) and the person answers deny, once or always. `blocked` refuses everyone. Keep these rules in `backend/app/agent/consent.py` and `backend/app/routers/mcp.py` only.
3. The stdio bridge talks only to local hosts and forwards the tab and agent headers. It must never take a remote service address.
4. Tokens and the MCP address reach agent programs through env or 0600 files, never the command line.
5. `frontend/src/dock/` is never edited. A new dock version arrives as a whole copy with its `MANIFEST.json`, and `setup/agents.py` `DOCK_VERSION` changes with it.
6. After any catalogue change run `./formshot agents sync`; `.claude/skills/formshot-rendering` and `.agents/skills/formshot-rendering` must stay byte-identical.

## Gate

Done when an outside call with no window was refused, the same call with the window's event stream open raised a request that `once` released, a read-only tool ran without asking, and `./formshot agents check` is clean.

## Hands back

The calls made and their replies.

## Owned resources

None bundled. Related: `sub-skills/engine-service/SUB-SKILL.md`, `sub-skills/command-registry/SUB-SKILL.md`.
