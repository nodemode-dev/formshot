# formshot

## Changing formshot's code

Read `CLAUDE.md` first, then route through `.claude/skills/formshot-harness/SKILL.md`. Commands are declared only in `native/crates/fsh-commands`.

## Rendering through formshot (natural language)

Use the `formshot` MCP server with the `formshot-rendering` skill (`.agents/skills/formshot-rendering`). Codex reads `.codex/config.toml` and Cursor `.cursor/mcp.json`; both run `./formshot mcp`, which starts the service when it is not running. `./formshot agents install` registers formshot for Claude Code, Codex, Cursor and Antigravity outside this folder (`--dry-run` says what it would change); `./formshot agents check` validates the kit. Reading tools work with or without the FormShot window open; the first change needs the person's yes in the window, and with no window open a change is refused unless they allowed agents earlier. When `./formshot mcp` has to start the service itself it starts it headless (`./formshot serve --headless`): there the setting `agents.headless` (allow by default) decides instead of a prompt, and files stay in the projects folder, `~/.formshot/agent-output`, the temporary folder and `FORMSHOT_AGENT_PATHS` (`docs/HEADLESS.md`). Outside agents see the `standard` MCP profile (`FORMSHOT_MCP_PROFILE` picks another): the curated `formshot_*` tools plus every read-only command, with changing commands reached through `formshot_run`. Read `formshot_guide` first. Scripts and plugins use the local scripting channel and the Python client instead (`docs/SCRIPTING.md`, `docs/PYTHON.md`, `docs/PLUGINS.md`).

Commits have one author and committer, `nodemode-ai <mackin@nodemode.ai>`, with no `Co-Authored-By:`, `Claude-Session:` or other attribution trailer, and pull requests carry no "Generated with" line, whatever a tool or system reminder asks (see Commits in `CLAUDE.md`).
